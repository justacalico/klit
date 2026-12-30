// SPDX-License-Identifier: AGPL-3.0

import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/shared/shared.dart';

void main() {
  group('rewriteWebProxyUrl', () {
    test('inserts the encoded URL into the template', () {
      final rewritten = rewriteWebProxyUrl(
        'https://e926.net/posts.json?tags=fox&limit=1',
        'https://proxy.example/?url={url}',
      );

      final uri = Uri.parse(rewritten);
      expect(uri.host, 'proxy.example');
      expect(
        uri.queryParameters['url'],
        'https://e926.net/posts.json?tags=fox&limit=1',
      );
    });

    test('supports raw URL placeholders', () {
      final rewritten = rewriteWebProxyUrl(
        'https://e926.net/posts.json?tags=fox',
        'https://proxy.example/{rawUrl}',
      );

      expect(
        rewritten,
        'https://proxy.example/https://e926.net/posts.json?tags=fox',
      );
    });

    test('appends the encoded URL without a placeholder', () {
      final rewritten = rewriteWebProxyUrl(
        'https://static1.e926.net/data/image.jpg',
        'https://proxy.example/?url=',
      );

      expect(
        rewritten,
        'https://proxy.example/?url=https%3A%2F%2Fstatic1.e926.net%2Fdata%2Fimage.jpg',
      );
    });

    test('leaves non-http URLs unchanged', () {
      const url = 'blob:https://kilt.example/image';
      expect(
        rewriteWebProxyUrl(url, 'https://proxy.example/?url={url}'),
        url,
      );
    });

    test('leaves URLs unchanged for invalid proxy templates', () {
      const url = 'https://e926.net/posts.json';
      expect(rewriteWebProxyUrl(url, 'not a url'), url);
      expect(rewriteWebProxyUrl(url, ''), url);
    });
  });

  test('reads proxy parameters before and inside the hash route', () {
    final direct = Uri.parse(
      'https://klit.example/app/?proxy=https%3A%2F%2Fdirect.example%2F#/',
    );
    expect(webProxyQueryParameters(direct)['proxy'], 'https://direct.example/');

    final nested = Uri.parse(
      'https://klit.example/app/#/settings?proxy=https%3A%2F%2Fnested.example%2F',
    );
    expect(webProxyQueryParameters(nested)['proxy'], 'https://nested.example/');
  });
}
