// SPDX-License-Identifier: AGPL-3.0

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_sub/flutter_sub.dart';
import 'package:kilt/post/post.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:media_kit/media_kit.dart';
import 'package:rxdart/rxdart.dart';

class VideoButton extends StatelessWidget {
  const VideoButton({super.key, required this.player, this.size = 54});

  final VideoPlayer player;
  final double size;

  @override
  Widget build(BuildContext context) {
    final frameController = ScaffoldFrame.maybeOf(context);
    return SubStream<List<bool>>(
      create: () => CombineLatestStream.list([
        player.stream.playing.startWith(player.state.playing),
        player.stream.buffering.startWith(player.state.buffering),
        player.initialized.startWith(player.isInitialized),
      ]),
      keys: [player],
      builder: (context, states) => SubAnimationController(
        duration: defaultAnimationDuration,
        keys: [player],
        builder: (context, animationController) => AnimatedBuilder(
          animation: Listenable.merge([frameController]),
          builder: (context, child) {
            final [playing, buffering, initialized] =
                states.data ??
                [
                  player.state.playing,
                  player.state.buffering,
                  player.isInitialized,
                ];

            final loading = !initialized || buffering;
            final alwaysVisible = !playing || loading;
            final shown = alwaysVisible || (frameController?.visible ?? false);
            final showPlayButton = !playing || (playing && !loading);

            return ScaffoldFrameChild(
              shown: shown,
              child: Center(
                child: Material(
                  clipBehavior: Clip.antiAlias,
                  shape: const CircleBorder(),
                  color: Colors.black26,
                  child: IconButton(
                    iconSize: size,
                    onPressed: () {
                      if (player.state.playing) {
                        frameController?.cancel();
                        player.pause();
                      } else {
                        player.play();
                        frameController?.hideFrame(
                          duration: const Duration(milliseconds: 500),
                        );
                      }
                    },
                    icon: SizedBox.square(
                      dimension: size,
                      child: Center(
                        child: CrossFade(
                          showChild: showPlayButton,
                          duration: const Duration(milliseconds: 100),
                          secondChild: const Center(
                            child: Padding(
                              padding: EdgeInsets.all(8),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          child: SubValue<StreamSubscription<bool>>(
                            create: () {
                              if (player.state.playing) {
                                animationController.forward();
                              } else {
                                animationController.reverse();
                              }
                              return player.stream.playing.listen((event) {
                                if (event) {
                                  animationController.forward();
                                } else {
                                  animationController.reverse();
                                }
                              });
                            },
                            keys: [player, animationController],
                            dispose: (value) => value.cancel(),
                            builder: (context, _) => AnimatedBuilder(
                              animation: animationController,
                              builder: (context, child) => AnimatedIcon(
                                icon: AnimatedIcons.play_pause,
                                progress: animationController,
                                size: size,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class VideoBar extends StatefulWidget {
  const VideoBar({super.key, required this.player});

  final VideoPlayer player;

  @override
  State<VideoBar> createState() => _VideoBarState();
}

class _VideoBarState extends State<VideoBar> {
  bool playing = false;
  bool seeking = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  Duration buffer = Duration.zero;

  List<StreamSubscription> subscriptions = [];

  @override
  void initState() {
    super.initState();
    playing = widget.player.state.playing;
    position = widget.player.state.position;
    duration = widget.player.state.duration;
    buffer = widget.player.state.buffer;
    subscriptions.addAll([
      widget.player.stream.playing.listen((event) {
        setState(() {
          playing = event;
        });
      }),
      widget.player.stream.completed.listen((event) {
        setState(() {
          position = Duration.zero;
        });
      }),
      widget.player.stream.position.listen((event) {
        setState(() {
          if (!seeking) position = event;
        });
      }),
      widget.player.stream.duration.listen((event) {
        setState(() {
          duration = event;
        });
      }),
      widget.player.stream.buffer.listen((event) {
        setState(() {
          buffer = event;
        });
      }),
    ]);
  }

  @override
  void dispose() {
    super.dispose();
    for (final s in subscriptions) {
      s.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ScaffoldFrameChild(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const VideoServiceVolumeControl(),
                  const SizedBox(width: 4),
                  Text(position.toString().substring(2, 7)),
                  Flexible(
                    child: Slider(
                      max: duration.inMilliseconds.toDouble(),
                      value: position.inMilliseconds.toDouble().clamp(
                        0.0,
                        duration.inMilliseconds.toDouble(),
                      ),
                      secondaryTrackValue: buffer.inMilliseconds
                          .toDouble()
                          .clamp(0.0, duration.inMilliseconds.toDouble()),
                      onChangeStart: (e) {
                        seeking = true;
                        ScaffoldFrame.maybeOf(
                          context,
                        )?.toggleFrame(shown: true);
                      },
                      onChanged: position.inMilliseconds > 0
                          ? (e) {
                              setState(() {
                                position = Duration(milliseconds: e ~/ 1);
                              });
                            }
                          : null,
                      onChangeEnd: (e) {
                        seeking = false;
                        widget.player.seek(Duration(milliseconds: e ~/ 1));
                        ScaffoldFrame.maybeOf(
                          context,
                        )?.toggleFrame(shown: false);
                      },
                    ),
                  ),
                  Text(duration.toString().substring(2, 7)),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: Navigator.of(context).maybePop,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.fullscreen_exit,
                        size: 24,
                        color: Theme.of(context).iconTheme.color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InlineVideoTimeline extends StatefulWidget {
  const InlineVideoTimeline({super.key, required this.player});

  final VideoPlayer player;

  @override
  State<InlineVideoTimeline> createState() => _InlineVideoTimelineState();
}

class _InlineVideoTimelineState extends State<InlineVideoTimeline> {
  bool seeking = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  Duration buffer = Duration.zero;

  final List<StreamSubscription> subscriptions = [];

  @override
  void initState() {
    super.initState();
    position = widget.player.state.position;
    duration = widget.player.state.duration;
    buffer = widget.player.state.buffer;
    subscriptions.addAll([
      widget.player.stream.completed.listen((event) {
        setState(() {
          position = Duration.zero;
        });
      }),
      widget.player.stream.position.listen((event) {
        if (seeking) return;
        setState(() {
          position = event;
        });
      }),
      widget.player.stream.duration.listen((event) {
        setState(() {
          duration = event;
        });
      }),
      widget.player.stream.buffer.listen((event) {
        setState(() {
          buffer = event;
        });
      }),
    ]);
  }

  @override
  void dispose() {
    for (final s in subscriptions) {
      s.cancel();
    }
    super.dispose();
  }

  String _format(Duration value) {
    final text = value.toString();
    if (text.length < 7) return text;
    return text.substring(2, 7);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.labelSmall;

    final maxMillis = duration.inMilliseconds.toDouble();
    final hasDuration = maxMillis > 0;
    final clampedPosition = hasDuration
        ? position.inMilliseconds
            .toDouble()
            .clamp(0.0, maxMillis)
        : 0.0;
    final clampedBuffer = hasDuration
        ? buffer.inMilliseconds
            .toDouble()
            .clamp(0.0, maxMillis)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Text(
            _format(position),
            style: textStyle,
          ),
          Expanded(
            child: Slider(
              max: hasDuration ? maxMillis : 1,
              value: clampedPosition,
              secondaryTrackValue: clampedBuffer,
              onChangeStart: hasDuration
                  ? (value) {
                      setState(() {
                        seeking = true;
                      });
                    }
                  : null,
              onChanged: hasDuration
                  ? (value) {
                      setState(() {
                        position = Duration(milliseconds: value ~/ 1);
                      });
                    }
                  : null,
              onChangeEnd: hasDuration
                  ? (value) {
                      setState(() {
                        seeking = false;
                      });
                      widget.player.seek(
                        Duration(milliseconds: value ~/ 1),
                      );
                    }
                  : null,
            ),
          ),
          Text(
            _format(duration),
            style: textStyle,
          ),
        ],
      ),
    );
  }
}


class VideoGesture extends StatefulWidget {
  const VideoGesture({super.key, required this.forward, required this.player});

  final bool forward;
  final VideoPlayer player;

  @override
  State<VideoGesture> createState() => _VideoGestureState();
}

class _VideoGestureState extends State<VideoGesture>
    with SingleTickerProviderStateMixin {
  late AnimationController animationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  late final Animation<double> fadeAnimation = CurvedAnimation(
    parent: animationController,
    curve: Curves.easeInOut,
  );
  int combo = 0;
  Timer? comboReset;

  @override
  void dispose() {
    comboReset?.cancel();
    animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTap: () async {
        final current = widget.player.state.position;
        final boundOnZero = current == Duration.zero;
        final boundOnEnd = current == widget.player.state.duration;
        if ((!widget.forward && boundOnZero) ||
            (widget.forward && boundOnEnd)) {
          return;
        }

        var target = current;
        if (widget.forward) {
          target += const Duration(seconds: 10);
        } else {
          target -= const Duration(seconds: 10);
        }
        setState(() {
          combo++;
        });

        widget.player.seek(target);
        comboReset?.cancel();
        comboReset = Timer(
          const Duration(milliseconds: 900),
          () => setState(() => combo = 0),
        );
        await animationController.forward();
        await animationController.reverse();
      },
      child: FadeTransition(
        opacity: fadeAnimation,
        child: Stack(
          children: [
            IconMessage(
              icon: Icon(
                widget.forward ? Icons.fast_forward : Icons.fast_rewind,
                color: Colors.white,
              ),
              title: Text(
                '${10 * combo} seconds',
                style: const TextStyle(color: Colors.white),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.maxHeight * 2;
                return AnimatedBuilder(
                  animation: fadeAnimation,
                  builder: (context, child) => Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        right: widget.forward
                            ? null
                            : constraints.maxWidth * 0.2,
                        left: widget.forward
                            ? constraints.maxWidth * 0.2
                            : null,
                        child: Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            color: Theme.of(context).splashColor,
                            borderRadius: widget.forward
                                ? BorderRadius.only(
                                    topLeft: Radius.circular(size),
                                    bottomLeft: Radius.circular(size),
                                  )
                                : BorderRadius.only(
                                    topRight: Radius.circular(size),
                                    bottomRight: Radius.circular(size),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class VideoGestures extends StatelessWidget {
  const VideoGestures({super.key, required this.player, required this.child});

  final Widget child;
  final VideoPlayer player;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        alignment: Alignment.center,
        children: [
          child,
          Positioned.fill(
            child: Row(
              children: [
                Expanded(child: VideoGesture(forward: false, player: player)),
                SizedBox(width: constraints.maxWidth * 0.1),
                Expanded(child: VideoGesture(forward: true, player: player)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PostVideoRoute extends StatefulWidget {
  const PostVideoRoute({
    super.key,
    required this.child,
    required this.post,
    this.stopOnDispose = true,
  });

  final Widget child;
  final Post post;
  final bool stopOnDispose;

  static PostVideoRouteState of(BuildContext context) =>
      context.findAncestorStateOfType<PostVideoRouteState>()!;

  static PostVideoRouteState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<PostVideoRouteState>();

  @override
  State<PostVideoRoute> createState() => PostVideoRouteState();
}

class PostVideoRouteState extends State<PostVideoRoute>
    with DefaultRouteAware<PostVideoRoute> {
  late VideoPlayer? player;
  bool _keepPlaying = false;
  bool _startedAutoplay = false;

  void keepPlaying() => _keepPlaying = true;

  @override
  void didPushNext() {
    super.didPushNext();
    if (_keepPlaying) {
      _keepPlaying = false;
    } else {
      player?.pause();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    player = widget.post.getVideo(context);
    if (!_startedAutoplay && player != null) {
      final settings = context.read<Settings>();
      if (settings.autoplayVideos.value && !player!.state.playing) {
        player!.play();
        _startedAutoplay = true;
      }
    }
  }

  @override
  void dispose() {
    if (widget.stopOnDispose) {
      player?.pause();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Size? videoOutputSize({
  required double width,
  required double height,
  required double devicePixelRatio,
}) {
  if (!width.isFinite ||
      !height.isFinite ||
      !devicePixelRatio.isFinite ||
      width <= 0 ||
      height <= 0 ||
      devicePixelRatio <= 0) {
    return null;
  }
  final outputWidth = (width * devicePixelRatio).round();
  final outputHeight = (height * devicePixelRatio).round();
  if (outputWidth <= 0 || outputHeight <= 0) return null;
  return Size(outputWidth.toDouble(), outputHeight.toDouble());
}

class VideoOutputSize extends StatefulWidget {
  const VideoOutputSize({
    super.key,
    required this.controller,
    required this.width,
    required this.height,
    required this.child,
  });

  final VideoController controller;
  final double width;
  final double height;
  final Widget child;

  @override
  State<VideoOutputSize> createState() => _VideoOutputSizeState();
}

class _VideoOutputSizeState extends State<VideoOutputSize> {
  Size? _outputSize;
  Size? _pendingSize;
  Timer? _resizeTimer;
  StreamSubscription<VideoParams>? _videoParamsSubscription;

  @override
  void initState() {
    super.initState();
    _listenToVideoParams();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateSize();
  }

  @override
  void didUpdateWidget(covariant VideoOutputSize oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _outputSize = null;
      _pendingSize = null;
      _resizeTimer?.cancel();
      _listenToVideoParams();
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.width != widget.width ||
        oldWidget.height != widget.height) {
      _updateSize();
    }
  }

  void _listenToVideoParams() {
    _videoParamsSubscription?.cancel();
    _videoParamsSubscription = widget.controller.player.stream.videoParams
        .listen((_) {
          final size = _outputSize;
          if (size != null) _setSize(size);
        });
  }

  void _setSize(Size size) {
    widget.controller
        .setSize(width: size.width.round(), height: size.height.round())
        .ignore();
  }

  void _updateSize() {
    final size = videoOutputSize(
      width: widget.width,
      height: widget.height,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    if (size == null || size == _outputSize) return;
    if (_outputSize == null) {
      _outputSize = size;
      _setSize(size);
      return;
    }
    _pendingSize = size;
    _resizeTimer?.cancel();
    _resizeTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      final pending = _pendingSize;
      if (pending == null || pending == _outputSize) return;
      _outputSize = pending;
      _setSize(pending);
    });
  }

  @override
  void dispose() {
    _resizeTimer?.cancel();
    _videoParamsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class PostVideoWidget extends StatelessWidget {
  const PostVideoWidget({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final player = post.getVideo(context)!;

    Widget placeholder() {
      return PostImageWidget(
        post: post,
        size: PostImageSize.sample,
        fit: BoxFit.cover,
        showProgress: false,
        lowResCacheSize: context.watch<ImageCacheSize?>()?.size,
      );
    }

    final aspectRatio = post.width / post.height;
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          var w = constraints.maxWidth;
          var h = constraints.maxHeight;
          if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) {
            final size = MediaQuery.sizeOf(context);
            final maxW = size.width.isFinite ? size.width : 1920.0;
            final maxH = size.height.isFinite ? size.height : 1080.0;
            if (maxW / aspectRatio <= maxH) {
              w = maxW;
              h = maxW / aspectRatio;
            } else {
              h = maxH;
              w = maxH * aspectRatio;
            }
          }
          if (w < 2 || h < 2) return placeholder();
          return VideoOutputSize(
            controller: player.controller,
            width: w,
            height: h,
            child: SubStream<bool>(
              create: () => player.initialized,
              keys: [player],
              builder: (context, snapshot) {
                final initialized = snapshot.data ?? player.isInitialized;
                if (!initialized) return placeholder();
                return Video(
                  controller: player.controller,
                  width: w,
                  height: h,
                  controls: null,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
