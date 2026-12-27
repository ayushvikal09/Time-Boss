/// Plain-Dart mirrors of the local DB rows (jsonb columns decoded),
/// plus Drift-data-class → model converters.
library;

import 'dart:convert';

import 'db/app_db.dart';
import 'db/tables.g.dart';

class TaskModel {
  TaskModel({
    required this.id,
    required this.userId,
    this.listId,
    required this.title,
    this.notes,
    this.due,
    this.start,
    this.priority = 0,
    this.reminders = const [],
    this.subtasks = const [],
    this.tags = const [],
    this.repeatRule,
    this.completed = false,
    this.completedAt,
    this.position = 0,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String? listId;
  final String title;
  final String? notes;
  final DateTime? due;
  final DateTime? start;
  final int priority;
  final List<String> reminders; // ISO datetimes
  final List<Map<String, dynamic>> subtasks; // {id, title, completed}
  final List<String> tags;
  final String? repeatRule;
  final bool completed;
  final DateTime? completedAt;
  final int position;
  final DateTime updatedAt;

  Map<String, dynamic> toSupabaseJson() => {
        'id': id,
        'user_id': userId,
        'list_id': listId,
        'title': title,
        'notes': notes,
        'due': due?.toUtc().toIso8601String(),
        'start': start?.toUtc().toIso8601String(),
        'remind': reminders,
        'priority': priority,
        'subtasks': subtasks,
        'tags': tags,
        'repeat_rule': repeatRule,
        'completed': completed,
        'completed_at': completedAt?.toUtc().toIso8601String(),
        'position': position,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  static TaskModel fromDb(TasksData row) => TaskModel(
        id: row.id,
        userId: row.userId,
        listId: row.listId,
        title: row.title,
        notes: row.notes,
        due: row.due,
        start: row.start,
        priority: row.priority,
        reminders: _jsonStringList(row.remind),
        subtasks: _jsonMapList(row.subtasks),
        tags: _jsonStringList(row.tags),
        repeatRule: row.repeatRule,
        completed: row.completed,
        completedAt: row.completedAt,
        position: row.position,
        updatedAt: row.updatedAt,
      );
}

class ListModel {
  ListModel({
    required this.id,
    required this.userId,
    required this.name,
    this.color = 0,
    this.status = 'todo',
    this.position = 0,
    this.archived = false,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String name;
  final int color;
  final String status;
  final int position;
  final bool archived;
  final DateTime updatedAt;

  Map<String, dynamic> toSupabaseJson() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'color': color,
        'status': status,
        'position': position,
        'is_archived': archived,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  static ListModel fromDb(TaskListsData row) => ListModel(
        id: row.id,
        userId: row.userId,
        name: row.name,
        color: row.color,
        status: row.status,
        position: row.position,
        archived: row.isArchived,
        updatedAt: row.updatedAt,
      );
}

class GoalModel {
  GoalModel({
    required this.id,
    required this.userId,
    required this.title,
    this.type = 'accumulation',
    this.target = 1,
    this.progress = 0,
    this.unit,
    this.due,
    this.milestones = const [],
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String type; // deadline | checkin | accumulation
  final double target;
  final double progress;
  final String? unit;
  final String? due; // yyyy-mm-dd
  final List<Map<String, dynamic>> milestones;
  final DateTime updatedAt;

  Map<String, dynamic> toSupabaseJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'type': type,
        'target': target,
        'progress': progress,
        'unit': unit,
        'due': due,
        'milestones': milestones,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  static GoalModel fromDb(GoalsData row) => GoalModel(
        id: row.id,
        userId: row.userId,
        title: row.title,
        type: row.type,
        target: row.target,
        progress: row.progress,
        unit: row.unit,
        due: row.due,
        milestones: _jsonMapList(row.milestones),
        updatedAt: row.updatedAt,
      );
}

class PomodoroSessionModel {
  PomodoroSessionModel({
    required this.id,
    required this.userId,
    this.taskId,
    required this.startedAt,
    this.duration = 1500,
    this.completed = false,
  });

  final String id;
  final String userId;
  final String? taskId;
  final DateTime startedAt;
  final int duration; // seconds
  final bool completed;

  Map<String, dynamic> toSupabaseJson() => {
        'id': id,
        'user_id': userId,
        'task_id': taskId,
        'started_at': startedAt.toUtc().toIso8601String(),
        'duration': duration,
        'completed': completed,
      };

  static PomodoroSessionModel fromDb(PomodoroSessionsData row) =>
      PomodoroSessionModel(
        id: row.id,
        userId: row.userId,
        taskId: row.taskId,
        startedAt: row.startedAt,
        duration: row.duration,
        completed: row.completed,
      );
}

List<String> _jsonStringList(String raw) {
  final decoded = raw.isEmpty ? [] : jsonDecode(raw);
  if (decoded is! List) return const [];
  return decoded.map((e) => e.toString()).toList();
}

List<Map<String, dynamic>> _jsonMapList(String raw) {
  final decoded = raw.isEmpty ? [] : jsonDecode(raw);
  if (decoded is! List) return const [];
  return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}
