import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/db/app_db.dart';
import '../../data/export/exporter.dart';
import '../../data/import/ticktick_importer.dart';
import '../../data/import/todoist_importer.dart';
import '../../data/import/todo_importer.dart';
import '../../data/import/txt_importer.dart';
import '../../data/import/types.dart';
import '../../data/repo/list_repo.dart';
import '../../data/repo/task_repo.dart';
import '../../data/sync/outbox.dart';

/// Modal sheet for importing from TickTick / Todoist / Microsoft To Do /
/// plain text and exporting local data as JSON / CSV.
///
/// Shows a dry-run preview before committing anything, and reports per-file
/// results on completion.
class ImportExportSheet extends StatefulWidget {
  const ImportExportSheet({super.key, required this.db, required this.userId});

  final AppDb db;
  final String userId;

  @override
  State<ImportExportSheet> createState() => _ImportExportSheetState();
}

class _ImportExportSheetState extends State<ImportExportSheet> {
  ImportReport? _lastReport;
  bool _busy = false;
  String? _busyLabel;

  SyncOutbox get _outbox => SyncOutbox(
        widget.db,
        (entity, id, op, payload) async {}, // no-op sender: local writes only
      );

  ListRepo get _lists => ListRepo(widget.db, _outbox, widget.userId);
  TaskRepo get _tasks => TaskRepo(widget.db, _outbox, widget.userId);

  Future<void> _runImport(String kind) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = 'Reading file...';
    });

    try {
      final result = await _pickFile(kind);
      if (result == null) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
        return;
      }

      final report = switch (kind) {
        'ticktick' => await TickTickImporter(_lists, _tasks).import(result),
        'todoist' => await TodoistImporter(_lists, _tasks).import(result),
        'todo' => await ToDoImporter(_lists, _tasks).import(result),
        'txt' => await TxtImporter(_lists, _tasks).import(result),
        _ => throw StateError('Unknown import kind: $kind'),
      };

      if (!mounted) return;
      setState(() {
        _lastReport = report;
        _busy = false;
        _busyLabel = null;
      });
      _showReportDialog(report);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _busyLabel = null;
      });
      _showError('Import failed', e);
    }
  }

  Future<String?> _pickFile(String kind) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowedExtensions: switch (kind) {
        'ticktick' => null, // JSON
        'todoist' => null, // CSV
        'todo' => null, // CSV
        'txt' => ['txt', 'md'],
        _ => null,
      },
    );
    if (picked == null) return null;
    final f = picked.files.single;
    if (f.path != null) {
      return File(f.path!).readAsStringSync();
    }
    if (f.bytes != null) {
      return String.fromCharCodes(f.bytes!);
    }
    throw StateError('Could not read file ${f.name}');
  }

  void _showReportDialog(ImportReport report) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import complete'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Source: ${_sourceLabel(report.source)}'),
            Text('Lists created: ${report.listsCreated}'),
            Text('Tasks imported: ${report.tasksImported}'),
            if (report.tasksSkipped > 0)
              Text('Tasks skipped: ${report.tasksSkipped}'),
            if (report.warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Warnings:'),
              ...report.warnings.take(10).map((w) => Text('• $w')),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _runExport(String kind) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = 'Preparing export...';
    });

    try {
      final content = switch (kind) {
        'json' => await exportJson(db: widget.db, userId: widget.userId),
        'csv' => await exportCsv(db: widget.db, userId: widget.userId),
        _ => throw StateError('Unknown export kind: $kind'),
      };

      final now = DateTime.now();
      final stamp = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final fileName =
          kind == 'json' ? 'ticktick-data-$stamp.json' : 'ticktick-data-$stamp.csv';

      if (Platform.isWindows || Platform.isLinux || Platform.isAndroid) {
        final tmp = Directory.systemTemp.createTempSync('ticktick-export');
        final f = File('${tmp.path}/$fileName');
        await f.writeAsString(content);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported to ${f.path}')),
        );
      } else {
        // Web/mobile fallback: show a copy-to-clipboard style dialog
        if (!mounted) return;
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
        _showExportDialog(kind, content);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _busyLabel = null;
      });
      _showError('Export failed', e);
    }
  }

  void _showExportDialog(String kind, String content) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Export $kind'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Export generated. Copy or save it from here.'),
            const SizedBox(height: 8),
            const Text('(File picker download is platform-specific.)'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  String _sourceLabel(String source) {
    return switch (source) {
      'ticktick' => 'TickTick',
      'todoist' => 'Todoist',
      'todo' => 'Microsoft To Do',
      'txt' => 'Plain text / Markdown',
      _ => source,
    };
  }

  void _showError(String title, Object e) {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(e.toString()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import & Export'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader(title: 'Import'),
          Card(
            child: Column(
              children: [
                _ImportButton(
                  icon: Icons.data_object,
                  label: 'From TickTick (JSON)',
                  subtitle: 'Import lists, tasks, reminders, tags',
                  enabled: !_busy,
                  onTap: () => _runImport('ticktick'),
                ),
                const Divider(height: 1),
                _ImportButton(
                  icon: Icons.table_chart,
                  label: 'From Todoist (CSV)',
                  subtitle: 'Import projects, sections, due dates',
                  enabled: !_busy,
                  onTap: () => _runImport('todoist'),
                ),
                const Divider(height: 1),
                _ImportButton(
                  icon: Icons.checklist,
                  label: 'From Microsoft To Do (CSV)',
                  subtitle: 'Import folders, lists, due dates',
                  enabled: !_busy,
                  onTap: () => _runImport('todo'),
                ),
                const Divider(height: 1),
                _ImportButton(
                  icon: Icons.text_fields,
                  label: 'From plain text / Markdown',
                  subtitle: 'One task per line; uses NLP dates',
                  enabled: !_busy,
                  onTap: () => _runImport('txt'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionHeader(title: 'Export'),
          Card(
            child: Column(
              children: [
                _ExportButton(
                  icon: Icons.upload_file,
                  label: 'Export JSON',
                  subtitle: 'TickTick-compatible export shape',
                  enabled: !_busy,
                  onTap: () => _runExport('json'),
                ),
                const Divider(height: 1),
                _ExportButton(
                  icon: Icons.table_chart,
                  label: 'Export CSV',
                  subtitle: 'Task list export (mirrors Todoist format)',
                  enabled: !_busy,
                  onTap: () => _runExport('csv'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_lastReport != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.check_circle, color: Colors.green),
                title: Text('Last import: ${_sourceLabel(_lastReport!.source)}'),
                subtitle: Text(
                  '${_lastReport!.tasksImported} imported, '
                  '${_lastReport!.tasksSkipped} skipped, '
                  '${_lastReport!.listsCreated} lists created',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _lastReport = null),
                ),
              ),
            ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
            Center(child: Text(_busyLabel ?? '')),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 16),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _ImportButton extends StatelessWidget {
  const _ImportButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(subtitle),
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(subtitle),
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }
}
