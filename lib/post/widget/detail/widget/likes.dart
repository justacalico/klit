// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kilt/app/app.dart';
import 'package:kilt/client/client.dart';
import 'package:kilt/l10n/gen/app_localizations.dart';
import 'package:kilt/post/post.dart';
import 'package:kilt/post/widget/detail/widget/desktop_camera_dialog.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:like_button/like_button.dart';
import 'package:path_provider/path_provider.dart';

class LikeDisplay extends StatelessWidget {
  const LikeDisplay({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final hasLogin = context.watch<Client>().hasLogin;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final cupertino = CupertinoTheme.of(context);
    final primary = cupertino.primaryColor;
    final iconColor = theme.iconTheme.color ?? theme.colorScheme.onSurface;
    final voteStatus = post.vote.status;
    final settings = context.read<Settings>();
    final isMobile = MediaQuery.sizeOf(context).width < mobileBreakpoint;

    Widget buildStat({
      required IconData icon,
      required String label,
      required String value,
      Color? color,
    }) {
      final textTheme = theme.textTheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color ?? iconColor),
          const SizedBox(height: 6),
          Text(
            value,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: textTheme.labelSmall?.color?.withValues(alpha: 0.7),
            ),
          ),
        ],
      );
    }

    return ValueListenableBuilder<bool>(
      valueListenable: settings.postActionBarFloatingMobile,
      builder: (context, floatingMobile, _) {
        final showInlineActions = hasLogin && !(floatingMobile && isMobile);
        return Column(
          children: [
            if (showInlineActions) PostDetailPinnedActions(post: post),
            Card(
              margin: EdgeInsets.only(top: showInlineActions ? 10 : 12),
              color: theme.colorScheme.surfaceContainerHigh,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    buildStat(
                      icon: Icons.thumb_up,
                      label: l10n.commonScore,
                      value: formatCompactNumber(post.vote.score),
                      color: voteStatus == VoteStatus.upvoted
                          ? primary
                          : iconColor,
                    ),
                    buildStat(
                      icon: Icons.favorite,
                      label: l10n.postFavorites,
                      value: formatCompactNumber(post.favCount),
                      color: post.isFavorited ? Colors.pinkAccent : iconColor,
                    ),
                    buildStat(
                      icon: Icons.comment,
                      label: l10n.postComments,
                      value: formatCompactNumber(post.commentCount),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class PostDetailPinnedActions extends StatelessWidget {
  const PostDetailPinnedActions({
    super.key,
    required this.post,
    this.floating = false,
  });

  final Post post;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final hasLogin = context.watch<Client>().hasLogin;
    if (!hasLogin) {
      return const SizedBox.shrink();
    }
    final settings = context.read<Settings>();
    return ValueListenableBuilder<String>(
      valueListenable: settings.postActionBarActions,
      builder: (context, rawActions, _) {
        final actions = PostActionPreferences.decode(rawActions);
        final buttons = _buildActionButtons(
          context: context,
          post: post,
          settings: settings,
          actions: actions,
        );
        if (buttons.isEmpty) {
          return const SizedBox.shrink();
        }

        final strip = _PostDetailActionButtonStrip(buttons: buttons);
        if (!floating) {
          return Card(
            margin: const EdgeInsets.only(top: 12),
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: strip,
            ),
          );
        }

        final colorScheme = Theme.of(context).colorScheme;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final barBg = isDark
            ? Theme.of(context).canvasColor
            : colorScheme.surfaceContainerHigh;
        return Container(
          decoration: BoxDecoration(
            color: barBg,
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: strip,
        );
      },
    );
  }
}

class _PostDetailActionButtonStrip extends StatelessWidget {
  const _PostDetailActionButtonStrip({required this.buttons});

  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const minButtonWidth = 72.0;
        const gap = 8.0;
        final count = buttons.length;
        final availableWidth = constraints.maxWidth - (gap * (count - 1));
        final fittedWidth = availableWidth / count;
        final buttonWidth = fittedWidth < minButtonWidth
            ? minButtonWidth
            : fittedWidth;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              children: [
                for (var i = 0; i < count; i++) ...[
                  SizedBox(width: buttonWidth, child: buttons[i]),
                  if (i != count - 1) const SizedBox(width: gap),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

List<Widget> _buildActionButtons({
  required BuildContext context,
  required Post post,
  required Settings settings,
  required List<PostActionId> actions,
}) {
  final theme = Theme.of(context);
  final l10n = AppLocalizations.of(context);
  final cupertino = CupertinoTheme.of(context);
  final primary = cupertino.primaryColor;
  final iconColor = theme.iconTheme.color ?? theme.colorScheme.onSurface;
  final voteStatus = post.vote.status;

  Future<void> vote({required bool upvote, required bool isLiked}) async {
    final controller = context.read<PostController>();
    final messenger = ScaffoldMessenger.of(context);
    controller.vote(post: post, upvote: upvote, replace: !isLiked).then((
      value,
    ) {
      if (!value) {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 1),
            content: Text(
              l10n.postFailedVote(upvote ? 'upvote' : 'downvote', post.id),
            ),
          ),
        );
      }
    });
  }

  Future<void> toggleFavorite() async {
    await _toggleFavorite(
      context: context,
      post: post,
      isLiked: post.isFavorited,
    );
  }

  Future<void> share() async =>
      Share.text(context, context.read<Client>().withHost(post.link));

  Future<void> download() async => postDownloadingNotification(context, {post});

  Future<void> browse() async =>
      launch(context.read<Client>().withHost(post.link));

  Widget buildControlButton({
    required String keyId,
    required String semanticLabel,
    required IconData icon,
    required bool active,
    required VoidCallback? onPressed,
    Widget? child,
  }) {
    final bgColor = active
        ? primary.withValues(alpha: 0.9)
        : primary.withValues(alpha: 0.2);
    final fgColor = active ? theme.colorScheme.onPrimary : iconColor;

    return _AnimatedPostActionButton(
      key: ValueKey<String>('post_action_$keyId'),
      semanticLabel: semanticLabel,
      icon: icon,
      active: active,
      backgroundColor: bgColor,
      foregroundColor: fgColor,
      onPressed: onPressed,
      child: child,
    );
  }

  final buttons = <Widget>[];
  for (final action in actions) {
    switch (action) {
      case PostActionId.upvote:
        buttons.add(
          buildControlButton(
            keyId: action.key,
            semanticLabel: action.label,
            icon: voteStatus == VoteStatus.upvoted
                ? Icons.thumb_up
                : Icons.thumb_up_alt_outlined,
            active: voteStatus == VoteStatus.upvoted,
            onPressed: () {
              HapticFeedback.selectionClick();
              vote(upvote: true, isLiked: voteStatus == VoteStatus.upvoted);
            },
          ),
        );
      case PostActionId.downvote:
        buttons.add(
          buildControlButton(
            keyId: action.key,
            semanticLabel: action.label,
            icon: voteStatus == VoteStatus.downvoted
                ? Icons.thumb_down
                : Icons.thumb_down_alt_outlined,
            active: voteStatus == VoteStatus.downvoted,
            onPressed: () {
              HapticFeedback.selectionClick();
              vote(upvote: false, isLiked: voteStatus == VoteStatus.downvoted);
            },
          ),
        );
      case PostActionId.favorite:
        buttons.add(
          buildControlButton(
            keyId: action.key,
            semanticLabel: action.label,
            icon: post.isFavorited ? Icons.favorite : Icons.favorite_border,
            active: post.isFavorited,
            onPressed: () {
              HapticFeedback.selectionClick();
              toggleFavorite();
            },
          ),
        );
      case PostActionId.share:
        buttons.add(
          buildControlButton(
            keyId: action.key,
            semanticLabel: action.label,
            icon: Icons.share_outlined,
            active: false,
            onPressed: () {
              HapticFeedback.selectionClick();
              share();
            },
          ),
        );
      case PostActionId.download:
        if (post.file != null && PlatformCapabilities.supportsFileDownloads) {
          buttons.add(
            buildControlButton(
              keyId: action.key,
              semanticLabel: action.label,
              icon: Icons.file_download_outlined,
              active: false,
              onPressed: () {
                HapticFeedback.selectionClick();
                download();
              },
            ),
          );
        }
      case PostActionId.browse:
        buttons.add(
          buildControlButton(
            keyId: action.key,
            semanticLabel: action.label,
            icon: Icons.open_in_browser_outlined,
            active: false,
            onPressed: () {
              HapticFeedback.selectionClick();
              browse();
            },
          ),
        );
      case PostActionId.iFinished:
        if (PlatformCapabilities.supportsIFinished) {
          final enabled = settings.iFinishedEnabled.value;
          buttons.add(
            _IFinishedButton(
              post: post,
              settings: settings,
              theme: theme,
              primary: primary,
              iconColor: iconColor,
              enabled: enabled,
              buildControlButton: buildControlButton,
            ),
          );
        }
    }
  }
  return buttons;
}

class _IFinishedButton extends StatefulWidget {
  const _IFinishedButton({
    required this.post,
    required this.settings,
    required this.theme,
    required this.primary,
    required this.iconColor,
    required this.enabled,
    required this.buildControlButton,
  });

  final Post post;
  final Settings settings;
  final ThemeData theme;
  final Color primary;
  final Color iconColor;
  final bool enabled;
  final Widget Function({
    required String keyId,
    required String semanticLabel,
    required IconData icon,
    required bool active,
    required VoidCallback? onPressed,
    Widget? child,
  })
  buildControlButton;

  @override
  State<_IFinishedButton> createState() => _IFinishedButtonState();
}

class _IFinishedButtonState extends State<_IFinishedButton> {
  bool _lock = false;

  Future<void> _onTap() async {
    if (_lock || !widget.enabled) return;
    setState(() => _lock = true);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _lock = false);
    });
    HapticFeedback.selectionClick();
    final client = context.read<Client>();
    String? photoPath;
    final requestPhoto = widget.settings.iFinishedRequestPhoto.value;
    if (requestPhoto && PlatformCapabilities.hasFileSystem) {
      final isDesktop = PlatformCapabilities.isDesktop;
      if (isDesktop) {
        final source = await _showPhotoSourceSheet(context);
        if (source == null) {
          setState(() => _lock = false);
          return;
        }
        if (source == _PhotoSource.skip) {
          // skip: no photo
        } else if (!mounted) {
          return;
        } else if (source == _PhotoSource.camera) {
          final path = await showDesktopCameraDialog(context);
          if (path != null) photoPath = path;
        } else {
          final picker = ImagePicker();
          final file = await picker.pickImage(source: ImageSource.gallery);
          if (file != null) {
            final dir = await getTemporaryDirectory();
            final name =
                'finish_${widget.post.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final dest = File('${dir.path}/$name');
            await dest.writeAsBytes(await file.readAsBytes());
            photoPath = dest.path;
          }
        }
      } else {
        final source = await _showPhotoSourceSheet(context);
        if (source == null) {
          setState(() => _lock = false);
          return;
        }
        if (source != _PhotoSource.skip) {
          final picker = ImagePicker();
          final sourceType = source == _PhotoSource.camera
              ? ImageSource.camera
              : ImageSource.gallery;
          final file = await picker.pickImage(source: sourceType);
          if (file != null) {
            final dir = await getTemporaryDirectory();
            final name =
                'finish_${widget.post.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final dest = File('${dir.path}/$name');
            await dest.writeAsBytes(await file.readAsBytes());
            photoPath = dest.path;
          }
        }
      }
    }
    await client.finishes.add(widget.post.id, photoPath);
  }

  @override
  Widget build(BuildContext context) {
    const action = PostActionId.iFinished;
    final effectiveEnabled = widget.enabled && !_lock;
    final client = context.read<Client>();
    return StreamBuilder<int>(
      stream: client.finishes.watchCountForPost(widget.post.id),
      initialData: 0,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        final fgColor = widget.iconColor;
        final child = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 64),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.checkmark_circle, size: 20, color: fgColor),
                const SizedBox(width: 4),
                Text(
                  '(${_compactCount(count)})',
                  style: widget.theme.textTheme.labelMedium?.copyWith(
                    color: fgColor,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.clip,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        );
        return widget.buildControlButton(
          keyId: action.key,
          semanticLabel: action.label,
          icon: CupertinoIcons.checkmark_circle,
          active: false,
          onPressed: effectiveEnabled ? _onTap : null,
          child: child,
        );
      },
    );
  }
}

