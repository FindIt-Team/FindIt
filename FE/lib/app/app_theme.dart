import 'package:flutter/material.dart';

/// 색상과 기본 스타일을 한곳에서 관리한다.
class AppTheme {
  AppTheme._();

  static const brandColor = Color(0xFFFFA66B);

  static final light = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: brandColor),
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black87,
      centerTitle: false,
    ),
  );
}
