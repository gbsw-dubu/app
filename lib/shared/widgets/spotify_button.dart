import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

class SpotifyButton extends StatelessWidget {
  const SpotifyButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 55),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        backgroundColor: AppTheme.spotifyGreen,
        foregroundColor: Colors.black,
        textStyle: AppTheme.spotifyButtonLabel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/home/spotify_mark.png',
              width: 25,
              height: 25,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}
