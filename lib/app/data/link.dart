// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter_custom_tabs/flutter_custom_tabs.dart' as tabs;
import 'package:go_router/go_router.dart';
import 'package:kilt/app/routing/app_routes.dart';
import 'package:kilt/pool/pool.dart';
import 'package:kilt/post/post.dart';
import 'package:kilt/reply/reply.dart';
import 'package:kilt/topic/topic.dart';
import 'package:kilt/wiki/wiki.dart';
import 'package:path_to_regexp/path_to_regexp.dart';
import 'package:url_launcher/url_launcher.dart' as urls;

Future<void> launch(String url) async {
  final uri = Uri.parse(url);
  if (!kIsWeb &&
      (Platform.isAndroid || Platform.isIOS) &&
      ['e621.net', 'e926.net'].contains(uri.host)) {
    await tabs.launchUrl(
      uri,
      customTabsOptions: const tabs.CustomTabsOptions(
        browser: tabs.CustomTabsBrowserConfiguration(
          prefersDefaultBrowser: true,
        ),
      ),
    );
  } else {
    await urls.launchUrl(uri, mode: urls.LaunchMode.externalApplication);
  }
}

const String queryDivider = r'[^\s/?&#]';
const String _showEnding = ':_(s|/show)';

enum LinkType { post, pool, user, wiki, topic, reply }

class Link {
  const Link({required this.type, this.id, this.query});

  final LinkType type;
  final Object? id;
  final Map<String, String>? query;
}

@immutable
// ignore: one_member_abstracts
abstract class LinkParser {
  const LinkParser();

  Link? parse(String link);
}

class LeafLinkParser extends LinkParser {
  const LeafLinkParser({required this.path, required this.transformer});

  final String path;
  final Link? Function(Map<String, String> args, Map<String, String>? query)
  transformer;

  @override
  Link? parse(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null) return null;

    final names = <String>[];
    final Match? match = pathToRegExp(
      path,
      parameters: names,
      caseSensitive: false,
    ).firstMatch(uri.path);

    if (match != null) {
      final arguments = extract(names, match);
      Map<String, String>? query = uri.queryParameters;
      if (query.isEmpty) query = null;
      return transformer(arguments, query);
    }

    return null;
  }
}

abstract class BranchLinkParser extends LinkParser {
  const BranchLinkParser();

  List<LinkParser> get parsers;

  @override
  Link? parse(String link) {
    for (final parser in parsers) {
      final result = parser.parse(link);
      if (result != null) {
        return result;
      }
    }
    return null;
  }
}

class E621LinkParser extends BranchLinkParser {
  const E621LinkParser();

  @override
  List<LinkParser> get parsers => [
    LeafLinkParser(
      path:
          '/post'
          '$_showEnding'
          r'/:id(\d+)',
      transformer: (args, query) =>
          Link(type: LinkType.post, id: int.parse(args['id']!), query: query),
    ),
    LeafLinkParser(
      path: '/posts',
      transformer: (args, query) => Link(type: LinkType.post, query: query),
    ),
    LeafLinkParser(
      path:
          '/pool'
          '$_showEnding'
          r'/:id(\d+)',
      transformer: (args, query) =>
          Link(type: LinkType.pool, id: int.parse(args['id']!), query: query),
    ),
    LeafLinkParser(
      path: '/pools',
      transformer: (args, query) => Link(type: LinkType.pool, query: query),
    ),
    LeafLinkParser(
      path:
          '/user'
          '$_showEnding'
          '/:name',
      transformer: (args, query) => Link(
        type: LinkType.user,
        id: int.tryParse(args['name']!) ?? args['name']!,
        query: query,
      ),
    ),
    LeafLinkParser(
      path:
          '/wiki_pages'
          '/:name',
      transformer: (args, query) => Link(
        type: LinkType.wiki,
        id: int.tryParse(args['name']!) ?? args['name']!,
      ),
    ),
    LeafLinkParser(
      path: '/wiki_pages',
      transformer: (args, query) => Link(type: LinkType.wiki, query: query),
    ),
    LeafLinkParser(
      path: r'/forum_topics/:id(\d+)',
      transformer: (args, query) =>
          Link(type: LinkType.topic, id: int.parse(args['id']!), query: query),
    ),
    LeafLinkParser(
      path: '/forum_topics',
      transformer: (args, query) => Link(type: LinkType.topic, query: query),
    ),
    LeafLinkParser(
      path: r'/forum_posts/:id(\d+)',
      transformer: (args, query) =>
          Link(type: LinkType.reply, id: int.parse(args['id']!)),
    ),
    LeafLinkParser(
      path: '/forum_posts',
      transformer: (args, query) => Link(type: LinkType.reply, query: query),
    ),
  ];
}

extension LinkOnTapExtension on LinkParser {
  VoidCallback? parseOnTap(BuildContext context, String link) {
    final result = this.parse(link);
    if (result == null) return null;

    VoidCallback navWrapper(WidgetBuilder builder, [bool root = false]) {
      return () {
        if (root) {
          Navigator.of(context).popUntil((route) => false);
        }
        Navigator.of(context).push(MaterialPageRoute(builder: builder));
      };
    }

    switch (result.type) {
      case LinkType.post:
        final id = result.id as int?;
        if (id != null) {
          return navWrapper((context) => PostLoadingPage(id));
        }
        return navWrapper((context) => PostsSearchPage(query: result.query));
      case LinkType.pool:
        final id = result.id as int?;
        if (id != null) {
          return navWrapper((context) => PoolLoadingPage(id));
        }
        return navWrapper((context) => PoolsPage(search: result.query), true);
      case LinkType.user:
        final id = result.id;
        if (id != null) {
          return () {
            final q = id is int
                ? 'userId=${Uri.encodeComponent(id.toString())}'
                : 'username=${Uri.encodeComponent(id.toString())}';
            context.go('${AppRoutes.profile}?$q');
          };
        }
      case LinkType.wiki:
        final id = result.id;
        if (id != null) {
          return navWrapper((context) => WikiLoadingPage(id.toString()));
        }
      case LinkType.topic:
        final id = result.id as int?;
        if (id != null) {
          return navWrapper((context) => TopicLoadingPage(id));
        }
        return navWrapper((context) => TopicsPage(query: result.query), true);
      case LinkType.reply:
        final id = result.id as int?;
        if (id != null) {
          return navWrapper((context) => ReplyLoadingPage(id));
        }
        return navWrapper((context) => TopicsPage(query: result.query), true);
    }
    return null;
  }

  bool open(BuildContext context, String link) {
    final callback = parseOnTap(context, link);
    if (callback != null) {
      callback();
      return true;
    }
    return false;
  }
}
