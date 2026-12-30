// SPDX-License-Identifier: AGPL-3.0

import 'package:drift_flutter/drift_flutter.dart';
import 'package:http_cache_drift_store/http_cache_drift_store.dart';
import 'package:kilt/app/app.dart';
import 'package:kilt/logs/logs.dart';
import 'package:kilt/shared/data/web_proxy.dart';
import 'package:notified_preferences/notified_preferences.dart';

export 'package:kilt/logs/logs.dart' show Logs;
export 'package:kilt/settings/settings.dart' show AppInfo;
export 'initialize_common.dart';

Future<String> getTemporaryAppDirectory() async => 'web';

Future<String> getAppDatabasePath() async => 'app.db';

Future<Logs> initializeLogger({
  String? path,
  String? postfix,
  List<LogPrinter>? printers,
}) async {
  Logger.root.level = Level.ALL;
  final logs = Logs([
    ...?printers,
    ConsoleLogPrinter(),
  ]);

  logs.connect(Logger.root.onRecord);

  registerFlutterErrorHandler(
    (error, trace) => Logger('Flutter').log(Level.SHOUT, error, error, trace),
  );
  return logs;
}

Future<AppStorage> initializeAppStorage({bool cache = true}) async {
  final preferences = await SharedPreferences.getInstance();
  WebProxyConfig.initialize(
    preferences,
    queryParameters: webProxyQueryParameters(Uri.base),
  );
  return AppStorage(
    preferences: preferences,
    temporaryFiles: 'web',
    httpCache: cache ? DriftCacheStore(databasePath: 'web') : null,
    sqlite: AppDatabase(
      driftDatabase(
        name: 'app',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      ),
    ),
  );
}

Future<void> completeDbImport() async {}

Future<void> cleanupImageCache({
  Duration stalePeriod = const Duration(days: 1),
}) async {}

Future<Object?> initializeWindowManager() async => null;
