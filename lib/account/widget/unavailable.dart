// SPDX-License-Identifier: AGPL-3.0

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kilt/account/account.dart';
import 'package:kilt/app/app.dart';
import 'package:kilt/client/client.dart';
import 'package:kilt/l10n/gen/app_localizations.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';

class HostUnvailablePage extends StatefulWidget {
  const HostUnvailablePage({
    super.key,
    this.offerResolve = false,
    @visibleForTesting this.browserActions,
  });

  final bool offerResolve;
  final bool? browserActions;

  @override
  State<HostUnvailablePage> createState() => _HostUnvailablePageState();
}

class _HostUnvailablePageState extends State<HostUnvailablePage> {
  bool _checking = false;

  bool get _browserActions => widget.browserActions ?? kIsWeb;

  Future<void> _retry() async {
    if (_checking) return;
    setState(() => _checking = true);
    final client = context.read<Client>();
    final available = await validateCall(client.accounts.available);
    if (available && mounted) Navigator.of(context).pop();
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _configureProxy() async {
    final changed = await editWebProxy(context, context.read<Settings>());
    if (changed && mounted) await _retry();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final host = linkToDisplay(context.watch<Client>().host);
    return Scaffold(
      appBar: const TransparentAppBar(
        child: DefaultAppBar(leading: CloseButton()),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 60),
              const SizedBox(height: 8),
              Text(
                _browserActions
                    ? l10n.identityBrowserConnectionBlocked
                    : l10n.identityHostUnavailable,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              Text(
                _browserActions
                    ? l10n.identityBrowserBlockedBody(host)
                    : l10n.identityHostUnavailableBody(host),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (_browserActions) ...[
                Text(
                  l10n.identityWebProxyHelp,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _checking ? null : _configureProxy,
                      child: Text(l10n.identityConfigureWebProxy),
                    ),
                    TextButton(
                      onPressed: _checking ? null : _retry,
                      child: _checking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ] else ...[
                if (widget.offerResolve &&
                    PlatformCapabilities.supportsWebViewLogin) ...[
                  Text(
                    l10n.identityResolveBody,
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (context) => const CookieCapturePage(),
                      ),
                    ),
                    child: Text(l10n.commonResolve),
                  ),
                ] else
                  Dimmed(
                    child: Text(
                      l10n.identityWaitForHost(host),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
