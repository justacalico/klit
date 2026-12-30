// SPDX-License-Identifier: AGPL-3.0

import 'package:flutter/material.dart';
import 'package:flutter_sub_provider/developer.dart';

class WindowFrame extends StatelessWidget {
  const WindowFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class TitleBarButton extends StatelessWidget {
  const TitleBarButton({
    super.key,
    required this.icon,
    this.color,
    this.onPressed,
  });

  final Widget icon;
  final Color? color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    constraints: const BoxConstraints(),
    hoverColor: color?.withAlpha(180),
    highlightColor: color,
    icon: icon,
    onPressed: onPressed,
    splashRadius: 24,
  );
}

class WindowShortcuts extends StatelessWidget {
  const WindowShortcuts({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) => child;
}

class WindowProvider extends SingleChildStatefulWidget {
  const WindowProvider({super.key});

  @override
  State<WindowProvider> createState() => _WindowProviderState();
}

class _WindowProviderState extends SingleChildState<WindowProvider> {
  @override
  Widget buildWithChild(BuildContext context, Widget? child) =>
      child ?? const SizedBox.shrink();
}
