import 'package:flutter/material.dart';

abstract final class AppTheme {
  static final light = ThemeData(useMaterial3: true);

  static const homeBackground = Colors.black;
  static const spotifyGreen = Color(0xFF1ED760);
  static const spotifyButtonLabel = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
}
