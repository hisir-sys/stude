import 'package:flutter/material.dart';

/// Colours taken from the reference screens: warm cream light theme with
/// butter yellow, an orange heat scale, a dark lime "folder" theme and the
/// green/blue course path.
class C {
  // light
  static const bg = Color(0xFFEFEDEA);
  static const card = Color(0xFFF8F7F5);
  static const ink = Color(0xFF1C1B1A);
  static const mute = Color(0xFF8A857C);
  static const yellow = Color(0xFFF5B82E);
  static const yellowSoft = Color(0xFFF8C85A);
  static const cocoa = Color(0xFF6E4038);
  static const olive = Color(0xFF7B9A32);
  static const stone = Color(0xFF7A7568);
  static const sand = Color(0xFFE3DCCB);
  static const pink = Color(0xFFF2C9C4);
  static const pinkText = Color(0xFFD2456B);
  static const lilac = Color(0xFFD9D0F2);
  static const lilacText = Color(0xFF6E58C9);
  static const peach = Color(0xFFFFD9B4);
  static const warmWhite = Color(0xFFFFF6EC);

  /// Activity map levels 0..4 (light to dark orange).
  static const heat = [
    Color(0xFFF6E7DC),
    Color(0xFFFDD9BD),
    Color(0xFFF9B07C),
    Color(0xFFE9772E),
    Color(0xFFBF4214),
  ];

  // dark folder theme
  static const night = Color(0xFF0B0B0B);
  static const night2 = Color(0xFF1C1C1C);
  static const lime = Color(0xFFD9F26B);
  static const mint = Color(0xFF8DF06E);
  static const coral = Color(0xFFFF7F66);
  static const teal = Color(0xFF35CBC0);

  // course path
  static const pathGreen = Color(0xFF3BB58F);
  static const pathBlue = Color(0xFF4C9BE8);
  static const pathPale = Color(0xFFCCE0F5);
}

TextStyle ts(
  double size, {
  FontWeight w = FontWeight.w600,
  Color c = C.ink,
  double? h,
}) =>
    TextStyle(fontSize: size, fontWeight: w, color: c, height: h);

ThemeData studeTheme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: C.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: C.yellow,
        brightness: Brightness.light,
      ).copyWith(surface: C.bg, primary: C.yellow, onPrimary: C.ink),
      textTheme: ThemeData.light()
          .textTheme
          .apply(bodyColor: C.ink, displayColor: C.ink),
      splashFactory: NoSplash.splashFactory,
    );
