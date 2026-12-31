import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

import 'package:media_downloader_pro/domain/entities/download_task.dart';
import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/widgets/common.dart';

/// Opens the right in-app player for a completed task, or an external app
/// for other file types.
void openTask(BuildContext context, DownloadTask task, String title) {
  final path = task.filePath;
  if (path == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.fileNotFound)));
    return;
  }
  if (isVideoFile(path)) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => VideoPlayerScreen(path: path, title: title),
    ));
  } else if (isAudioFile(path)) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AudioPlayerScreen(path: path, title: title),
    ));
  } else {
    openTaskFileExternal(context, task);
  }
}

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.path, required this.title});
  final String path;
  final String title;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final VideoPlayerController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {});
          _controller.play();
        }
      }).catchError((Object e) {
        if (mounted) setState(() => _error = '$e');
      });
    _controller.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.value;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title, overflow: TextOverflow.ellipsis)),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, message: _error!)
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: value.isInitialized
                        ? AspectRatio(
                            aspectRatio: value.aspectRatio,
                            child: GestureDetector(
                              onTap: () => value.isPlaying
                                  ? _controller.pause()
                                  : _controller.play(),
                              child: VideoPlayer(_controller),
                            ),
                          )
                        : const CircularProgressIndicator(),
                  ),
                ),
                if (value.isInitialized) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(formatDuration(value.position)),
                        Expanded(
                          child: Slider(
                            value: value.duration.inMilliseconds == 0
                                ? 0
                                : value.position.inMilliseconds /
                                    value.duration.inMilliseconds,
                            onChanged: (v) => _controller.seekTo(
                              value.duration * v,
                            ),
                          ),
                        ),
                        Text(formatDuration(value.duration)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          iconSize: 34,
                          icon: const Icon(Icons.replay_10_rounded),
                          onPressed: () => _controller.seekTo(
                            value.position - const Duration(seconds: 10),
                          ),
                        ),
                        IconButton(
                          iconSize: 56,
                          icon: Icon(value.isPlaying
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_filled_rounded),
                          onPressed: () => value.isPlaying
                              ? _controller.pause()
                              : _controller.play(),
                        ),
                        IconButton(
                          iconSize: 34,
                          icon: const Icon(Icons.forward_10_rounded),
                          onPressed: () => _controller.seekTo(
                            value.position + const Duration(seconds: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class AudioPlayerScreen extends StatefulWidget {
  const AudioPlayerScreen({super.key, required this.path, required this.title});
  final String path;
  final String title;

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  final _player = AudioPlayer();
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await _player.setFilePath(widget.path);
      await _player.play();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title, overflow: TextOverflow.ellipsis)),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, message: _error!)
          : Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: Icon(
                      Icons.music_note_rounded,
                      size: 76,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(widget.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 28),
                  StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, snapshot) {
                      final position = snapshot.data ?? Duration.zero;
                      final duration = _player.duration ?? Duration.zero;
                      return Column(
                        children: [
                          Slider(
                            value: duration.inMilliseconds == 0
                                ? 0
                                : (position.inMilliseconds /
                                        duration.inMilliseconds)
                                    .clamp(0.0, 1.0),
                            onChanged: (v) => _player.seek(duration * v),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(formatDuration(position)),
                              Text(formatDuration(duration)),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  StreamBuilder<PlayerState>(
                    stream: _player.playerStateStream,
                    builder: (context, snapshot) {
                      final playing = snapshot.data?.playing ?? false;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            iconSize: 34,
                            icon: const Icon(Icons.replay_10_rounded),
                            onPressed: () => _player.seek(
                              _player.position - const Duration(seconds: 10),
                            ),
                          ),
                          IconButton(
                            iconSize: 64,
                            icon: Icon(playing
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_filled_rounded),
                            onPressed: () =>
                                playing ? _player.pause() : _player.play(),
                          ),
                          IconButton(
                            iconSize: 34,
                            icon: const Icon(Icons.forward_10_rounded),
                            onPressed: () => _player.seek(
                              _player.position + const Duration(seconds: 10),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
