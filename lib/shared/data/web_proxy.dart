// SPDX-License-Identifier: AGPL-3.0

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:notified_preferences/notified_preferences.dart';

String rewriteWebProxyUrl(String url, String template) {
  final source = Uri.tryParse(url);
  if (source == null || !{'http', 'https'}.contains(source.scheme)) {
    return url;
  }

  template = template.trim();
  if (template.isEmpty) return url;

  final encoded = Uri.encodeComponent(url);
  var rewritten = template
      .replaceAll('{url}', encoded)
      .replaceAll('{rawUrl}', url);
  if (!template.contains('{url}') && !template.contains('{rawUrl}')) {
    rewritten = '$template$encoded';
  }

  final target = Uri.tryParse(rewritten);
  if (target == null || !{'http', 'https'}.contains(target.scheme)) {
    return url;
  }
  return rewritten;
}

Map<String, String> webProxyQueryParameters(Uri uri) {
  final fragment = Uri.tryParse(uri.fragment);
  return {
    ...?fragment?.queryParameters,
    ...uri.queryParameters,
  };
}

abstract final class WebProxyConfig {
  static const String preferenceKey = 'webProxyTemplate';
  static const String environmentTemplate = String.fromEnvironment(
    'KILT_WEB_PROXY',
  );

  static SharedPreferences? _preferences;
  static String? _queryTemplate;

  static void initialize(
    SharedPreferences preferences, {
    Map<String, String> queryParameters = const {},
  }) {
    if (!kIsWeb) return;
    _preferences = preferences;
    final query = queryParameters['proxy']?.trim();
    if (query != null && query.isNotEmpty) {
      _queryTemplate = query;
      unawaited(preferences.setString(preferenceKey, query));
    }
  }

  static String? get template {
    if (!kIsWeb) return null;

    String? value;
    if (_queryTemplate != null) {
      value = _queryTemplate;
    } else if (_preferences?.containsKey(preferenceKey) ?? false) {
      value = _preferences!.getString(preferenceKey);
    } else {
      value = environmentTemplate;
    }

    value = value?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static String rewrite(String url) {
    final template = WebProxyConfig.template;
    if (!kIsWeb || template == null) return url;
    return rewriteWebProxyUrl(url, template);
  }
}
