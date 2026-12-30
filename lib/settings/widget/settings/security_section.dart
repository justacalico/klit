part of '../settings.dart';

Future<bool> editWebProxy(BuildContext context, Settings settings) async {
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => _WebProxyDialog(
      initialValue:
          settings.webProxyTemplate.value ?? WebProxyConfig.environmentTemplate,
    ),
  );
  if (result == null) return false;
  settings.webProxyTemplate.value = result;
  return true;
}

class _WebProxyDialog extends StatefulWidget {
  const _WebProxyDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_WebProxyDialog> createState() => _WebProxyDialogState();
}

class _WebProxyDialogState extends State<_WebProxyDialog> {
  late final TextEditingController controller;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settingsWebProxy),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.settingsWebProxyWarning),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: l10n.settingsWebProxyHint,
            ),
            onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

Widget buildSecuritySection(BuildContext context, Settings settings) {
  final l10n = AppLocalizations.of(context);
  return SettingsSection(
    title: l10n.settingsSectionSecurity,
    child: SettingsGroupCard(
      children: [
        if (PlatformCapabilities.hasSecureDisplay)
          ValueListenableBuilder<bool>(
            valueListenable: settings.secureDisplay,
            builder: (context, value, _) => SettingsSwitchTile(
              leading: const SettingsLeadingIcon(
                icon: CupertinoIcons.rectangle_on_rectangle_angled,
                color: Color(0xFFE67E22),
              ),
              title: l10n.settingsSecureDisplay,
              subtitle: value
                  ? l10n.settingsScreenProtected
                  : l10n.settingsScreenVisible,
              value: value,
              onChanged: (v) => settings.secureDisplay.value = v,
            ),
          ),
        if (PlatformCapabilities.isAndroid)
          ValueListenableBuilder<bool>(
            valueListenable: settings.incognitoKeyboard,
            builder: (context, value, _) => SettingsSwitchTile(
              leading: const SettingsLeadingIcon(
                icon: CupertinoIcons.keyboard,
                color: Color(0xFF7F8C8D),
              ),
              title: l10n.settingsIncognitoKeyboard,
              subtitle: value ? l10n.commonEnabled : l10n.commonDisabled,
              value: value,
              onChanged: (v) => settings.incognitoKeyboard.value = v,
            ),
          ),
        ValueListenableBuilder<bool>(
          valueListenable: settings.allowHttpHosts,
          builder: (context, value, _) => SettingsSwitchTile(
            leading: const SettingsLeadingIcon(
              icon: CupertinoIcons.globe,
              color: Color(0xFF95A5A6),
            ),
            title: l10n.settingsAllowHttpHosts,
            subtitle: value
                ? l10n.settingsAllowHttpDesc
                : l10n.settingsHttpsOnly,
            value: value,
            onChanged: (v) => settings.allowHttpHosts.value = v,
          ),
        ),
        if (kIsWeb)
          ValueListenableBuilder<String?>(
            valueListenable: settings.webProxyTemplate,
            builder: (context, value, _) {
              final template = value ?? WebProxyConfig.environmentTemplate;
              return CupertinoListTile(
                leading: const SettingsLeadingIcon(
                  icon: CupertinoIcons.arrow_branch,
                  color: Color(0xFF8E44AD),
                ),
                title: Text(l10n.settingsWebProxy),
                subtitle: Text(
                  template.trim().isEmpty
                      ? l10n.settingsWebProxyDirect
                      : template,
                ),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 18),
                onTap: () {
                  HapticFeedback.selectionClick();
                  editWebProxy(context, settings);
                },
              );
            },
          ),
        if (PlatformCapabilities.supportsPinLock)
          ValueListenableBuilder<String?>(
            valueListenable: settings.appPin,
            builder: (context, value, _) => SettingsSwitchTile(
              leading: const SettingsLeadingIcon(
                icon: CupertinoIcons.lock,
                color: Color(0xFF34495E),
              ),
              title: l10n.settingsPinLock,
              subtitle: value != null
                  ? l10n.settingsPinEnabled
                  : l10n.settingsPinDisabled,
              value: value != null,
              onChanged: (enabled) async {
                if (enabled) {
                  final pin = await registerPin(context);
                  if (pin != null) settings.appPin.value = pin;
                } else {
                  settings.appPin.value = null;
                }
              },
            ),
          ),
        if (PlatformCapabilities.supportsBiometrics)
          SubFuture<bool>(
            create: () => LocalAuthentication().getAvailableBiometrics().then(
              (e) => e.isNotEmpty,
            ),
            builder: (context, snapshot) => ValueListenableBuilder<bool>(
              valueListenable: settings.biometricAuth,
              builder: (context, value, _) => SettingsSwitchTile(
                leading: const SettingsLeadingIcon(
                  icon: CupertinoIcons.hand_raised,
                  color: Color(0xFF16A085),
                ),
                title: l10n.settingsBiometricLock,
                subtitle: value
                    ? l10n.settingsBiometricsEnabled
                    : l10n.settingsBiometricsDisabled,
                value: value,
                onChanged: (snapshot.data ?? false)
                    ? (v) => settings.biometricAuth.value = v
                    : null,
              ),
            ),
          ),
      ],
    ),
  );
}
