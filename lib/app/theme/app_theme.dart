import 'package:flutter/material.dart';

abstract final class AppTheme {
  static final light = ThemeData(
    useMaterial3: true,
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(Icons.arrow_back_ios_new),
    ),
  );

  static const screenBackground = Colors.black;
  static const spotifyGreen = Color(0xFF1ED760);
  static const spotifyButtonLabel = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );

  static const playlistConfirmBlue = Color(0xFF2563EB);
  static const playlistProgressTrack = Color(0xFFD9D9D9);
  static const playlistProgressLabel = TextStyle(
    color: Colors.white,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const playlistTitle = TextStyle(
    color: Colors.white,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const playlistArtworkBackground = Color(0xFF282828);
  static const playlistTrackTitle = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w500,
  );
  static const playlistSource = TextStyle(color: Colors.white70, fontSize: 14);
  static const playlistQuestion = TextStyle(
    color: Colors.white,
    fontSize: 18,
    height: 1.2,
  );
}
