// SPDX-License-Identifier: AGPL-3.0

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/follow/follow.dart';
import 'package:kilt/settings/settings.dart';
import 'package:pub_semver/pub_semver.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.body, {this.statusCode = 200, this.requests});

  final Object body;
  final int statusCode;
  final List<String>? requests;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests?.add(options.uri.toString());
    return ResponseBody.fromString(
      body is String ? body as String : json.encode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _asset(String name, String version) => {
  'name': name,
  'url':
      'https://gitlab.com/api/v4/projects/Openlyst%2Fklit/packages/generic/release-assets/v$version/$name',
  'direct_asset_url':
      'https://gitlab.com/Openlyst/klit/-/releases/v$version/downloads/$name',
};

List<Map<String, Object?>> _gitlabReleases({
  String version = '11.0.0',
  String? date = '2026-08-27T00:00:00Z',
  String description = '',
  bool includeAssets = true,
}) => [
  {
    'tag_name': 'v$version',
    'name': 'Kilt v$version',
    'description': description,
    'released_at': date,
    'assets': {
      'links': [
        if (includeAssets) ...[
          _asset('kilt-ios-$version-2026-08-27.ipa', version),
          _asset('kilt-$version-2026-08-27.apk', version),
          _asset('kilt-macos-$version-2026-08-27.zip', version),
          _asset('kilt-windows-x64-$version-2026-08-27-setup.exe', version),
          _asset('kilt-windows-x64-$version-2026-08-27.zip', version),
          _asset('kilt-linux-x86_64-$version-2026-08-27.AppImage', version),
          _asset('kilt-linux-amd64-$version-2026-08-27.deb', version),
          _asset('kilt-linux-amd64-$version-2026-08-27.rpm', version),
          _asset('kilt-linux-x64-$version-2026-08-27.zip', version),
        ],
      ],
    },
  },
];

Future<AppInfoClient> _client({
  Object? body,
  int statusCode = 200,
  String version = '10.0.0',
  String buildNumber = '1',
  Source source = Source.UNKNOWN,
  List<String>? requests,
}) async {
  await AppInfo.initializeMock(
    developer: 'OpenLyst',
    github: null,
    discord: null,
    website: 'gitlab.com/Openlyst/klit',
    kofi: null,
    email: null,
    appName: 'Kilt',
    packageName: 'gitlab.openlyst.kilt',
    version: version,
    buildNumber: buildNumber,
    source: source,
  );
  final dio = Dio()
    ..httpClientAdapter = _StubAdapter(
      body ?? _gitlabReleases(),
      statusCode: statusCode,
      requests: requests,
    );
  return AppInfoClient(dio: dio);
}

void main() {
  group('AppInfoClient.getVersions', () {
    test('parses versioned GitLab releases', () async {
      final client = await _client();
      final versions = await client.getVersions(force: true);

      expect(versions, hasLength(1));
      final release = versions.single;
      expect(release.version, Version.parse('11.0.0'));
      expect(release.name, '11.0.0');
      expect(release.date, DateTime.parse('2026-08-27T00:00:00Z'));
      expect(release.binaries, containsAll(['apk', 'ipa']));
    });

    test('uses the GitLab releases endpoint', () async {
      final requests = <String>[];
      final client = await _client(requests: requests);
      await client.getVersions(force: true);

      expect(
        requests.single,
        'https://gitlab.com/api/v4/projects/Openlyst%2Fklit/releases',
      );
    });

    test('sorts versioned releases newest first', () async {
      final body = [
        ..._gitlabReleases(),
        ..._gitlabReleases(version: '12.0.0'),
      ];
      final client = await _client(body: body);
      final versions = await client.getVersions(force: true);

      expect(
        versions.map((release) => release.version),
        [Version.parse('12.0.0'), Version.parse('11.0.0')],
      );
    });

    test('uses the release description for the version description', () async {
      final client = await _client(
        body: _gitlabReleases(description: 'changelog text'),
      );
      final versions = await client.getVersions(force: true);

      expect(versions.single.description, 'changelog text');
    });

    test('ignores non-version releases', () async {
      final body = [
        {
          'tag_name': 'nightly',
          'name': 'Nightly',
          'description': '',
          'released_at': '2026-09-01T00:00:00Z',
          'assets': {'links': []},
        },
        ..._gitlabReleases(),
      ];
      final client = await _client(body: body);
      final versions = await client.getVersions(force: true);

      expect(versions, hasLength(1));
      expect(versions.single.version, Version.parse('11.0.0'));
    });

    test('ignores prerelease tags', () async {
      final body = [
        {
          'tag_name': 'v12.0.0-beta.1',
          'name': 'Beta',
          'description': '',
          'released_at': '2026-09-01T00:00:00Z',
          'assets': {'links': []},
        },
        ..._gitlabReleases(),
      ];
      final client = await _client(body: body);
      final versions = await client.getVersions(force: true);

      expect(versions, hasLength(1));
      expect(versions.single.version, Version.parse('11.0.0'));
    });

    test('throws when no versioned release exists', () async {
      final client = await _client(
        body: [
          {
            'tag_name': 'nightly',
            'assets': {'links': []},
          },
        ],
      );

      expect(
        () => client.getVersions(force: true),
        throwsA(isA<AppUpdaterException>()),
      );
    });

    test('throws when the API response is not a release list', () async {
      final client = await _client(body: {'message': 'not found'});

      expect(
        () => client.getVersions(force: true),
        throwsA(isA<AppUpdaterException>()),
      );
    });
  });

  group('AppInfoClient.getNewVersions', () {
    test('returns versions newer than the installed one', () async {
      final client = await _client();
      final versions = await client.getNewVersions(force: true);

      expect(versions, hasLength(1));
      expect(versions.single.version, Version.parse('11.0.0'));
    });

    test('returns empty when installed version matches', () async {
      final client = await _client(version: '11.0.0');
      final versions = await client.getNewVersions(force: true);

      expect(versions, isEmpty);
    });

    test('returns empty when installed version is newer', () async {
      final client = await _client(version: '12.0.0');
      final versions = await client.getNewVersions(force: true);

      expect(versions, isEmpty);
    });

    test('does not throw when the build number is empty', () async {
      final client = await _client(buildNumber: '');
      final versions = await client.getNewVersions(force: true);

      expect(versions, hasLength(1));
    });

    test(
      'does not throw when version already contains build metadata',
      () async {
        final client = await _client(version: '10.0.0+5');
        final versions = await client.getNewVersions(force: true);

        expect(versions, hasLength(1));
      },
    );

    test('hides releases newer than 7 days for store installs', () async {
      final recent = DateTime.now().subtract(const Duration(days: 1));
      final client = await _client(
        source: Source.IS_INSTALLED_FROM_PLAY_STORE,
        body: _gitlabReleases(date: recent.toIso8601String()),
      );
      final versions = await client.getNewVersions(force: true);

      expect(versions, isEmpty);
    });

    test('shows releases older than 7 days for store installs', () async {
      final old = DateTime.now().subtract(const Duration(days: 30));
      final client = await _client(
        source: Source.IS_INSTALLED_FROM_PLAY_STORE,
        body: _gitlabReleases(date: old.toIso8601String()),
      );
      final versions = await client.getNewVersions(force: true);

      expect(versions, hasLength(1));
    });
  });

  group('AppInfoClient.getDownloadUrl', () {
    test('returns a desktop download URL on Linux', () async {
      if (!Platform.isLinux) return;
      final client = await _client();
      final url = await client.getDownloadUrl();

      expect(
        url,
        'https://gitlab.com/Openlyst/klit/-/releases/v11.0.0/downloads/kilt-linux-x86_64-11.0.0-2026-08-27.AppImage',
      );
    });

    test('returns null when the platform has no matching asset', () async {
      final client = await _client(body: _gitlabReleases(includeAssets: false));
      final url = await client.getDownloadUrl();

      expect(url, isNull);
    });
  });

  group('followsBackgroundTaskKey', () {
    test('matches an iOS BGTaskSchedulerPermittedIdentifiers entry', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('<string>$followsBackgroundTaskKey</string>'));
    });
  });
}
