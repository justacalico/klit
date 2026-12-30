// SPDX-License-Identifier: AGPL-3.0

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:kilt/logs/logs.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:media_kit/media_kit.dart';
import 'package:rxdart/rxdart.dart';

export 'package:media_kit_video/media_kit_video.dart';

VideoControllerConfiguration _videoControllerConfig() {
  if (!kIsWeb && Platform.isMacOS) {
    return const VideoControllerConfiguration(
      enableHardwareAcceleration: false,
    );
  }
  return const VideoControllerConfiguration();
}

class VideoPlayer extends Player {
  VideoPlayer(this.key, {super.platformPlayer}) {
    controller.waitUntilFirstFrameRendered.then((_) => _initialized.add(true));
    _errorSubscription = stream.error.listen((_) => _initialized.add(true));
    // Loop manually instead of using PlaylistMode.single. mpv's loop-file
    // can freeze the video frame on loop while audio keeps playing, and
    // the position stream sometimes stalls at 0:00 after a loop boundary.
    // Seeking resets the decoder state without reopening the network stream.
    _completedSubscription = stream.completed.listen((completed) async {
      if (completed && looping && !_disposed) {
        await seek(Duration.zero);
        await play();
      }
    });
  }

  final String key;

  late final VideoController _controller = VideoController(
    this,
    configuration: _videoControllerConfig(),
  );
  VideoController get controller => _controller;

  final BehaviorSubject<bool> _initialized = BehaviorSubject.seeded(false);
  Stream<bool> get initialized => _initialized.stream;

  bool get isInitialized => _initialized.value;

  bool looping = true;

  bool _disposed = false;
  StreamSubscription<bool>? _completedSubscription;
  StreamSubscription<String>? _errorSubscription;

  @override
  Future<void> dispose() {
    _disposed = true;
    _completedSubscription?.cancel();
    _errorSubscription?.cancel();
    return super.dispose();
  }
}

class VideoService extends ChangeNotifier {
  VideoService({bool muteVideos = false}) : _muteVideos = muteVideos;

  static void ensureInitialized() => MediaKit.ensureInitialized();

  static final Map<String, VideoPlayer> _videos = {};

  final Logger _logger = Logger('Videos');

  final int maxLoaded = 3;

  bool _muteVideos;

  bool get muteVideos => _muteVideos;

  set muteVideos(bool value) {
    _muteVideos = value;
    for (final e in _videos.values) {
      e.setVolume(muteVideos ? 0 : 100);
    }
    notifyListeners();
    _logger.fine('${_muteVideos ? 'Muted' : 'Unmuted'} all controllers');
  }

  VideoPlayer getVideo(String key) {
    while (true) {
      final loaded = Map<String, VideoPlayer>.of(_videos);
      loaded.remove(key);
      if (loaded.length < maxLoaded) break;
      _logger.fine('Too many (${loaded.length}) videos loaded!');
      disposeVideo(loaded.keys.first);
    }
    return _videos.putIfAbsent(key, () {
      final player = VideoPlayer(key);
      player.open(Media(key), play: false);
      player.setVolume(_muteVideos ? 0 : 100);
      return player;
    });
  }

  Future<void> disposeVideo(String key) async {
    final controller = _videos[key];
    if (controller != null) {
      _videos.remove(key);
      await controller.pause();
      await controller.dispose();
      notifyListeners();
      _logger.fine('Unloaded $key');
    }
  }
}

class VideoServiceProvider
    extends SubChangeNotifierProvider<Settings, VideoService> {
  VideoServiceProvider({super.child, super.builder})
    : super(
        create: (context, settings) =>
            VideoService(muteVideos: settings.muteVideos.value),
      );
}

class VideoServiceVolumeControl extends StatelessWidget {
  const VideoServiceVolumeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final service = context.watch<VideoService>();
    final muted = service.muteVideos;
    return InkWell(
      onTap: () => service.muteVideos = !muted,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(
          muted ? Icons.volume_off : Icons.volume_up,
          size: 24,
          color: Colors.white,
        ),
      ),
    );
  }
}

enum VideoResolution {
  standard,
  high,
  full,
  ultra,
  source;

  String get title => switch (this) {
    VideoResolution.standard => 'Standard (480p)',
    VideoResolution.high => 'High (720p)',
    VideoResolution.full => 'Full (1080p)',
    VideoResolution.ultra => 'Ultra (4K)',
    VideoResolution.source => 'Source',
  };

  int get pixels => switch (this) {
    VideoResolution.standard => 640 * 480,
    VideoResolution.high => 1280 * 720,
    VideoResolution.full => 1920 * 1080,
    VideoResolution.ultra => 3840 * 2160,
    VideoResolution.source => 4096 * 2160,
  };
}
