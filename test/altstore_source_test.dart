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
import struct
import sys
import zipfile

def signed_macho(entitlements):
    payload = plistlib.dumps(entitlements)
    blob = struct.pack('>II', 0xFADE7171, 8 + len(payload)) + payload
    index = struct.pack('>II', 5, 20)
    signature = struct.pack('>III', 0xFADE0CC0, 20 + len(blob), 1) + index + blob
    header = struct.pack('<IIIIIIII', 0xFEEDFACF, 0x0100000C, 0, 2, 1, 16, 0, 0)
    command = struct.pack('<IIII', 0x1D, 16, 48, len(signature))
    return header + command + signature

info = {
    'CFBundleIdentifier': 'gitlab.openlyst.kilt',
    'CFBundleShortVersionString': '13.0.1',
    'CFBundleVersion': '200',
    'CFBundleExecutable': 'Kilt',
    'MinimumOSVersion': '15.0',
    'NSFaceIDUsageDescription': 'App can be locked with local authentication',
    'NSPhotoLibraryAddUsageDescription': 'Downloaded images will be saved in the gallery',
}
extension_info = {
    'CFBundleIdentifier': 'gitlab.openlyst.kilt.Share',
    'CFBundleName': 'ShareExtension',
    'CFBundleExecutable': 'ShareExtension',
    'NSCameraUsageDescription': 'Images can be scanned',
}
app_entitlements = {
    'application-identifier': 'TEAM.gitlab.openlyst.kilt',
    'com.apple.developer.team-identifier': 'TEAM',
    'com.apple.developer.siri': True,
    'get-task-allow': False,
}
with zipfile.ZipFile(sys.argv[1], 'w') as archive:
    archive.writestr('Payload/Kilt.app/Info.plist', plistlib.dumps(info))
    archive.writestr('Payload/Kilt.app/Kilt', signed_macho(app_entitlements))
    archive.writestr(
        'Payload/Kilt.app/PlugIns/Share.appex/Info.plist',
        plistlib.dumps(extension_info),
    )
    archive.writestr(
        'Payload/Kilt.app/PlugIns/Share.appex/ShareExtension',
        signed_macho({'com.apple.developer.networking.multicast': True}),
    )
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
      expect(permissions['entitlements'], [
        'com.apple.developer.networking.multicast',
        'com.apple.developer.siri',
      ]);
      expect(
        permissions['privacy'],
        allOf(
          containsPair(
            'NSFaceIDUsageDescription',
            'App can be locked with local authentication',
          ),
          containsPair('NSCameraUsageDescription', 'Images can be scanned'),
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
