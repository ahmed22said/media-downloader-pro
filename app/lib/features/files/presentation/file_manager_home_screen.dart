import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/core/utils/format_utils.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/theme/app_theme.dart';

import '../data/file_service.dart';
import '../data/media_store_service.dart';
import '../domain/file_entry.dart';

/// File manager entry point. The coordinator mounts this in the main shell
/// and may pass [onSendToScheduler] to wire the one-tap "send to scheduler
/// compose" action shown in media file menus.
class FileManagerHomeScreen extends StatefulWidget {
  const FileManagerHomeScreen({super.key, this.onSendToScheduler});

  /// Called with the file path when the user picks "Send to scheduler".
  /// The action is only shown when this is provided.
  final void Function(String path)? onSendToScheduler;

  @override
  State<FileManagerHomeScreen> createState() => _FileManagerHomeScreenState();
}

enum _View { home, category, browse, favorites, analysis, safe }

class _FileManagerHomeScreenState extends State<FileManagerHomeScreen> {
  final _files = FileService();
  final _mediaStore = MediaStoreService();

  bool _loading = true;
  String? _error;
  List<FileEntry> _scanned = const [];
  List<StorageRoot> _roots = const [];
  String _downloadsPath = '';
  Set<String> _favorites = {};
  List<FileEntry> _favoriteEntries = const [];
  FavoritesStore? _favStore;
  SafeFolderService? _safe;
  MediaPermission _mediaPermission = MediaPermission.denied;
  bool _mediaChecked = false;

  _View _view = _View.home;
  FileCategory _category = FileCategory.all;
  List<FileEntry> _categoryFiles = const [];
  bool _categoryLoading = false;

  String? _browsePath;
  String? _browseRootPath;
  List<FileEntry> _browseEntries = const [];

  String _query = '';
  FileSortField _sortField = FileSortField.date;
  bool _ascending = false;
  bool _grid = false;
  final Set<String> _selected = {};

  // Analysis state
  List<DuplicateGroup>? _duplicates;
  bool _dupScanning = false;
  String _dupProgress = '';
  List<CleanupSuggestion> _cleanup = const [];

