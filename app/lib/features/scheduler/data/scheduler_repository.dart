import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/scheduler_entities.dart';
import '../domain/social_platform.dart';

/// Everything the scheduler persists, as one JSON document.
class SchedulerData {
  const SchedulerData({
    this.posts = const [],
    this.drafts = const [],
    this.slots = const [],
    this.accounts = const [],
    this.templates = const [],
    this.hashtagSets = const [],
  });

  final List<ScheduledPost> posts;
  final List<Draft> drafts;
  final List<AutoScheduleSlot> slots;
  final List<SocialAccount> accounts;
  final List<CaptionTemplate> templates;
  final List<HashtagSet> hashtagSets;

  SchedulerData copyWith({
    List<ScheduledPost>? posts,
    List<Draft>? drafts,
    List<AutoScheduleSlot>? slots,
    List<SocialAccount>? accounts,
    List<CaptionTemplate>? templates,
    List<HashtagSet>? hashtagSets,
  }) =>
      SchedulerData(
        posts: posts ?? this.posts,
        drafts: drafts ?? this.drafts,
        slots: slots ?? this.slots,
        accounts: accounts ?? this.accounts,
        templates: templates ?? this.templates,
        hashtagSets: hashtagSets ?? this.hashtagSets,
      );

  Map<String, dynamic> toJson() => {
        'version': 1,
        'posts': posts.map((p) => p.toJson()).toList(),
        'drafts': drafts.map((d) => d.toJson()).toList(),
        'slots': slots.map((s) => s.toJson()).toList(),
        'accounts': accounts.map((a) => a.toJson()).toList(),
        'templates': templates.map((t) => t.toJson()).toList(),
        'hashtagSets': hashtagSets.map((h) => h.toJson()).toList(),
      };

  factory SchedulerData.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) parse) {
      final raw = json[key];
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .map((e) => parse(e.cast<String, dynamic>()))
          .toList();
    }

    return SchedulerData(
      posts: list('posts', ScheduledPost.fromJson),
      drafts: list('drafts', Draft.fromJson),
      slots: list('slots', AutoScheduleSlot.fromJson),
      accounts: list('accounts', SocialAccount.fromJson),
      templates: list('templates', CaptionTemplate.fromJson),
      hashtagSets: list('hashtagSets', HashtagSet.fromJson),
    );
  }
}

/// JSON-file persistence in the app documents directory.
/// [directory] is injectable so tests use a temp dir.
class SchedulerRepository {
  SchedulerRepository({Directory? directory}) : _directory = directory;

  final Directory? _directory;

  Future<File> _file() async {
    final dir = _directory ?? await getApplicationDocumentsDirectory();
    return File('${dir.path}/scheduler_data.json');
  }

  /// Missing/corrupt file -> empty data (never crash the scheduler).
  Future<SchedulerData> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return const SchedulerData();
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const SchedulerData();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const SchedulerData();
      return SchedulerData.fromJson(decoded.cast<String, dynamic>());
    } catch (_) {
      return const SchedulerData();
    }
  }

  Future<void> save(SchedulerData data) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    // Write-then-rename so a crash mid-write cannot corrupt the store.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}

/// One [SocialAccount] per platform, merging stored labels with the
/// real connection status derived from --dart-define configuration.
/// A stored `connected` is only honoured if it was genuinely set by a
/// future verified flow — today nothing sets it.
List<SocialAccount> mergeAccounts(
  List<SocialAccount> stored,
  bool Function(SocialPlatform) isOauthConfigured,
) {
  return SocialPlatform.values.map((platform) {
    final existing = stored.where((a) => a.platform == platform).firstOrNull;
    final status = existing?.connectionStatus == ConnectionStatus.connected
        ? ConnectionStatus.connected
        : isOauthConfigured(platform)
            ? ConnectionStatus.oauthConfigured
            : ConnectionStatus.notConnected;
    return SocialAccount(
      platform: platform,
      displayName: existing?.displayName ?? '',
      connectionStatus: status,
    );
  }).toList();
}