String _compactCount(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) {
    final s = '${(n / 1000).toStringAsFixed(1)}K';
    return s.endsWith('.0K') ? '${(n / 1000).round()}K' : s;
  }
  final s = '${(n / 1000000).toStringAsFixed(1)}M';
  return s.endsWith('.0M') ? '${(n / 1000000).round()}M' : s;
}

enum _PhotoSource { camera, gallery, skip }

Future<_PhotoSource?> _showPhotoSourceSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  return showDialog<_PhotoSource>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(l10n.postTakePhoto),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, _PhotoSource.camera),
          child: ListMenuTile(
            leading: const Icon(Icons.camera_alt),
            title: Text(l10n.commonCamera),
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, _PhotoSource.gallery),
          child: ListMenuTile(
            leading: const Icon(Icons.photo_library),
            title: Text(l10n.commonGallery),
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, _PhotoSource.skip),
          child: ListMenuTile(
            leading: const Icon(Icons.skip_next),
            title: Text(l10n.commonSkip),
          ),
        ),
      ],
    ),
  );
}

class _AnimatedPostActionButton extends StatefulWidget {
  const _AnimatedPostActionButton({
    super.key,
    required this.semanticLabel,
    required this.icon,
    required this.active,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
    this.child,
  });

  final String semanticLabel;
  final IconData icon;
  final bool active;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onPressed;
  final Widget? child;

