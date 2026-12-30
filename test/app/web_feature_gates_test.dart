// SPDX-License-Identifier: AGPL-3.0

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screen_lock/flutter_screen_lock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/app/app.dart';
import 'package:kilt/l10n/gen/app_localizations.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Settings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'appPin': '1234'});
    settings = Settings(await SharedPreferences.getInstance());
  });

  tearDown(() => PlatformCapabilities.debugIsWeb = null);

  test('web builds drop iFinished and the PIN lock', () {
    PlatformCapabilities.debugIsWeb = true;

    expect(PlatformCapabilities.supportsIFinished, isFalse);
    expect(PlatformCapabilities.supportsPinLock, isFalse);
  });

  test('native builds keep iFinished and the PIN lock', () {
    PlatformCapabilities.debugIsWeb = false;

    expect(PlatformCapabilities.supportsIFinished, isTrue);
    expect(PlatformCapabilities.supportsPinLock, isTrue);
  });

  for (final isWeb in [true, false]) {
    testWidgets('settings tiles follow the platform (web: $isWeb)', (
      tester,
    ) async {
      PlatformCapabilities.debugIsWeb = isWeb;

      await tester.pumpWidget(
        Provider<Settings>.value(
          value: settings,
          child: _App(
            scroll: true,
            Builder(
              builder: (context) => Column(
                children: [
                  buildSecuritySection(context, settings),
                  buildInteractionsSection(context, settings),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PIN lock'), isWeb ? findsNothing : findsOneWidget);
      expect(find.text('I Finished'), isWeb ? findsNothing : findsOneWidget);
    });

    testWidgets('a stored PIN only locks native builds (web: $isWeb)', (
      tester,
    ) async {
      PlatformCapabilities.debugIsWeb = isWeb;

      await tester.pumpWidget(
        Provider<Settings>.value(
          value: settings,
          child: const _App(LockScreen(child: Text('unlocked content'))),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ScreenLock), isWeb ? findsNothing : findsOneWidget);
    });
  }
}

class _App extends StatelessWidget {
  const _App(this.child, {this.scroll = false});

  final Widget child;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: scroll ? SingleChildScrollView(child: child) : child,
      ),
    );
  }
}
