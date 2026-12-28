// SPDX-License-Identifier: AGPL-3.0

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Future<Directory> _createIpa() async {
  final temp = Directory.systemTemp.createTempSync('kilt-altstore-test-');
  final ipa = '${temp.path}/kilt.ipa';
  final result = await Process.run('python3', [
    '-c',
    '''
import plistlib
import sys
import zipfile
info = {
    'CFBundleIdentifier': 'gitlab.openlyst.kilt',
    'CFBundleShortVersionString': '13.0.1',
    'CFBundleVersion': '200',
    'MinimumOSVersion': '15.0',
    'NSFaceIDUsageDescription': 'App can be locked with local authentication',
    'NSPhotoLibraryAddUsageDescription': 'Downloaded images will be saved in the gallery',
}
with zipfile.ZipFile(sys.argv[1], 'w') as archive:
    archive.writestr('Payload/Kilt.app/Info.plist', plistlib.dumps(info))
''',
    ipa,
  ]);
  expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  return temp;
}

Future<ProcessResult> _buildSource(
  Directory temp, {
  String version = '13.0.1',
  String bundleId = 'gitlab.openlyst.kilt',
}) {
  final ipa = '${temp.path}/kilt.ipa';
  return Process.run('python3', [
    'scripts/build-altstore-source.py',
    '--ipa',
    ipa,
    '--download-url',
    'https://gitlab.com/Openlyst/klit/-/releases/v13.0.1/downloads/kilt.ipa',
    '--version',
    version,
    '--bundle-id',
    bundleId,
    '--date',
    '2026-12-28',
    '--output',
    '${temp.path}/altstore.json',
  ]);
}

void main() {
  test('generates an AltStore source from the IPA metadata', () async {
    final temp = await _createIpa();
    try {
      final result = await _buildSource(temp);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');

      final source =
          json.decode(
                File('${temp.path}/altstore.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(source['name'], 'Kilt');
      expect(source['identifier'], 'com.gitlab.openlyst.kilt.source');
      expect(source['website'], 'https://gitlab.com/Openlyst/klit');
      expect(source['nsfw'], isFalse);

      final app = (source['apps'] as List).single as Map<String, dynamic>;
      expect(app['bundleIdentifier'], 'gitlab.openlyst.kilt');
      expect(app['developerName'], 'Openlyst');
      final permissions = app['appPermissions'] as Map<String, dynamic>;
      expect(permissions['entitlements'], isEmpty);
      expect(
        permissions['privacy'],
        containsPair(
          'NSFaceIDUsageDescription',
          'App can be locked with local authentication',
        ),
      );

      final version = (app['versions'] as List).single as Map<String, dynamic>;
      final ipaSize = File('${temp.path}/kilt.ipa').lengthSync();
      expect(version['version'], '13.0.1');
      expect(version['buildVersion'], '200');
      expect(version['marketingVersion'], '13.0.1 (200)');
      expect(version['size'], ipaSize);
      expect(version['sha256'], matches(r'^[0-9a-f]{64}$'));
      expect(version['minOSVersion'], '15.0');
      expect(
        version['downloadURL'],
        'https://gitlab.com/Openlyst/klit/-/releases/v13.0.1/downloads/kilt.ipa',
      );
    } finally {
      temp.deleteSync(recursive: true);
    }
  });

  test('rejects an IPA version that does not match the release', () async {
    final temp = await _createIpa();
    try {
      final result = await _buildSource(temp, version: '13.0.2');

      expect(result.exitCode, isNot(0));
      expect(result.stderr, contains('does not match release version'));
    } finally {
      temp.deleteSync(recursive: true);
    }
  });

  test(
    'rejects an IPA bundle identifier that does not match the source',
    () async {
      final temp = await _createIpa();
      try {
        final result = await _buildSource(temp, bundleId: 'com.example.wrong');

        expect(result.exitCode, isNot(0));
        expect(result.stderr, contains('bundle identifier'));
      } finally {
        temp.deleteSync(recursive: true);
      }
    },
  );
}