  // Safe folder state
  bool _safeUnlocked = false;
  List<FileEntry> _safeFiles = const [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _favStore = FavoritesStore(prefs);
      _safe = SafeFolderService(_files, prefs);
      _favorites = _favStore!.load();
      await _loadFavorites();
      _roots = await _files.roots();
      _downloadsPath = (await _files.downloadsDir()).path;
      await _rescan();
      _mediaPermission = await _mediaStore.currentPermission();
      _mediaChecked = true;
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadFavorites() async {
    final out = <FileEntry>[];
    for (final path in _favorites) {
      final e = await _files.entryFor(File(path));
      if (e != null && !e.isDirectory) out.add(e);
    }
    _favoriteEntries = out;
  }

  Future<void> _rescan() async {
    _scanned = await _files.scanAll();
    final empty = await _files.emptyFolders(_scanned);
    _cleanup = cleanupSuggestions(
      _scanned,
      downloadsDir: _downloadsPath,
      emptyFolders: empty,
    );
    if (mounted) setState(() {});
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _guard(Future<void> Function() op) async {
    try {
      await op();
    } catch (_) {
      _snack(context.l10n.fmOperationFailed);
    }
  }

  // -------------------------------------------------------------------------
  // Category loading (filesystem scan + MediaStore merge for media)
  // -------------------------------------------------------------------------

  Future<void> _openCategory(FileCategory category,
      {bool requestIfDenied = true}) async {
    setState(() {
      _view = _View.category;
      _category = category;
      _selected.clear();
      _categoryLoading = true;
      _categoryFiles = filterByCategory(_scanned, category,
          downloadsDir: _downloadsPath);
    });
    if (isMediaCategory(category)) {
      if (requestIfDenied &&
          (!_mediaChecked || _mediaPermission == MediaPermission.denied)) {
        // Ask once per category open, from this user action.
        _mediaPermission = await _mediaStore.requestPermission();
        _mediaChecked = true;
      }
      if (_mediaPermission != MediaPermission.denied) {
        try {
          final media = await _mediaStore.fetchCategory(category);
          final byPath = {for (final e in _categoryFiles) e.path: e};
          for (final e in media) {
            byPath.putIfAbsent(e.path, () => e);
          }
          _categoryFiles = byPath.values.toList();
        } catch (_) {
          // MediaStore unavailable: app files above remain, honestly.
        }
      }
    }
    if (mounted) setState(() => _categoryLoading = false);
  }

  Future<void> _openBrowse(StorageRoot root) async {
    _browseRootPath = root.path;
    await _browseTo(root.path);
    setState(() => _view = _View.browse);
  }

  Future<void> _browseTo(String path) async {
    try {
      final entries = await _files.listDirectory(path);
      setState(() {
        _browsePath = path;
        _browseEntries = entries;
        _selected.clear();
      });
    } catch (_) {
      _snack(context.l10n.fmOperationFailed);
    }
  }

  List<FileEntry> _visible(List<FileEntry> entries) =>
      sortEntries(searchEntries(entries, _query), _sortField,
          ascending: _ascending);

  // -------------------------------------------------------------------------
  // File actions
  // -------------------------------------------------------------------------

  Future<void> _openEntry(FileEntry e) async {
    if (e.isDirectory) {
      await _browseTo(e.path);
      return;
    }
    if (e.category == FileCategory.images) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Image.file(File(e.path), fit: BoxFit.contain)),
            ListTile(
              title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(FormatUtils.formatBytes(e.size)),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ]),
        ),
      );
      return;
    }
    final result = await OpenFilex.open(e.path, type: e.mimeType);
    if (result.type != ResultType.done) {
      _snack(context.l10n.fileNotFound);
    }
  }

  Future<void> _share(List<FileEntry> entries) async {
    final files = entries.where((e) => !e.isDirectory).toList();
    if (files.isEmpty) return;
    await _guard(() async {
      // ignore: deprecated_member_use
      await Share.shareXFiles([for (final f in files) XFile(f.path)]);
    });
  }

  Future<bool> _confirmDelete(int count) async {
    final l = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l.deleteConfirm),
            content: Text(count > 1
                ? l.fmDeleteSelectedConfirm
                : l.fmDeleteConfirmBody),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel)),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.delete)),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _deleteEntries(List<FileEntry> entries) async {
    if (!await _confirmDelete(entries.length)) return;
    var failed = 0;
    for (final e in entries) {
      try {
        await _files.delete(e);
      } catch (_) {
        failed++;
      }
    }
    await _favStore?.removeAll(entries.map((e) => e.path));
    _favorites = _favStore?.load() ?? _favorites;
    _selected.clear();
    await _refreshCurrent();
    _snack(failed == 0
        ? context.l10n.deleted
        : context.l10n.fmOperationFailed);
  }

  Future<void> _refreshCurrent() async {
    await _rescan();
    switch (_view) {
      case _View.category:
        await _openCategory(_category, requestIfDenied: false);
      case _View.browse:
        if (_browsePath != null) await _browseTo(_browsePath!);
      case _View.favorites:
        await _loadFavorites();
      case _View.safe:
        if (_safeUnlocked) _safeFiles = await _safe!.listFiles();
      default:
        break;
    }
    if (mounted) setState(() {});
  }

  Future<void> _rename(FileEntry e) async {
    final l = context.l10n;
    final controller = TextEditingController(text: e.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.rename),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l.fmNewName),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: Text(l.save)),
        ],
      ),
    );
    if (name == null || name.trim() == e.name) return;
    await _guard(() async {
      await _files.rename(e, name);
      await _refreshCurrent();
      _snack(l.renamed);
    });
  }

  /// Folder picker over the app-accessible roots. Returns chosen dir path.
  Future<String?> _pickFolder() async {
    final l = context.l10n;
    String? current;
    List<FileEntry> dirs = const [];
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> go(String path) async {
            final entries = await _files.listDirectory(path);
            setLocal(() {
              current = path;
              dirs = entries.where((e) => e.isDirectory).toList();
            });
          }

          return AlertDialog(
            title: Text(l.fmChooseFolder),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: current == null
                  ? ListView(
                      children: [
                        for (final r in _roots)
                          ListTile(
                            leading: const Icon(Icons.folder_rounded),
                            title: Text(_rootLabel(r)),
                            subtitle: Text(r.path,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () => go(r.path),
                          ),
                      ],
                    )
                  : Column(children: [
                      ListTile(
                        dense: true,
                        title: Text(current!,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        leading: IconButton(
                          icon: const Icon(Icons.arrow_upward),
                          tooltip: l.fmUp,
                          onPressed: () {
                            final parent = _files.parentOf(current!);
                            if (_roots.any((r) => r.path == current)) {
                              setLocal(() => current = null);
                            } else {
                              go(parent);
                            }
                          },
                        ),
                      ),
                      Expanded(
                        child: dirs.isEmpty
                            ? Center(child: Text(l.fmEmptyFolder))
                            : ListView(
                                children: [
                                  for (final d in dirs)
                                    ListTile(
                                      leading:
                                          const Icon(Icons.folder_rounded),
                                      title: Text(d.name),
                                      onTap: () => go(d.path),
                                    ),
                                ],
                              ),
                      ),
                    ]),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l.cancel)),
              FilledButton(
                onPressed: current == null
                    ? null
                    : () => Navigator.pop(ctx, current),
                child: Text(l.fmChooseHere),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _moveOrCopy(List<FileEntry> entries,
      {required bool move}) async {
    final dest = await _pickFolder();
    if (dest == null) return;
    var failed = 0;
    for (final e in entries) {
      try {
        if (move) {
          await _files.moveTo(e, dest);
        } else {
          await _files.copyTo(e, dest);
        }
      } catch (_) {
        failed++;
      }
    }
    _selected.clear();
    await _refreshCurrent();
    _snack(failed == 0 ? context.l10n.fmDone : context.l10n.fmOperationFailed);
  }

  void _showDetails(FileEntry e) {
    final l = context.l10n;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(l.path, e.path),
            if (!e.isDirectory) _detailRow(l.size, FormatUtils.formatBytes(e.size)),
            _detailRow(l.fmModified, _formatDate(e.modified)),
            _detailRow(l.fmType, e.isDirectory ? '—' : e.mimeType),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l.close)),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700)),
            SelectableText(value),
          ],
        ),
      );

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _rootLabel(StorageRoot r) {
    final l = context.l10n;
    return switch (r.id) {
      'downloads' => l.fmAppDownloads,
      'documents' => l.fmAppDocuments,
      _ => l.fmExternalStorage,
    };
  }

  String _categoryLabel(FileCategory c) {
    final l = context.l10n;
    return switch (c) {
      FileCategory.videos => l.videos,
      FileCategory.music => l.music,
      FileCategory.images => l.fmImages,
      FileCategory.documents => l.fmDocuments,
      FileCategory.downloads => l.downloads,
      FileCategory.all => l.all,
      FileCategory.other => l.fmOther,
    };
  }

  IconData _iconFor(FileEntry e) {
    if (e.isDirectory) return Icons.folder_rounded;
    return switch (e.category) {
      FileCategory.videos => Icons.movie_rounded,
      FileCategory.music => Icons.music_note_rounded,
      FileCategory.images => Icons.image_rounded,
      FileCategory.documents => Icons.description_rounded,
      _ => Icons.insert_drive_file_rounded,
    };
  }

  Future<void> _toggleFavorite(FileEntry e) async {
    if (_favStore == null) return;
    _favorites = await _favStore!.toggle(e.path);
    await _loadFavorites();
    if (mounted) setState(() {});
  }

  Future<void> _moveToSafe(FileEntry e) async {
    if (_safe == null) return;
    if (!_safe!.hasPin) {
      final ok = await _pinSetupDialog();
      if (!ok) return;
    }
    await _guard(() async {
      await _safe!.moveIn(e);
      await _refreshCurrent();
      _snack(context.l10n.fmDone);
    });
  }

  /// Per-file menu. [inSafe] swaps "move to safe" for "move out".
  void _showFileMenu(FileEntry e, {bool inSafe = false}) {
    final l = context.l10n;
    final isFav = _favorites.contains(e.path);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
            title: Text(e.name,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(e.isDirectory
                ? _formatDate(e.modified)
                : '${FormatUtils.formatBytes(e.size)} · ${_formatDate(e.modified)}'),
          ),
          const Divider(height: 1),
          if (!e.isDirectory)
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: Text(l.open),
              onTap: () {
                Navigator.pop(ctx);
                _openEntry(e);
              },
            ),
          if (!e.isDirectory &&
              e.isMedia &&
              widget.onSendToScheduler != null)
            ListTile(
              leading: const Icon(Icons.schedule_send_rounded),
              title: Text(l.fmSendToScheduler),
              onTap: () {
                Navigator.pop(ctx);
                widget.onSendToScheduler!(e.path);
              },
            ),
          if (!e.isDirectory)
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: Text(l.share),
              onTap: () {
                Navigator.pop(ctx);
                _share([e]);
              },
            ),
          ListTile(
            leading: Icon(isFav
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded),
            title: Text(isFav ? l.fmRemoveFavorite : l.fmAddFavorite),
            onTap: () {
              Navigator.pop(ctx);
              _toggleFavorite(e);
            },
          ),
          ListTile(
            leading: const Icon(Icons.drive_file_rename_outline_rounded),
            title: Text(l.rename),
            onTap: () {
              Navigator.pop(ctx);
              _rename(e);
            },
          ),
          if (!inSafe) ...[
            ListTile(
              leading: const Icon(Icons.drive_file_move_rounded),
              title: Text(l.fmMove),
              onTap: () {
                Navigator.pop(ctx);
                _moveOrCopy([e], move: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(l.fmCopy),
              onTap: () {
                Navigator.pop(ctx);
                _moveOrCopy([e], move: false);
              },
            ),
            if (!e.isDirectory)
              ListTile(
                leading: const Icon(Icons.lock_rounded),
                title: Text(l.fmMoveToSafe),
                onTap: () {
                  Navigator.pop(ctx);
                  _moveToSafe(e);
                },
              ),
          ] else
            ListTile(
              leading: const Icon(Icons.lock_open_rounded),
              title: Text(l.fmMoveOutSafe),
              onTap: () {
                Navigator.pop(ctx);
                _guard(() async {
                  await _safe!.moveOut(e);
                  await _refreshCurrent();
                  _snack(l.fmDone);
                });
              },
            ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(l.fmDetails),
            onTap: () {
              Navigator.pop(ctx);
              _showDetails(e);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_rounded,
                color: Theme.of(ctx).colorScheme.error),
            title: Text(l.delete),
            onTap: () {
              Navigator.pop(ctx);
              _deleteEntries([e]);
            },
          ),
        ]),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // PIN dialogs
  // -------------------------------------------------------------------------

  Future<bool> _pinSetupDialog({bool change = false}) async {
    final l = context.l10n;
    final current = TextEditingController();
    final pin = TextEditingController();
    final confirm = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(change ? l.fmChangePin : l.fmSetPin),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (change)
              TextField(
                controller: current,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.fmCurrentPin),
              ),
            TextField(
              controller: pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l.fmNewPin),
            ),
            TextField(
              controller: confirm,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l.fmConfirmPin),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!,
                    style:
                        TextStyle(color: Theme.of(ctx).colorScheme.error)),
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel)),
            FilledButton(
              onPressed: () async {
                if (change && !_safe!.verifyPin(current.text)) {
                  setLocal(() => error = l.fmPinWrong);
                  return;
                }
                if (pin.text.length < 4) {
                  setLocal(() => error = l.fmPinTooShort);
                  return;
                }
                if (pin.text != confirm.text) {
                  setLocal(() => error = l.fmPinMismatch);
                  return;
                }
                await _safe!.setPin(pin.text);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: Text(l.save),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  Future<void> _unlockSafe() async {
    final l = context.l10n;
    if (!_safe!.hasPin) {
      if (await _pinSetupDialog()) {
        _safeUnlocked = true;
        _safeFiles = await _safe!.listFiles();
        if (mounted) setState(() {});
      }
      return;
    }
    final controller = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l.fmEnterPin),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: controller,
              obscureText: true,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'PIN'),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!,
                    style:
                        TextStyle(color: Theme.of(ctx).colorScheme.error)),
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel)),
            FilledButton(
              onPressed: () {
                if (_safe!.verifyPin(controller.text)) {
                  Navigator.pop(ctx, true);
                } else {
                  setLocal(() => error = l.fmPinWrong);
                }
              },
              child: Text(l.fmUnlock),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      _safeUnlocked = true;
      _safeFiles = await _safe!.listFiles();
      if (mounted) setState(() {});
    }
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final title = switch (_view) {
      _View.home => l.fmFiles,
      _View.category => _categoryLabel(_category),
      _View.browse => l.fmBrowse,
      _View.favorites => l.favorites,
      _View.analysis => l.fmStorageAnalysis,
      _View.safe => l.fmSafeFolder,
    };
    return Scaffold(
      appBar: AppBar(
        leading: _view == _View.home
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() {
                  _view = _View.home;
                  _selected.clear();
                }),
              ),
        title: Text(_selected.isEmpty
            ? title
            : '${_selected.length} ${l.fmSelected}'),
        actions: [
          if (_selected.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Icons.share_rounded),
              tooltip: l.share,
              onPressed: () => _share(_selectedEntries()),
            ),
            IconButton(
              icon: const Icon(Icons.drive_file_move_rounded),
              tooltip: l.fmMove,
              onPressed: () => _moveOrCopy(_selectedEntries(), move: true),
            ),
            IconButton(
              icon: const Icon(Icons.delete_rounded),
              tooltip: l.delete,
              onPressed: () => _deleteEntries(_selectedEntries()),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(_selected.clear),
            ),
          ] else if (_view != _View.home && _view != _View.safe) ...[
            PopupMenuButton<FileSortField>(
              icon: const Icon(Icons.sort_rounded),
              onSelected: (f) => setState(() {
                if (_sortField == f) {
                  _ascending = !_ascending;
                } else {
                  _sortField = f;
                  _ascending = f == FileSortField.name;
                }
              }),
              itemBuilder: (ctx) => [
                for (final (field, label) in [
                  (FileSortField.name, l.fmSortName),
                  (FileSortField.size, l.fmSortSize),
                  (FileSortField.date, l.fmSortDate),
                ])
                  PopupMenuItem(
                    value: field,
                    child: Row(children: [
                      Expanded(child: Text(label)),
                      if (_sortField == field)
                        Icon(_ascending
                            ? Icons.arrow_upward
                            : Icons.arrow_downward),
                    ]),
                  ),
              ],
            ),
            IconButton(
              icon: Icon(_grid
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded),
              tooltip: _grid ? l.fmListView : l.fmGridView,
              onPressed: () => setState(() => _grid = !_grid),
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refreshCurrent,
                  child: switch (_view) {
                    _View.home => _homeBody(),
                    _View.category => _categoryBody(),
                    _View.browse => _browseBody(),
                    _View.favorites =>
                      _entriesBody(_visible(_favoriteEntries)),
                    _View.analysis => _analysisBody(),
                    _View.safe => _safeBody(),
                  },
                ),
    );
  }

  List<FileEntry> _selectedEntries() {
    final pool = switch (_view) {
      _View.category => _categoryFiles,
      _View.browse => _browseEntries,
      _View.safe => _safeFiles,
      _View.favorites => _favoriteEntries,
      _ => _scanned,
    };
    return pool.where((e) => _selected.contains(e.path)).toList();
  }

  Widget _searchBar() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: context.l10n.fmSearchFiles,
            prefixIcon: const Icon(Icons.search_rounded),
          ),
        ),
      );

  Widget _homeBody() {
    final l = context.l10n;
    final stats = aggregateByCategory(_scanned);
    final totalBytes =
        stats.values.fold(0, (s, c) => s + c.bytes);
    final categories = <(FileCategory, IconData)>[
      (FileCategory.videos, Icons.movie_rounded),
      (FileCategory.music, Icons.music_note_rounded),
      (FileCategory.images, Icons.image_rounded),
      (FileCategory.documents, Icons.description_rounded),
      (FileCategory.downloads, Icons.download_rounded),
      (FileCategory.all, Icons.folder_copy_rounded),
    ];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _searchBar(),
        if (_query.isNotEmpty)
          ..._entryTiles(_visible(_scanned.where((e) => !e.isDirectory).toList()))
        else ...[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.fmTotalUsed,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(FormatUtils.formatBytes(totalBytes),
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 12),
                    for (final c in [
                      FileCategory.videos,
                      FileCategory.music,
                      FileCategory.images,
                      FileCategory.documents,
                      FileCategory.other,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          SizedBox(
                              width: 110, child: Text(_categoryLabel(c))),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: totalBytes == 0
                                  ? 0
                                  : stats[c]!.bytes / totalBytes,
                              color: AppColors.electricBlue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                              '${FormatUtils.formatBytes(stats[c]!.bytes)} · ${stats[c]!.count}'),
                        ]),
                      ),
                    const SizedBox(height: 4),
                    Text(l.fmScopedNote,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (final (cat, icon) in categories)
                  _categoryTile(cat, icon),
                _actionTile(Icons.favorite_rounded, l.favorites, () async {
                  await _loadFavorites();
                  if (mounted) {
                    setState(() {
                      _view = _View.favorites;
                      _selected.clear();
                    });
                  }
                }),
                _actionTile(Icons.pie_chart_rounded, l.fmStorageAnalysis,
                    () => setState(() => _view = _View.analysis)),
                _actionTile(Icons.lock_rounded, l.fmSafeFolder, () {
                  setState(() {
                    _view = _View.safe;
                    _safeUnlocked = false;
                    _selected.clear();
                  });
                }),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(l.fmBrowse,
                style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final root in _roots)
            ListTile(
              leading: const Icon(Icons.folder_rounded,
                  color: AppColors.electricBlue),
              title: Text(_rootLabel(root)),
              subtitle:
                  Text(root.path, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openBrowse(root),
            ),
        ],
      ],
    );
  }

  Widget _categoryTile(FileCategory cat, IconData icon) {
    final count = filterByCategory(_scanned, cat,
            downloadsDir: _downloadsPath)
        .length;
    return _actionTile(icon, _categoryLabel(cat), () => _openCategory(cat),
        subtitle: '$count');
  }

  Widget _actionTile(IconData icon, String label, VoidCallback onTap,
      {String? subtitle}) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: AppColors.electricBlue),
            const SizedBox(height: 8),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (subtitle != null)
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _categoryBody() {
    final l = context.l10n;
    final showPermissionBanner = isMediaCategory(_category) &&
        _mediaPermission == MediaPermission.denied;
    return Column(children: [
      _searchBar(),
      if (_mediaPermission == MediaPermission.limited &&
          isMediaCategory(_category))
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(l.fmMediaLimited,
              style: Theme.of(context).textTheme.bodySmall),
        ),
      if (showPermissionBanner)
        Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.fmMediaPermissionTitle,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(l.fmMediaPermissionBody),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  FilledButton(
                    onPressed: () async {
                      _mediaPermission =
                          await _mediaStore.requestPermission();
                      if (mounted) {
                        setState(() {});
                        _openCategory(_category);
                      }
                    },
                    child: Text(l.fmGrantPermission),
                  ),
                  OutlinedButton(
                    onPressed: () => _mediaStore.openSettings(),
                    child: Text(l.fmOpenSettings),
                  ),
                ]),
              ],
            ),
          ),
        ),
      Expanded(
        child: _categoryLoading
            ? const Center(child: CircularProgressIndicator())
            : _entriesBody(_visible(_categoryFiles), embedded: true),
      ),
    ]);
  }

  Widget _browseBody() {
    final l = context.l10n;
    final root = _browseRootPath ?? '';
    final current = _browsePath ?? root;
    // Breadcrumb segments relative to the root.
    final rel = current.length > root.length
        ? current.substring(root.length).split('/').where((s) => s.isNotEmpty).toList()
        : <String>[];
    return Column(children: [
      _searchBar(),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            ActionChip(
              avatar: const Icon(Icons.home_rounded, size: 18),
              label: Text(baseNameOf(root)),
              onPressed: () => _browseTo(root),
            ),
            for (var i = 0; i < rel.length; i++) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.chevron_right, size: 18),
              ),
              ActionChip(
                label: Text(rel[i]),
                onPressed: () =>
                    _browseTo('$root/${rel.sublist(0, i + 1).join('/')}'),
              ),
            ],
          ],
        ),
      ),
      Expanded(child: _entriesBody(_visible(_browseEntries), embedded: true)),
      if (rel.isEmpty)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(l.fmScopedNote,
              style: Theme.of(context).textTheme.bodySmall),
        ),
    ]);
  }

  Widget _entriesBody(List<FileEntry> entries,
      {bool embedded = false, bool inSafe = false}) {
    final list = Column(children: [
      if (!embedded) _searchBar(),
      Expanded(
        child: entries.isEmpty
            ? Center(child: Text(context.l10n.noResults))
            : _grid
                ? GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.8,
                    ),
                    itemCount: entries.length,
                    itemBuilder: (ctx, i) =>
                        _gridTile(entries[i], inSafe: inSafe),
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: _entryTiles(entries, inSafe: inSafe),
                  ),
      ),
    ]);
    return list;
  }

  List<Widget> _entryTiles(List<FileEntry> entries, {bool inSafe = false}) {
    return [
      for (final e in entries)
        ListTile(
          leading: _leading(e),
          title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(e.isDirectory
              ? _formatDate(e.modified)
              : '${FormatUtils.formatBytes(e.size)} · ${_formatDate(e.modified)}'),
          trailing: _selected.contains(e.path)
              ? const Icon(Icons.check_circle_rounded,
                  color: AppColors.electricBlue)
              : IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _showFileMenu(e, inSafe: inSafe),
                ),
          selected: _selected.contains(e.path),
          onTap: () {
            if (_selected.isNotEmpty) {
              setState(() {
                if (!_selected.remove(e.path)) _selected.add(e.path);
              });
            } else {
              _openEntry(e);
            }
          },
          onLongPress: () => setState(() => _selected.add(e.path)),
        ),
    ];
  }

  Widget _leading(FileEntry e) {
    if (!e.isDirectory && e.category == FileCategory.images) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(e.path),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          cacheWidth: 132,
          errorBuilder: (_, __, ___) =>
              Icon(_iconFor(e), color: AppColors.electricBlue),
        ),
      );
    }
    return Icon(_iconFor(e), color: AppColors.electricBlue, size: 30);
  }

  Widget _gridTile(FileEntry e, {bool inSafe = false}) {
    final selected = _selected.contains(e.path);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          if (_selected.isNotEmpty) {
            setState(() {
              if (!_selected.remove(e.path)) _selected.add(e.path);
            });
          } else {
            _openEntry(e);
          }
        },
        onLongPress: () => setState(() => _selected.add(e.path)),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(children: [
            Expanded(
              child: Stack(children: [
                Center(
                  child: (!e.isDirectory &&
                          e.category == FileCategory.images)
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(File(e.path),
                              fit: BoxFit.cover,
                              cacheWidth: 300,
                              errorBuilder: (_, __, ___) => Icon(_iconFor(e),
                                  size: 44, color: AppColors.electricBlue)),
                        )
                      : Icon(_iconFor(e),
                          size: 44, color: AppColors.electricBlue),
                ),
                if (selected)
                  const PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: Icon(Icons.check_circle_rounded,
                        color: AppColors.electricBlue),
                  ),
              ]),
            ),
            Text(e.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12)),
            if (!e.isDirectory)
              Text(FormatUtils.formatBytes(e.size),
                  style: Theme.of(context).textTheme.bodySmall),
            IconButton(
              icon: const Icon(Icons.more_vert, size: 18),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 28),
              onPressed: () => _showFileMenu(e, inSafe: inSafe),
            ),
          ]),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Analysis
  // -------------------------------------------------------------------------

  Widget _analysisBody() {
    final l = context.l10n;
    final stats = aggregateByCategory(_scanned);
    final total = stats.values.fold(0, (s, c) => s + c.bytes);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(l.fmTotalUsed, style: Theme.of(context).textTheme.titleMedium),
        Text(FormatUtils.formatBytes(total),
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        for (final c in stats.keys)
          ListTile(
            dense: true,
            leading: Icon(_iconFor(FileEntry(
                path: 'x.${_extHint(c)}',
                name: 'x',
                isDirectory: false,
                size: 0,
                modified: DateTime(2000)))),
            title: Text(_categoryLabel(c)),
            trailing: Text(
                '${FormatUtils.formatBytes(stats[c]!.bytes)} · ${stats[c]!.count} ${l.filesCount}'),
          ),
        const Divider(height: 32),
        Text(l.fmLargestFiles,
            style: Theme.of(context).textTheme.titleMedium),
        ..._entryTiles(largestFiles(_scanned)),
        const Divider(height: 32),
        Text(l.fmDuplicates, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_dupScanning)
          Row(children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 12),
            Text('${l.fmScanning} $_dupProgress'),
          ])
        else
          FilledButton.icon(
            icon: const Icon(Icons.content_copy_rounded),
            label: Text(l.fmFindDuplicates),
            onPressed: _scanDuplicates,
          ),
        if (_duplicates != null) ...[
          const SizedBox(height: 8),
          if (_duplicates!.isEmpty) Text(l.fmNoDuplicates),
          for (final group in _duplicates!)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${group.files.length} × ${FormatUtils.formatBytes(group.sizeEach)} · '
                        '${FormatUtils.formatBytes(group.wastedBytes)} ${l.fmWasted}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    for (final f in group.files)
                      ListTile(
                        dense: true,
                        title: Text(f.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(f.path,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    OutlinedButton(
                      onPressed: () async {
                        await _deleteEntries(group.files.skip(1).toList());
                        setState(() => _duplicates = null);
                      },
                      child: Text(l.fmKeepOneDeleteRest),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const Divider(height: 32),
        Text(l.fmCleanup, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_cleanup.isEmpty) Text(l.fmNoCleanup),
        for (final s in _cleanup)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      '${_cleanupLabel(s.kind)} · ${s.entries.length} · '
                      '${FormatUtils.formatBytes(s.totalBytes)}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  ..._entryTiles(s.entries.take(10).toList()),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_rounded),
                    label: Text(l.fmDeleteAllInSection),
                    onPressed: () => _deleteEntries(s.entries),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _extHint(FileCategory c) => switch (c) {
        FileCategory.videos => 'mp4',
        FileCategory.music => 'mp3',
        FileCategory.images => 'jpg',
        FileCategory.documents => 'pdf',
        _ => 'bin',
      };

  String _cleanupLabel(CleanupKind kind) {
    final l = context.l10n;
    return switch (kind) {
      CleanupKind.largeFiles => l.fmCleanupLarge,
      CleanupKind.oldDownloads => l.fmCleanupOldDownloads,
      CleanupKind.tempFiles => l.fmCleanupTemp,
      CleanupKind.emptyFolders => l.fmCleanupEmptyFolders,
      CleanupKind.duplicates => l.fmDuplicates,
    };
  }

  Future<void> _scanDuplicates() async {
    setState(() {
      _dupScanning = true;
      _dupProgress = '';
    });
    final groups = await _files.findDuplicates(
      _scanned,
      onProgress: (done, total) {
        if (mounted) setState(() => _dupProgress = '$done/$total');
      },
    );
    if (mounted) {
      setState(() {
        _duplicates = groups;
        _dupScanning = false;
      });
    }
  }

  // -------------------------------------------------------------------------
  // Safe folder
  // -------------------------------------------------------------------------

  Widget _safeBody() {
    final l = context.l10n;
    if (!_safeUnlocked) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.lock_rounded,
              size: 64, color: AppColors.electricBlue),
          const SizedBox(height: 16),
          Text(l.fmSafeFolder,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(l.fmSafeHonestNote),
          const SizedBox(height: 20),
          FilledButton.icon(
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(_safe?.hasPin == true ? l.fmUnlock : l.fmSetPin),
            onPressed: _unlockSafe,
          ),
        ],
      );
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(children: [
          Expanded(
            child: Text(l.fmSafeHonestNote,
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ]),
      ),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.pin_rounded),
            label: Text(l.fmChangePin),
            onPressed: () => _pinSetupDialog(change: true),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.lock_rounded),
            label: Text(l.fmLock),
            onPressed: () => setState(() {
              _safeUnlocked = false;
              _safeFiles = const [];
              _selected.clear();
            }),
          ),
        ],
      ),
      Expanded(
        child: _safeFiles.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l.fmSafeEmpty, textAlign: TextAlign.center),
                ),
              )
            : _entriesBody(_visible(_safeFiles),
                embedded: true, inSafe: true),
      ),
    ]);
  }
}
