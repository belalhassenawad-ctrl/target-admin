import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

// ألوان الموقع بالظبط (لوحة التحكم: سايد بار عنابي غامق + أحمر Target)
const Color kRed = Color(0xFFC8102E);
const Color kRedDark = Color(0xFF8E0B20);
const Color kSide = Color(0xFF1F0A0E);
const Color kSide2 = Color(0xFF2B1015);
const Color kBg = Color(0xFFEFEDEA);
const Color kCard = Color(0xFFFFFFFF);
const Color kInk = Color(0xFF1B1416);
const Color kMute = Color(0xFF7A6F72);
const Color kLine = Color(0xFFE9E1DD);
const Color kOk = Color(0xFF1A7F3C);
const Color kOkBg = Color(0xFFE3F4E8);
const Color kWarn = Color(0xFFB26A00);
const Color kWarnBg = Color(0xFFFFEBDD);
const Color kBad = Color(0xFFB3261E);
const Color kBadBg = Color(0xFFFDECEA);

const LinearGradient kRedGrad = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: [Color(0xFFD2132F), Color(0xFF8E0B20)],
);

/// نص بخط Cairo (بيتحمّل من Google Fonts أول مرة وبيتخزّن).
TextStyle T(double size,
        {FontWeight w = FontWeight.w600, Color c = kInk, double? h}) =>
    GoogleFonts.cairo(fontSize: size, fontWeight: w, color: c, height: h);

List<BoxShadow> softShadow([double o = .06]) => [
      BoxShadow(
          color: Color.fromRGBO(60, 10, 20, o),
          blurRadius: 18,
          offset: const Offset(0, 6)),
    ];

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(seedColor: kRed, primary: kRed);
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: kBg,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF3EFEC),
      labelStyle: T(13.5, c: kMute),
      hintStyle: T(14, c: kMute, w: FontWeight.w500),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kLine)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kLine)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kRed, width: 1.6)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kSide,
      contentTextStyle: T(14, c: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
    }),
  );
}
