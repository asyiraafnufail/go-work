import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../dashboard/dashboard_screen.dart';

class AttendanceHistoryScreen extends ConsumerWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(attendanceHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance History')),
      body: historyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (records) {
          if (records.isEmpty) {
            return const Center(child: Text('No attendance records yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final r = records[i];
              return Card(
                child: ListTile(
                  title: Text('${r.workDate} • ${r.shiftName}'),
                  subtitle: Text(
                    'Status: ${r.status} • Late: ${r.lateMinutes}m • Early: ${r.earlyLeaveMinutes}m',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/attendance/${r.id}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
