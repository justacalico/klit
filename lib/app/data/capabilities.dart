// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:flutter/foundation.dart';

/// Provides information about what features are available on this Platform.
abstract final class PlatformCapabilities {
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static bool get isIOS => !kIsWeb && Platform.isIOS;

  static bool get isMacOS => !kIsWeb && Platform.isMacOS;

  static bool get hasFileSystem => !kIsWeb;

  static bool get supportsFileDownloads => true;

  static bool get supportsManualUpdates => !kIsWeb;

  static bool get supportsDownloadDirectories => hasFileSystem && !isIOS;
  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Whether this platform supports background workers.
  /// False on desktop; on iOS requires 13+.
  static bool get hasBackgroundWorker {
    if (kIsWeb || isDesktop) return false;
    if (Platform.isIOS) {
      final version = Platform.operatingSystemVersion.split(' ')[1];
      final majorVersion = int.parse(version.split('.')[0]);
      return majorVersion >= 13;
    }
    return Platform.isAndroid;
  }

  /// Whether this platform supports sending notifications.
  /// False on desktop.
  static bool get hasNotifications =>
      !kIsWeb && hasBackgroundWorker && [isAndroid, isIOS].any((e) => e);

  /// Whether this platform supports biometric / device lock.
  /// False on desktop.
  static bool get supportsBiometrics =>
      !kIsWeb && !isDesktop && [isAndroid, isIOS].any((e) => e);

  /// Whether this platform supports playing videos.
  static bool get hasVideos => true;

  /// Whether this platform supports secure display.
  /// This means that the platform supports hiding the app from the app switcher.
  static bool get hasSecureDisplay =>
      !kIsWeb && [isAndroid, isIOS].any((e) => e);

  /// Whether this platform supports deep links.
  static bool get hasDeepLinks => !kIsWeb && [isAndroid, isIOS].any((e) => e);

  /// Whether in-app WebView login (cookie capture) is supported.
  /// Desktop uses external browser flow instead.
  static bool get supportsWebViewLogin =>
      !kIsWeb && [isAndroid, isIOS].any((e) => e);
}
