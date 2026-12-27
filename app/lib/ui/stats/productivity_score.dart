import 'package:flutter/material.dart';

import '../../data/models.dart';

class ProductivityScore {
  final int planned;
  final int completed;
  final double completionRate;
  final int focusSeconds;
  final double averageDuration;
  final double checkInRate;
  final double overallScore;

  ProductivityScore({
    required this.planned,
    required this.completed,
    required this.completionRate,
    required this.focusSeconds,
    required this.averageDuration,
    required this.checkInRate,
    required this.overallScore,
  });

  static ProductivityScore empty() => ProductivityScore(
        planned: 0,
        completed: 0,
        completionRate: 0,
        focusSeconds: 0,
        averageDuration: 1500,
        checkInRate: 0,
        overallScore: 0,
      );
}

class ProductivityScoreDashboard extends StatelessWidget {
  const ProductivityScoreDashboard({
    super.key,
    required this.sessions,
    required this.goals,
    required this.periodDays,
  });

  final List<PomodoroSessionModel> sessions;
  final List<GoalModel> goals;
  final int periodDays;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Productivity Score',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            _buildScoreCard(context),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              'This Week',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '0.0',
                  style: Theme.of(context).textTheme.displayMedium,
                ),
                const Text('/100'),
              ],
            ),
            const SizedBox(height: 8),
            const LinearProgressIndicator(
              value: 0,
              minHeight: 8,
            ),
            Text(
              'Progress: 0.0%',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}