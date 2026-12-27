import 'package:drift/drift.dart';

/// Drift tables mirror supabase/schema.sql 1:1 (row-level LWW sync needs
/// the same fields; see .claude/FINAL_BLUEPRINT.md §3).
/// jsonb columns are stored as TEXT (JSON-encoded) locally.

class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get themeMode => text().withDefault(const Constant('auto'))();
  TextColumn get deviceId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class TaskLists extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  IntColumn get color => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('todo'))();
  IntColumn get position => integer().withDefault(const Constant(0))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get listId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get due => dateTime().nullable()();
  DateTimeColumn get start => dateTime().nullable()();
  TextColumn get remind => text().withDefault(const Constant('[]'))();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  TextColumn get subtasks => text().withDefault(const Constant('[]'))();
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  TextColumn get repeatRule => text().nullable()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get position => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Goals extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get title => text()();
  TextColumn get type =>
      text().withDefault(const Constant('accumulation'))();
  RealColumn get target => real().withDefault(const Constant(1))();
  RealColumn get progress => real().withDefault(const Constant(0))();
  TextColumn get unit => text().nullable()();
  TextColumn get due => text().nullable()();
  TextColumn get milestones => text().withDefault(const Constant('[]'))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class PomodoroSessions extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get taskId => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get duration => integer().withDefault(const Constant(1500))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Outbox extends Table {
  IntColumn get rowId => integer().autoIncrement()();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
}

class SyncWatermarks extends Table {
  TextColumn get userId => text()();
  TextColumn get tableRef => text()();
  DateTimeColumn get lastSeen => dateTime()();

  @override
  Set<Column> get primaryKey => {userId, tableRef};
}