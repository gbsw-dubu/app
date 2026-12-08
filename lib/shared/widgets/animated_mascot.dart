import 'package:flutter/material.dart';

class AnimatedMascot extends StatelessWidget {
  const AnimatedMascot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      // Flutter pauses animated images when disableAnimations is enabled.
      data: MediaQuery.of(context).copyWith(disableAnimations: false),
      child: RepaintBoundary(child: child),
    );
  }
}
