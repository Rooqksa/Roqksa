// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class MicSpeakingWave extends StatelessWidget {
  const MicSpeakingWave({
    super.key,
    required this.speaking,
    required this.child,
  });

  final bool speaking;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return speaking ? child : const SizedBox.shrink();
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: speaking ? 1 : 0),
      duration: const Duration(milliseconds: 250),
      child: child,
      builder: (context, opacity, child) => opacity == 0
          ? const SizedBox.shrink()
          : Opacity(opacity: opacity, child: child),
    );
  }
}
