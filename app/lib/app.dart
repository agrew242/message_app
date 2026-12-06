// The app shell: state, theme, and which screen to show.

import 'dart:async';

import 'package:flutter/material.dart';

import 'backend.dart';
import 'palette.dart';
import 'screens/chats.dart';
import 'screens/setup.dart';
import 'screens/unlock.dart';
import 'state.dart';

class MessengerApp extends StatefulWidget {
  const MessengerApp({super.key, required this.backend});

  final Backend backend;

  @override
  State<MessengerApp> createState() => _MessengerAppState();
}

class _MessengerAppState extends State<MessengerApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final AppState _state;
  StreamSubscription<String>? _alerts;

  @override
  void initState() {
    super.initState();
    _state = AppState(widget.backend);
    _alerts = _state.alerts.listen((text) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 8), showCloseIcon: true),
      );
    });
    _state.start();
  }

  @override
  void dispose() {
    _alerts?.cancel();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'Messenger',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messengerKey,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const Root(),
      ),
    );
  }
}

/// Gives every screen the app state.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  /// The state, rebuilding the caller when it changes.
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// The state, without rebuilding (for callbacks).
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: coral, brightness: brightness).copyWith(
    primary: dark ? coralLight : coral,
    onPrimary: dark ? const Color(0xFF3A1206) : Colors.white,
    surface: dark ? night : cream,
    onSurface: dark ? const Color(0xFFF5EDE8) : ink,
    onSurfaceVariant: dark ? const Color(0xFFCDBFB6) : inkSoft,
    surfaceContainerHighest: dark ? const Color(0xFF3A302B) : peach,
    secondaryContainer: dark ? const Color(0xFF4A3A10) : const Color(0xFFFFF0C2),
    onSecondaryContainer: dark ? const Color(0xFFFFE08A) : const Color(0xFF5C3D00),
  );
  const font = 'Nunito';
  const buttonText = TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700);
  final field = OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: font,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0.5,
      titleTextStyle: TextStyle(fontFamily: font, fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(64, 48),
        side: BorderSide(color: scheme.primary, width: 1.5),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: buttonText.copyWith(fontSize: 15)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(borderSide: BorderSide(color: scheme.primary, width: 2)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? nightRaised : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    popupMenuTheme: PopupMenuThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    badgeTheme: BadgeThemeData(backgroundColor: scheme.primary, textColor: scheme.onPrimary),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 20)),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.6), indent: 20, endIndent: 20),
  );
}

/// Shows sign-up, the PIN prompt, or the chats, depending on where we are.
class Root extends StatelessWidget {
  const Root({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    switch (state.phase) {
      case Phase.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case Phase.setup:
        return const SetupScreen();
      case Phase.locked:
        return const UnlockScreen();
      case Phase.ready:
        return const ChatListScreen();
      case Phase.busy:
        return const _Message(
          icon: Icons.tab,
          title: 'Open in another tab',
          body: 'Messenger is already open in another tab or window. Use that one, or close it and reload this page.',
        );
      case Phase.unsupported:
        return const _Message(
          icon: Icons.browser_not_supported,
          title: "This browser can't run Messenger",
          body: 'Try a recent version of Safari, Chrome, Firefox or Edge.',
        );
      case Phase.failed:
        return _Message(
          icon: Icons.error_outline,
          title: "Messenger couldn't start",
          body: '${state.startupError ?? 'Unknown error'}\n\nTry reloading the page.',
        );
    }
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(body, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
