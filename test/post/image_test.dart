import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/post/post.dart';

import '../helpers/test_posts.dart';

void main() {
  group('postImageUrl', () {
    test('uses the static preview for GIF samples', () {
      final post = makePost(
        ext: 'gif',
        file: 'https://example.com/image.gif',
        sample: 'https://example.com/image.gif',
        preview: 'https://example.com/preview.webp',
      );

      expect(
        postImageUrl(post, PostImageSize.sample),
        'https://example.com/preview.webp',
      );
    });

    test('falls back to the GIF sample when no preview exists', () {
      final post = makePost(
        ext: 'gif',
        sample: 'https://example.com/image.gif',
      );

      expect(
        postImageUrl(post, PostImageSize.sample),
        'https://example.com/image.gif',
      );
    });

    test('uses the static preview for animated WebP samples', () {
      final post = makePost(
        ext: 'webp',
        duration: 1.5,
        file: 'https://example.com/image.webp',
        sample: 'https://example.com/image.webp',
        preview: 'https://example.com/preview.webp',
      );

      expect(
        postImageUrl(post, PostImageSize.sample),
        'https://example.com/preview.webp',
      );
    });

    test('keeps samples for static images', () {
      final post = makePost(
        sample: 'https://example.com/sample.jpg',
        preview: 'https://example.com/preview.webp',
      );

      expect(
        postImageUrl(post, PostImageSize.sample),
        'https://example.com/sample.jpg',
      );
      expect(
        postImageUrl(post, PostImageSize.preview),
        'https://example.com/preview.webp',
      );
    });
  });
}
