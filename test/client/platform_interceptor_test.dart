// SPDX-License-Identifier: AGPL-3.0

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/client/client.dart';
import 'package:kilt/settings/settings.dart';

void main() {
  setUpAll(() async {
    await AppInfo.initializeMock(
      developer: 'OpenLyst',
      github: null,
      discord: null,
      website: 'gitlab.com/Openlyst/klit',
      kofi: null,
      email: null,
      appName: 'Kilt',
      packageName: 'gitlab.openlyst.kilt',
      version: '13.1.0',
      buildNumber: '1',
    );
  });

  test('adds the client query parameter on web', () {
    final options = RequestOptions(path: '/posts.json');
    ClientPlatformInterceptor(isWeb: true).onRequest(
      options,
      RequestInterceptorHandler(),
    );

    expect(options.queryParameters['_client'], AppInfo.instance.userAgent);
  });

  test('does not add the client query parameter outside web', () {
    final options = RequestOptions(path: '/posts.json');
    ClientPlatformInterceptor(isWeb: false).onRequest(
      options,
      RequestInterceptorHandler(),
    );

    expect(options.queryParameters, isNot(contains('_client')));
  });
  test('rewrites web requests through the configured proxy', () {
    final options = RequestOptions(
      path: '/posts.json',
      baseUrl: 'https://e926.net',
      queryParameters: {'limit': 1},
    );
    ClientPlatformInterceptor(
      isWeb: true,
      proxyTemplate: 'https://proxy.example/?url={url}',
    ).onRequest(options, RequestInterceptorHandler());

    final proxied = Uri.parse(options.path);
    expect(proxied.host, 'proxy.example');
    expect(options.baseUrl, isEmpty);
    expect(options.queryParameters, isEmpty);
    expect(options.extra['webProxyApplied'], isTrue);

    final target = Uri.parse(proxied.queryParameters['url']!);
    expect(target.host, 'e926.net');
    expect(target.path, '/posts.json');
    expect(target.queryParameters['limit'], '1');
    expect(target.queryParameters['_client'], AppInfo.instance.userAgent);
  });

  test('does not rewrite a proxied request twice', () {
    final options = RequestOptions(
      path: '/posts.json',
      baseUrl: 'https://e926.net',
    );
    final interceptor = ClientPlatformInterceptor(
      isWeb: true,
      proxyTemplate: 'https://proxy.example/?url={url}',
    );
    interceptor.onRequest(options, RequestInterceptorHandler());
    final first = options.path;
    interceptor.onRequest(options, RequestInterceptorHandler());

    expect(options.path, first);
    expect(Uri.parse(options.path).host, 'proxy.example');
  });
}
