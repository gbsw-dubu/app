import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_theme.dart';

class AdaptivePage extends StatelessWidget {
  const AdaptivePage({super.key, required this.builder});

  final Widget Function(BuildContext context, PageLayout layout) builder;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.screenBackground,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = PageLayout._(
                constraints.maxWidth,
                constraints.maxHeight,
                insets.top,
              );
              return builder(context, layout);
            },
          ),
        ),
      ),
    );
  }
}

class PageLayout {
  const PageLayout._(this._width, this.height, this._topInset);

  final double _width;
  final double height;
  final double _topInset;

  bool get short => height < 560;

  double get contentWidth =>
      math.min(340, _width - math.min(40, _width * 0.15));

  double get artworkSize =>
      math.min(contentWidth / 340 * 240, math.max(104, height * 0.40));

  double topSpacing(double designOffset) {
    if (short) return 16;
    return ((height + _topInset) * designOffset / 874 - _topInset).clamp(
      16,
      designOffset,
    );
  }

  double verticalSpacing(double designSpacing, {required double minimum}) {
    return (height * designSpacing / 874).clamp(minimum, designSpacing);
  }
}
