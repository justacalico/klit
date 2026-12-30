// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:flutter/foundation.dart';

/// Provides information about what features are available on this Platform.
abstract final class PlatformCapabilities {
  @visibleForTesting
  static bool? debugIsWeb;

  static bool get _isWeb => debugIsWeb ?? kIsWeb;

  static bool get isAndroid => !_isWeb && Platform.isAndroid;

  static bool get isIOS => !_isWeb && Platform.isIOS;

  static bool get isMacOS => !_isWeb && Platform.isMacOS;

  static bool get hasFileSystem => !_isWeb;

  static bool get supportsFileDownloads => true;

  static bool get supportsManualUpdates => !_isWeb;

  static bool get supportsDownloadDirectories => hasFileSystem && !isIOS;

  static bool get supportsIFinished => !_isWeb;

  static bool get supportsPinLock => !_isWeb;
  static bool get isDesktop =>
      !_isWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Whether this platform supports background workers.
  /// False on desktop; on iOS requires 13+.
  static bool get hasBackgroundWorker {
    if (_isWeb || isDesktop) return false;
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
      !_isWeb && hasBackgroundWorker && [isAndroid, isIOS].any((e) => e);

  /// Whether this platform supports biometric / device lock.
  /// False on desktop.
  static bool get supportsBiometrics =>
      !_isWeb && !isDesktop && [isAndroid, isIOS].any((e) => e);

  /// Whether this platform supports playing videos.
  static bool get hasVideos => true;

  /// Whether this platform supports secure display.
  /// This means that the platform supports hiding the app from the app switcher.
  static bool get hasSecureDisplay =>
      !_isWeb && [isAndroid, isIOS].any((e) => e);

  /// Whether this platform supports deep links.
  static bool get hasDeepLinks => !_isWeb && [isAndroid, isIOS].any((e) => e);

  /// Whether in-app WebView login (cookie capture) is supported.
  /// Desktop uses external browser flow instead.
  static bool get supportsWebViewLogin =>
      !_isWeb && [isAndroid, isIOS].any((e) => e);
}