  @override
  State<_AnimatedPostActionButton> createState() =>
      _AnimatedPostActionButtonState();
}

class _AnimatedPostActionButtonState extends State<_AnimatedPostActionButton> {
  bool _pressed = false;
  double _activeScale = 1;

  @override
  void didUpdateWidget(covariant _AnimatedPostActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      setState(() => _activeScale = 1.06);
      Future<void>.delayed(const Duration(milliseconds: 170), () {
        if (!mounted) return;
        setState(() => _activeScale = 1);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _activeScale,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: Duration(milliseconds: _pressed ? 90 : 140),
          curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
          child: Listener(
            onPointerDown: (_) => setState(() => _pressed = true),
            onPointerUp: (_) => setState(() => _pressed = false),
            onPointerCancel: (_) => setState(() => _pressed = false),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: widget.backgroundColor,
              ),
              child: CupertinoButton(
                onPressed: widget.onPressed,
                padding: const EdgeInsets.symmetric(vertical: 10),
                minimumSize: Size.zero,
                child:
                    widget.child ??
                    Icon(widget.icon, size: 20, color: widget.foregroundColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: () {},
      child: LikeButton(
        isLiked: post.isFavorited,
        circleColor: const CircleColor(start: Colors.pink, end: Colors.red),
        bubblesColor: const BubblesColor(
          dotPrimaryColor: Colors.pink,
          dotSecondaryColor: Colors.red,
        ),
        likeBuilder: (isLiked) => Icon(
          Icons.favorite,
          color: isLiked ? Colors.pinkAccent : IconTheme.of(context).color,
        ),
        onTap: (isLiked) async {
          return _toggleFavorite(
            context: context,
            post: post,
            isLiked: isLiked,
          );
        },
      ),
    );
  }
}

Future<bool> _toggleFavorite({
  required BuildContext context,
  required Post post,
  required bool isLiked,
}) async {
  final l10n = AppLocalizations.of(context);
  final controller = context.read<PostController>();
  final messenger = ScaffoldMessenger.of(context);
  if (isLiked) {
    controller.unfav(post).then((value) {
      if (!value) {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 1),
            content: Text(l10n.postUnfavoriteFailed(post.id)),
          ),
        );
      }
    });
    return false;
  } else {
    final upvote = context.read<Settings>().upvoteFavs.value;
    controller.fav(post).then((value) {
      if (value) {
        if (upvote) {
          controller.vote(
            post: controller.postById(post.id)!,
            upvote: true,
            replace: true,
          );
        }
      } else {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 1),
            content: Text(l10n.postFavoriteFailed(post.id)),
          ),
        );
      }
    });
    return true;
  }
}
