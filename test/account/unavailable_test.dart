// SPDX-License-Identifier: AGPL-3.0

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kilt/account/account.dart';
import 'package:kilt/client/client.dart';
import 'package:kilt/identity/identity.dart';
import 'package:kilt/l10n/gen/app_localizations.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockClient extends Mock implements Client {}

class MockAccountClient extends Mock implements AccountClient {}

void main() {
  late MockClient client;
  late MockAccountClient accounts;
  late Settings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = Settings(await SharedPreferences.getInstance());
    accounts = MockAccountClient();
    client = MockClient();
    when(() => client.identity).thenReturn(
      const Identity(
        id: 1,
        host: 'https://e926.net',
        username: null,
        headers: null,
      ),
    );
    when(() => client.accounts).thenReturn(accounts);
    when(() => accounts.available()).thenAnswer((_) async {});
  });

  Widget buildApp() {
    return MultiProvider(
      providers: [
        Provider<Settings>.value(value: settings),
        Provider<Client>.value(value: client),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) =>
                      const HostUnvailablePage(browserActions: true),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> openPage(WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows browser connection actions', (tester) async {
    await openPage(tester);

    expect(find.text('Connection blocked'), findsOneWidget);
    expect(
      find.text(
        'Your browser blocked the connection to e926.net, or e926.net is unavailable.',
      ),
      findsOneWidget,
    );
    expect(find.text('Configure CORS proxy'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Host unavailable'), findsNothing);
  });

  testWidgets('saves the proxy and retries the connection', (tester) async {
    await openPage(tester);

    await tester.tap(find.text('Configure CORS proxy'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'https://proxy.example/?url={url}',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      settings.webProxyTemplate.value,
      'https://proxy.example/?url={url}',
    );
    verify(() => accounts.available()).called(1);
    expect(find.text('Connection blocked'), findsNothing);
  });

  testWidgets('keeps the page open when retrying fails', (tester) async {
    when(() => accounts.available()).thenThrow(
      ClientException(requestOptions: RequestOptions()),
    );
    await openPage(tester);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(() => accounts.available()).called(1);
    expect(find.text('Connection blocked'), findsOneWidget);
  });
}
