import 'dart:async';

import 'package:flutter/material.dart';

class InlineNoticeController extends ValueNotifier<String?> {
  InlineNoticeController() : super(null);

  Timer? _timer;

  void show(String message) {
    _timer?.cancel();
    value = message;
    _timer = Timer(const Duration(seconds: 3), clear);
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    value = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class InlineNotice extends StatelessWidget {
  const InlineNotice({
    super.key,
    required this.controller,
    required this.messages,
    required this.style,
  });

  final InlineNoticeController controller;
  final List<String> messages;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: controller,
      builder: (context, message, _) => Semantics(
        liveRegion: true,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final candidate in messages)
              Visibility(
                visible: candidate == message,
                maintainSize: true,
                maintainState: true,
                maintainAnimation: true,
                child: Text(
                  candidate,
                  style: style,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
