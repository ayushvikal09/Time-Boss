import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PomodoroTimer extends ConsumerWidget {
  final VoidCallback? onStop;
  final bool autoBlockMode;

  const PomodoroTimer({
    super.key,
    this.onStop,
    required this.autoBlockMode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Center(
      child: Text('Pomodoro Timer Placeholder'),
    );
  }
}
