import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'tables.dart';

part 'app_db.g.dart';

@DriftDatabase(
  tables: [
    Profiles,
    Lists,
    Tasks,
    Goals,
    PomodoroSessions,
    Outbox,
    SyncWatermarks,
  ],
)
class AppDb extends _$AppDb {
  AppDb(super.executor);

  @override
  int get schemaVersion => 1;
}

/// Opens the on-device database: sqflite on Android, sqflite_common_ffi
/// (bundled native sqlite3) on Windows.
Future<AppDb> openAppDb() async {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    final dir = await getApplicationDocumentsDirectory();
    return AppDb(NativeDatabase(file: File(p.join(dir.path, 'ticktick.db'))));
  }
  return AppDb(NativeDatabase(location: 'ticktick.db'));
}

/// In-memory database for tests.
AppDb openInMemoryDb() => AppDb(NativeDatabase.memory());
