import 'package:flutter/material.dart';
import '../../data/models.dart';
import '../../data/repo/goal_repo.dart';
import 'milestone_tile.dart';

class GoalCard extends StatelessWidget {
  final GoalModel goal;
  final GoalRepo goalRepo;
  final VoidCallback onUpdated;

  const GoalCard({
    super.key,
    required this.goal,
    required this.goalRepo,
    required this.onUpdated,
  });

  Future<void> _incrementProgress(double delta) async {
    final newProgress = (goal.progress + delta).clamp(0.0, goal.target);
    await goalRepo.setProgress(goal.id, newProgress);
    onUpdated();
  }

  Future<void> _toggleMilestone(int index, bool completed) async {
    final milestones = List<Map<String, dynamic>>.from(goal.milestones);
    if (index >= 0 && index < milestones.length) {
      milestones[index] = {...milestones[index], 'completed': completed};
      // Recalculate progress if deadline type
      double progress = goal.progress;
      if (goal.type == 'deadline') {
        final completedCount = milestones.where((m) => m['completed'] == true).length;
        progress = completedCount.toDouble();
      }
      await goalRepo.setProgress(goal.id, progress, milestones: milestones);
      onUpdated();
    }
  }

  Future<void> _delete() async {
    await goalRepo.delete(goal.id);
    onUpdated();
  }

  @override
  Widget build(BuildContext context) {
    final progressFraction = goal.target > 0 ? (goal.progress / goal.target).clamp(0.0, 1.0) : 0.0;
    final isCompleted = goal.progress >= goal.target;

    IconData typeIcon;
    Color typeColor;
    switch (goal.type) {
      case 'deadline':
        typeIcon = Icons.flag;
        typeColor = Colors.orange;
        break;
      case 'checkin':
        typeIcon = Icons.repeat;
        typeColor = Colors.teal;
        break;
      case 'accumulation':
      default:
        typeIcon = Icons.trending_up;
        typeColor = Colors.blue;
        break;
    }

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(typeIcon, color: typeColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    goal.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      decoration: isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (isCompleted)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Completed 🎉',
                      style: TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'delete') _delete();
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'delete', child: Text('Delete Goal')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (goal.due != null)
              Text(
                'Due: ${goal.due}',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
              ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progressFraction,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              color: isCompleted ? Colors.green : typeColor,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${goal.progress.toStringAsFixed(goal.progress == goal.progress.roundToDouble() ? 0 : 1)} / ${goal.target.toStringAsFixed(goal.target == goal.target.roundToDouble() ? 0 : 1)} ${goal.unit ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (goal.type == 'accumulation')
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => _incrementProgress(1),
                        child: const Text('+1'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _incrementProgress(5),
                        child: const Text('+5'),
                      ),
                    ],
                  ),
                if (goal.type == 'checkin')
                  OutlinedButton.icon(
                    onPressed: () => _incrementProgress(1),
                    icon: const Icon(Icons.check),
                    label: const Text('Check in'),
                  ),
              ],
            ),
            if (goal.milestones.isNotEmpty) ...[
              const Divider(height: 24),
              const Text('Milestones', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 4),
              ...goal.milestones.asMap().entries.map((entry) {
                final idx = entry.key;
                final m = entry.value;
                return MilestoneTile(
                  milestone: m,
                  onChanged: (val) => _toggleMilestone(idx, val ?? false),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
