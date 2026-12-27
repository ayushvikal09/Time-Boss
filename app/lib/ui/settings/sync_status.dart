import 'dart:async';

import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Displays the current sync connectivity and last successful sync time.
///
/// Replaces the older banner in settings. Pulls connectivity from
/// [connectivity_plus] and accepts a callback timestamp from [SyncService].
class SyncStatus extends StatefulWidget {
  const SyncStatus({
    super.key,
    required this.lastSyncAt,
    required this.onSyncNow,
    this.online = true,
    this.pendingChanges = 0,
  });

  final DateTime? lastSyncAt;
  final VoidCallback onSyncNow;
  final bool online;
  final int pendingChanges;

  @override
  State<SyncStatus> createState() => _SyncStatusState();
}

class _SyncStatusState extends State<SyncStatus> {
  late final StreamSubscription<List<ConnectivityResult>> _sub;
  late List<ConnectivityResult> _results = const [];

  @override
  void initState() {
    super.initState();
    _sub = Connectivity()
        .onConnectivityChanged
        .listen((results) {
          if (!mounted) return;
          setState(() => _results = results);
        });
  }

  bool get _connected => _results.isEmpty ||
      _results.any((r) => r == ConnectivityResult.wifi ||
          r == ConnectivityResult.mobile ||
          r == ConnectivityResult.ethernet);

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  String _formatTime(DateTime? t) {
    if (t == null) return 'Never';
    final now = DateTime.now();
    final diff = now.difference(t);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final connected = _connected;
    final online = widget.online && connected;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  online ? Icons.cloud_done : Icons.cloud_off,
                  color: online ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Text(
                  online ? 'Synced' : 'Offline',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                if (widget.pendingChanges > 0)
                  Chip(
                    label: Text('${widget.pendingChanges} queued'),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.amber.shade100,
                  ),
                TextButton.icon(
                  onPressed: online ? widget.onSyncNow : null,
                  icon: const Icon(Icons.sync),
                  label: const Text('Sync now'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Last sync: ${_formatTime(widget.lastSyncAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (!online)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Offline — changes will sync when you reconnect.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Colors.orange.shade800),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
