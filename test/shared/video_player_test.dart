import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/shared/shared.dart';
import 'package:media_kit/media_kit.dart';

class TestPlatformPlayer extends PlatformPlayer {
  TestPlatformPlayer() : super(configuration: const PlayerConfiguration());

  final List<Duration> seeks = <Duration>[];
  int playCalls = 0;
  int openCalls = 0;

  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    openCalls++;
  }

  @override
  Future<void> seek(Duration duration) async {
    seeks.add(duration);
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  void complete() {
    completedController.add(true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VideoPlayer looping', () {
    test('seeks back to the start instead of reopening the media', () async {
      final platform = TestPlatformPlayer();
      final player = VideoPlayer(
        'https://example.com/video.mp4',
        platformPlayer: platform,
      );

      platform.complete();
      await pumpEventQueue();

      expect(platform.openCalls, 0);
      expect(platform.seeks, [Duration.zero]);
      expect(platform.playCalls, 1);
      await player.dispose();
    });

    test('does not restart when looping is disabled', () async {
      final platform = TestPlatformPlayer();
      final player = VideoPlayer(
        'https://example.com/video.mp4',
        platformPlayer: platform,
      );
      player.looping = false;

      platform.complete();
      await pumpEventQueue();

      expect(platform.openCalls, 0);
      expect(platform.seeks, isEmpty);
      expect(platform.playCalls, 0);
      await player.dispose();
    });
  });
}
