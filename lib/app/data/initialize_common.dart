// SPDX-License-Identifier: AGPL-3.0

import 'package:flutter/widgets.dart';
import 'package:kilt/app/app.dart';

Future<void> initializeAppInfo() => AppInfo.initializePlatform(
  developer: 'OpenLyst',
  github: null,
  discord: null,
  website: 'gitlab.com/Openlyst/klit',
  kofi: null,
  email: null,
);

void registerFlutterErrorHandler(
  void Function(Object error, StackTrace? trace) handler,
) {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    handler(error, stack);
    return false;
  };
  FlutterError.onError = (details) => handler(details.exception, details.stack);
}
