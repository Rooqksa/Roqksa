// ignore_for_file: deprecated_member_use
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'screens/auth_screen.dart';
import 'services/page_colors_service.dart';
import 'widgets/page_colors.dart';
import 'widgets/account_ban_gate.dart';
import 'widgets/roqksa_palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    // Firebase web app configuration from the Roqksa Firebase project.
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyCC_8sBR-sG0Bw3kACknLgyQY3gL-OY7mM',
        authDomain: 'roqksa.firebaseapp.com',
        projectId: 'roqksa',
        storageBucket: 'roqksa.firebasestorage.app',
        messagingSenderId: '826610594194',
        appId: '1:826610594194:web:0f244dabe64493efe0514b',
        measurementId: 'G-70KQKQXV4N',
      ),
    );
  } else if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    // Android and iOS load their native Firebase configuration files.
    await Firebase.initializeApp();
  }

  runApp(const RoqksaApp());
}

class RoqksaApp extends StatefulWidget {
  const RoqksaApp({super.key});

  @override
  State<RoqksaApp> createState() => _RoqksaAppState();
}

class _RoqksaAppState extends State<RoqksaApp> {
  late final _colors = Firebase.apps.isEmpty ? null : PageColors.watch();
  late final _owner = Firebase.apps.isEmpty
      ? null
      : FirebaseAuth.instance.idTokenChanges().asyncMap((user) async {
          if (user == null) return null;
          try {
            final token = await user.getIdTokenResult();
            return token.claims?['roqksaOwner'] == true ? user.uid : null;
          } catch (_) {
            return null;
          }
        });

  @override
  Widget build(BuildContext context) => StreamBuilder<PageColors>(
        stream: _colors,
        builder: (context, snapshot) {
          final settings = snapshot.data ?? const PageColors();
          final palette = settings.palette();
          return StreamBuilder<String?>(
            stream: _owner,
            builder: (context, owner) => PageColorsScope(
              settings: settings,
              ownerUid: owner.data,
              child: RoqksaPaletteScope(
                palette: palette,
                child: AccountBanGate(child: _buildApp(palette)),
              ),
            ),
          );
        },
      );

  Widget _buildApp(RoqksaPalette palette) {
    final aqua = palette.accent;
    final background = palette.background;
    final panel = palette.panel;
    final scheme = ColorScheme.fromSeed(
      seedColor: aqua,
      brightness: Brightness.dark,
      surface: panel,
      primary: aqua,
      onSurface: palette.ink,
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'همس الخليج',
      theme: ThemeData(
        fontFamily: 'Tajawal',
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: scheme,
        useMaterial3: true,
        appBarTheme: AppBarTheme(
          backgroundColor: palette.chrome,
          foregroundColor: palette.ink,
          elevation: 0,
          centerTitle: false,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: palette.chrome,
          indicatorColor: aqua.withValues(alpha: .22),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w500,
              color:
                  states.contains(WidgetState.selected) ? aqua : Colors.white60,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color:
                  states.contains(WidgetState.selected) ? aqua : Colors.white60,
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: panel,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: aqua, width: 1.5),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: aqua,
            foregroundColor: background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      home: const PageColorsFrame(page: 'SignIn', child: AuthScreen()),
    );
  }
}
