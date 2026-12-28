import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/post/post.dart';
import 'package:kilt/shared/shared.dart';
import 'package:media_kit/media_kit.dart';
import 'package:mocktail/mocktail.dart';

class MockVideoController extends Mock implements VideoController {}

class MockPlayer extends Mock implements Player {}

PlayerStream testPlayerStream(Stream<VideoParams> videoParams) => PlayerStream(
  const Stream<Playlist>.empty(),
  const Stream<bool>.empty(),
  const Stream<bool>.empty(),
  const Stream<Duration>.empty(),
  const Stream<Duration>.empty(),
  const Stream<double>.empty(),
  const Stream<double>.empty(),
  const Stream<double>.empty(),
  const Stream<bool>.empty(),
  const Stream<double>.empty(),
  const Stream<Duration>.empty(),
  const Stream<PlaylistMode>.empty(),
  const Stream<bool>.empty(),
  const Stream<AudioParams>.empty(),
  videoParams,
  const Stream<double?>.empty(),
  const Stream<AudioDevice>.empty(),
  const Stream<List<AudioDevice>>.empty(),
  const Stream<Track>.empty(),
  const Stream<Tracks>.empty(),
  const Stream<int?>.empty(),
  const Stream<int?>.empty(),
  const Stream<List<String>>.empty(),
  const Stream<PlayerLog>.empty(),
  const Stream<String>.empty(),
);

void main() {
  group('videoOutputSize', () {
    test('converts logical size to physical pixels', () {
      expect(
        videoOutputSize(width: 100, height: 50, devicePixelRatio: 2),
        const Size(200, 100),
      );
    });

    test('rounds fractional physical pixels', () {
      expect(
        videoOutputSize(width: 100.2, height: 50.2, devicePixelRatio: 1.5),
        const Size(150, 75),
      );
    });

    test('rejects invalid dimensions', () {
      expect(
        videoOutputSize(width: 0, height: 50, devicePixelRatio: 1),
        isNull,
      );
      expect(
        videoOutputSize(width: 100, height: 50, devicePixelRatio: 0),
        isNull,
      );
      expect(
        videoOutputSize(
          width: double.infinity,
          height: 50,
          devicePixelRatio: 1,
        ),
        isNull,
      );
    });
  });

  group('VideoOutputSize', () {
    late MockVideoController controller;
    late MockPlayer player;
    late StreamController<VideoParams> videoParams;

    setUp(() {
      controller = MockVideoController();
      player = MockPlayer();
      videoParams = StreamController<VideoParams>.broadcast();
      when(
        () => player.stream,
      ).thenReturn(testPlayerStream(videoParams.stream));
      when(() => controller.player).thenReturn(player);
      when(
        () => controller.setSize(
          width: any(named: 'width'),
          height: any(named: 'height'),
        ),
      ).thenAnswer((_) async {});
    });

    testWidgets('sets the controller size in physical pixels', (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: VideoOutputSize(
              controller: controller,
              width: 100,
              height: 50,
              child: const SizedBox(),
            ),
          ),
        ),
      );

      verify(() => controller.setSize(width: 200, height: 100)).called(1);
    });

    testWidgets('reapplies the output size when video parameters update', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: VideoOutputSize(
              controller: controller,
              width: 100,
              height: 50,
              child: const SizedBox(),
            ),
          ),
        ),
      );
      clearInteractions(controller);

      videoParams.add(const VideoParams(dw: 100, dh: 50));
      await tester.pump();

      verify(() => controller.setSize(width: 200, height: 100)).called(1);
    });

    testWidgets('updates the controller size when dimensions change', (
      tester,
    ) async {
      Widget build(double width) => MediaQuery(
        data: const MediaQueryData(devicePixelRatio: 2),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: VideoOutputSize(
            controller: controller,
            width: width,
            height: 50,
            child: const SizedBox(),
          ),
        ),
      );

      await tester.pumpWidget(build(100));
      clearInteractions(controller);

      await tester.pumpWidget(build(150));
      await tester.pump(const Duration(milliseconds: 50));
      verifyNever(() => controller.setSize(width: 300, height: 100));

      await tester.pump(const Duration(milliseconds: 120));
      verify(() => controller.setSize(width: 300, height: 100)).called(1);
    });
  });
}
