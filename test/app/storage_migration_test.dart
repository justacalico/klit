// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/app/data/storage.dart';
import 'package:kilt/identity/identity.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('recovers existing schema objects when the version is zero', () async {
    final directory = Directory.systemTemp.createTempSync('kilt_migration');
    final file = File('${directory.path}/app.db');

    try {
      var database = AppDatabase(NativeDatabase(file));
      final identities = IdentityRepository(database);
      await identities.add(
        const IdentityRequest(host: 'e926.net', username: 'testuser'),
      );
      await database.close();

      final raw = sqlite3.open(file.path);
      raw.execute('PRAGMA user_version = 0');
      raw.close();

      database = AppDatabase(NativeDatabase(file));
      await database.customSelect('SELECT 1').get();
      final restored = await IdentityRepository(database).all();
      await database.close();

      expect(restored.single.host, 'https://e926.net');
      expect(restored.single.username, 'testuser');

      final migrated = sqlite3.open(file.path);
      final version = migrated
          .select('PRAGMA user_version')
          .single
          .values
          .single;
      migrated.close();
      expect(version, database.schemaVersion);
    } finally {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    }
  });
}
