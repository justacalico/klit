// SPDX-License-Identifier: AGPL-3.0

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kilt/app/app.dart';
import 'package:kilt/client/client.dart';
import 'package:kilt/post/post.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:kilt/tag/tag.dart';

extension PostTagging on Post {
  bool hasTag(String tag) {
    if (tag.trim().isEmpty) return false;

    if (tag.contains(':')) {
      final identifier = tag.split(':')[0];
      final value = tag.split(':')[1];
      switch (identifier) {
        case 'id':
          return id == int.tryParse(value);
        case 'rating':
          return rating == Rating.values.asNameMap()[value] ||
              value == rating.titleName.toLowerCase();
        case 'type':
          return ext.toLowerCase() == value.toLowerCase();
        case 'width':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(width);
        case 'height':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(height);
        case 'filesize':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(size);
        case 'score':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(vote.score);
        case 'favcount':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(favCount);
        case 'fav':
          return isFavorited;
        case 'uploader':
        case 'user':
        case 'userid':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(uploaderId);
        case 'username':
          // This cannot be implemented, as it requires a user lookup
          return false;
        case 'pool':
          return pools?.contains(int.tryParse(value)) ?? false;
        case 'tagcount':
          final range = NumberRange.tryParse(value);
          if (range == null) return false;
          return range.has(
            tags.values.fold<int>(
              0,
              (previousValue, element) => previousValue + element.length,
            ),
          );
      }
    }

    return tags.values.any((category) => category.contains(tag.toLowerCase()));
  }
}

extension PostDenying on Post {
  bool isDeniedBy(List<String> denylist) =>
      getDeniers(denylist).iterator.moveNext();

  Iterable<String> getDeniers(List<String> denylist) sync* {
    for (var line in denylist) {
      line = line.trim();
      if (line.isEmpty) continue;

      final hash = line.indexOf('#');
      if (hash != -1) {
        line = line.substring(0, hash).trim();
        if (line.isEmpty) continue;
      }

      var pass = true;
      var isOptional = false;
      var hasOptional = false;

      for (var tag in line.split(' ')) {
        if (tagToRaw(tag).isEmpty) continue;

        var optional = false;
        var inverted = false;

        if (tag[0] == '~') {
          optional = true;
          tag = tag.substring(1);
        }

        if (tag[0] == '-') {
          inverted = true;
          tag = tag.substring(1);
        }

        var matches = hasTag(tag);

        if (inverted) {
          matches = !matches;
        }

        if (optional) {
          isOptional = true;
          if (matches) {
            hasOptional = true;
          }
        } else {
          if (!matches) {
            pass = false;
            break;
          }
        }
      }

      if (pass && isOptional) {
        pass = hasOptional;
      }

      if (!pass) continue;

      yield line;
    }
  }
}

enum PostType { image, video, unsupported }

extension PostTyping on Post {
  PostType get type {
    switch (ext) {
      case 'mp4':
      case 'webm':
      case 'gif':
        if (PlatformCapabilities.hasVideos) {
          return PostType.video;
        }
        return PostType.unsupported;
      case 'webp':
      case 'png':
        if ((duration ?? 0) <= 0) return PostType.image;
        if (PlatformCapabilities.hasVideos) {
          return PostType.video;
        }
        return PostType.unsupported;
      case 'swf':
        return PostType.unsupported;
      default:
        return PostType.image;
    }
  }
}

extension PostVideoPlaying on Post {
  VideoPlayer? getVideo(BuildContext context, {bool? listen}) {
    if (type != PostType.video || file == null) return null;
    VideoService service;
    if (listen ?? true) {
      service = context.watch<VideoService>();
    } else {
      service = context.read<VideoService>();
    }
    Settings settings;
    if (listen ?? true) {
      settings = context.watch<Settings>();
    } else {
      settings = context.read<Settings>();
    }

    final target = settings.videoResolution.value;
    var closestUrl = file!;
    int? closestDifference;

    if (variants != null && variants!.isNotEmpty) {
      for (final MapEntry(:key, :value) in variants!.entries) {
        if (value == null) continue;
        if (!value.endsWith('mp4') &&
            !value.endsWith('webm') &&
            !value.endsWith('gif')) {
          continue;
        }
        final dimensions = key.split('x').map(int.parse).toList();
        final pixelSize = dimensions[0] * dimensions[1];
        final difference = (target.pixels - pixelSize).abs();

        if (closestDifference == null || difference < closestDifference) {
          closestDifference = difference;
          closestUrl = value;
        }
      }
    }

    return service.getVideo(WebProxyConfig.rewrite(closestUrl));
  }
}

extension PostLinking on Post {
  static String getPostLink(int id) => '/posts/$id';

  String get link => getPostLink(id);
}

mixin PostActionController<KeyType> on ClientDataController<KeyType, Post> {
  Post? postById(int id) {
    final index = rawItems?.indexWhere((e) => e.id == id) ?? -1;
    if (index == -1) {
      return null;
    }
    return rawItems![index];
  }

  void replacePost(Post post) =>
      updateItem(rawItems?.indexWhere((e) => e.id == post.id) ?? -1, post);

  Future<bool> fav(Post post) async {
    assertOwnsItem(post);
    replacePost(post.copyWith(isFavorited: true, favCount: post.favCount + 1));
    try {
      await client.posts.addFavorite(post.id);
      evictCache();
      return true;
    } on ClientException {
      replacePost(
        post.copyWith(isFavorited: false, favCount: post.favCount - 1),
      );
      return false;
    }
  }

  Future<bool> unfav(Post post) async {
    assertOwnsItem(post);
    replacePost(post.copyWith(isFavorited: false, favCount: post.favCount - 1));
    try {
      await client.posts.removeFavorite(post.id);
      evictCache();
      return true;
    } on ClientException {
      replacePost(
        post.copyWith(isFavorited: true, favCount: post.favCount + 1),
      );
      return false;
    }
  }

  Future<bool> vote({
    required Post post,
    required bool upvote,
    required bool replace,
  }) async {
    assertOwnsItem(post);
    post = post.copyWith(vote: post.vote.withVote(upvote, replace));
    replacePost(post);
    try {
      await client.posts.vote(post.id, upvote, replace);
      evictCache();
      return true;
    } on ClientException {
      return false;
    }
  }

  Future<void> resetPost(Post post) async {
    assertOwnsItem(post);
    replacePost(await client.posts.get(id: post.id, force: true));
    evictCache();
  }

  // TODO: create a PostUpdate Object instead of a Map
  Future<void> updatePost(Post post, Map<String, String?> body) async {
    assertOwnsItem(post);
    await client.posts.update(post.id, body);
    await resetPost(post);
  }
}
