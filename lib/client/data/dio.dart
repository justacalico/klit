// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:kilt/client/client.dart';
import 'package:kilt/identity/identity.dart';
import 'package:kilt/logs/logs.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';

class ClientPlatformInterceptor extends Interceptor {
  ClientPlatformInterceptor({bool? isWeb, String? proxyTemplate})
    : isWeb = isWeb ?? kIsWeb,
      _proxyTemplate = proxyTemplate;

  final bool isWeb;
  final String? _proxyTemplate;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (isWeb) {
      options.queryParameters['_client'] = AppInfo.instance.userAgent;
      final template = _proxyTemplate ?? WebProxyConfig.template;
      if (template != null && options.extra['webProxyApplied'] != true) {
        final target = options.uri.toString();
        final rewritten = rewriteWebProxyUrl(target, template);
        if (rewritten != target) {
          options.extra['webProxyApplied'] = true;
          options.baseUrl = '';
          options.path = rewritten;
          options.queryParameters = {};
        }
      }
    }
    handler.next(options);
  }
}

/// Create a default [Dio] instance for the given [Identity].
/// Includes client identification, logging and caching.
Dio createDefaultDio(Identity identity, {CacheStore? cache}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: normalizeHostUrl(identity.host),
      headers: {
        if (!kIsWeb) HttpHeaders.userAgentHeader: AppInfo.instance.userAgent,
        ...?identity.headers,
      },
      sendTimeout: const Duration(seconds: 30),
      connectTimeout: const Duration(seconds: 30),
      validateStatus: (status) => status != null && status < 400,
    ),
  );
  dio.interceptors.add(ClientPlatformInterceptor());
  dio.interceptors.add(NewlineReplaceInterceptor());
  dio.interceptors.add(LoggingDioInterceptor());
  dio.interceptors.add(
    InterceptorsWrapper(
      onError: (err, handler) {
        if (err is ClientException) {
          handler.reject(err);
        } else {
          handler.reject(ClientException.fromDio(err));
        }
      },
    ),
  );
  if (cache != null) {
    dio.interceptors.add(
      ClientCacheInterceptor(
        options: ClientCacheConfig(
          store: cache,
          maxAge: const Duration(minutes: 5),
          pageParam: 'page',
        ),
      ),
    );
  }
  return dio;
}
