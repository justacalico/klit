// SPDX-License-Identifier: AGPL-3.0

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:kilt/post/post.dart';
import 'package:kilt/shared/shared.dart';

enum PostImageSize { preview, sample, file }

String? postImageUrl(Post post, PostImageSize size) {
  if (size == PostImageSize.sample &&
      post.type == PostType.video &&
      {'gif', 'webp', 'png'}.contains(post.ext)) {
    return post.preview ?? post.sample;
  }
  return switch (size) {
    PostImageSize.preview => post.preview,
    PostImageSize.sample => post.sample,
    PostImageSize.file => post.file,
  };
}

Future<void> preloadPostImage({
  required BuildContext context,
  required Post post,
  required PostImageSize size,
}) async {
  final url = postImageUrl(post, size);
  if (post.type != PostType.image) return;
  if (url != null) {
    context.read<BaseCacheManager>().downloadFile(url);
  }
}

Future<void> preloadPostImages({
  required BuildContext context,
  required int index,
  required List<Post> posts,
  required PostImageSize size,
  int reach = 1,
}) async {
  for (var i = -(reach + 1); i < reach; i++) {
    final target = index + 1 + i;
    if (0 < target && target < posts.length) {
      final post = posts[target];
      if (post.type == PostType.image && post.file != null) {
        if (!context.mounted) return;
        await preloadPostImage(context: context, post: post, size: size);
      }
    }
  }
}
