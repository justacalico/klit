// SPDX-License-Identifier: AGPL-3.0

import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screen_lock/flutter_screen_lock.dart';
import 'package:flutter_sub/flutter_sub.dart';
import 'package:kilt/app/data/capabilities.dart';
import 'package:kilt/l10n/gen/app_localizations.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:local_auth/local_auth.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.child});

  final Widget child;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool get biometrics =>
      PlatformCapabilities.supportsBiometrics &&
      context.read<Settings>().biometricAuth.value;
  String? get pin => PlatformCapabilities.supportsPinLock
      ? context.read<Settings>().appPin.value
      : null;
  bool get enabled => pin != null || biometrics;
  late bool locked = enabled;

  void lock() => setState(() => locked = true);
  void unlock() => setState(() => locked = false);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget? lock;

    if (pin != null) {
      lock = ScreenLock(
        title: Text(l10n.appEnterPin),
        correctString: pin!,
        customizedButtonChild: biometrics
            ? const Icon(Icons.fingerprint)
            : null,
        customizedButtonTap: biometrics
            ? () => tryLocalAuth(context: context, onSuccess: unlock)
            : null,
        onOpened: biometrics
            ? () => tryLocalAuth(context: context, onSuccess: unlock)
            : null,
        onUnlocked: unlock,
        config: ScreenLockConfig(themeData: Theme.of(context)),
      );
    } else if (biometrics) {
      lock = BiometricsLockScreen(onSuccess: unlock);
    }

    final showLock = lock != null && enabled && locked;

    return SubListener(
      listener: this.lock,
      listenable: Listenable.merge([
        context.read<Settings>().appPin,
        context.read<Settings>().biometricAuth,
      ]),
      builder: (context) => Stack(
        fit: StackFit.passthrough,
        children: [
          Visibility(
            visible: !showLock,
            maintainState: true,
            child: widget.child,
          ),
          PageTransitionSwitcher(
            transitionBuilder: (child, primaryAnimation, secondaryAnimation) =>
                FadeThroughTransition(
                  animation: primaryAnimation,
                  secondaryAnimation: secondaryAnimation,
                  child: child,
                ),
            child: showLock ? lock! : null,
          ),
        ],
      ),
    );
  }
}

class BiometricsLockScreen extends StatefulWidget {
  const BiometricsLockScreen({super.key, required this.onSuccess});

  final VoidCallback onSuccess;

  @override
  State<BiometricsLockScreen> createState() => _BiometricsLockScreenState();
}

class _BiometricsLockScreenState extends State<BiometricsLockScreen> {
  bool failed = false;

  Future<void> tryAuth() async {
    setState(() => failed = false);
    await tryLocalAuth(
      context: context,
      onSuccess: widget.onSuccess,
      onFailure: () => setState(() => failed = true),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => tryAuth());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fingerprint, size: 60),
            const SizedBox(height: 20),
            Text(
              failed ? l10n.appFailedAuthenticate : l10n.appPleaseAuthenticate,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (failed)
              TextButton(onPressed: tryAuth, child: Text(l10n.commonRetry)),
          ],
        ),
      ),
    );
  }
}

Future<void> tryLocalAuth({
  required BuildContext context,
  VoidCallback? onSuccess,
  VoidCallback? onFailure,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final localAuth = LocalAuthentication();
  await localAuth.stopAuthentication();
  try {
    final success = await localAuth.authenticate(
      localizedReason: l10n.appAuthenticateToUnlock,
      persistAcrossBackgrounding: true,
    );
    if (success) {
      onSuccess?.call();
    } else {
      onFailure?.call();
    }
  } on PlatformException {
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.appBiometricFailure),
        duration: const Duration(milliseconds: 300),
      ),
    );
    onFailure?.call();
  }
}

Future<String?> registerPin(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final completer = Completer<String?>();
  await screenLockCreate(
    title: Text(l10n.appEnterNewPin),
    confirmTitle: Text(l10n.appConfirmNewPin),
    context: context,
    onConfirmed: (result) {
      completer.complete(result);
      Navigator.of(context).pop();
    },
    onCancelled: () {
      completer.complete(null);
      Navigator.of(context).pop();
    },
    config: ScreenLockConfig(themeData: Theme.of(context)),
  );

  return completer.future;
}
