part of '../settings.dart';

Future<void> _editWebProxy(BuildContext context, Settings settings) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(
    text: settings.webProxyTemplate.value ?? WebProxyConfig.environmentTemplate,
  );
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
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
            onSubmitted: (value) =>
                Navigator.of(dialogContext).pop(value.trim()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(controller.text.trim()),
          child: Text(l10n.commonSave),
        ),
      ],
    ),
  );
  controller.dispose();
  if (result != null) {
    settings.webProxyTemplate.value = result;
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
                  _editWebProxy(context, settings);
                },
              );
            },
          ),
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
