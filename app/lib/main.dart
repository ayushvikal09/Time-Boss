import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/merge.dart';
import 'core/repeat_engine.dart';
import 'data/db/app_db.dart';
import 'data/models.dart';
import 'data/repo/pomodoro_repo.dart';
import 'data/repo/goal_repo.dart';
import 'data/repo/task_repo.dart';
import 'data/sync/outbox.dart';
import 'ui/focus/pomodoro_timer.dart';
import 'ui/focus/block_mode.dart';
import 'ui/stats/stats_dashboard.dart';

void main() {
  // Initialize window manager for Windows block mode support
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TickTickApp());
}

class TickTickApp extends ConsumerWidget {
  const TickTickApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProviderScope(
      child: MaterialApp(
        title: 'TickTick',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B9DF9)),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF5B9DF9),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        themeMode: ThemeMode.system,
        initialRoute: '/',
        routes: {
          '/': (context) => HomeScreen(),
          '/pomodoro': (context) => PomodoroTimerScreen(),
          '/stats': (context) => StatsDashboardScreen(),
        },
      ),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('TickTick')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Pomodoro + Stats Feature',
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 24),
            Text(
              'Focus timer and productivity analytics are now available.',
              style: TextStyle(fontSize: 16, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, '/pomodoro');
              },
              icon: const Icon(Icons.timer),
              label: const Text('Start Pomodoro Timer'),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, '/stats');
              },
              icon: const Icon(Icons.bar_chart),
              label: const Text('View Stats Dashboard'),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.pushNamed(context, '/pomodoro');
        },
        child: const Icon(Icons.timer),
      ),
    );
  }
}

class PomodoroTimerScreen extends ConsumerWidget {
  const PomodoroTimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Initialize block mode when screen opens (Android/Windows)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BlockModeManager.enableBlockMode();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pomodoro Timer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.block),
            tooltip: 'Toggle Block Mode',
            onPressed: () {
              // Toggle block mode - would integrate with settings
            },
          ),
        ],
      ),
      body: PomodoroTimer(
        onStop: () {
          // Stop the timer - would be handled by the widget
        },
        autoBlockMode: true,
      ),
    );
  }
}

class StatsDashboardScreen extends ConsumerWidget {
  const StatsDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Initialize block mode when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BlockModeManager.enableBlockMode();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Productivity Stats'),
        actions: [
          IconButton(
            icon: const Icon(Icons.block),
            tooltip: 'Toggle Block Mode',
            onPressed: () {
              // Toggle block mode
            },
          ),
        ],
      ),
      body: const StatsDashboard(),
    );
  }
}
