import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dashboard/dashboard_screen.dart';

class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheduleAsync = ref.watch(scheduleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Work Schedule')),
      body: scheduleAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (shifts) {
          if (shifts.isEmpty) {
            return const Center(child: Text('No upcoming shifts scheduled.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: shifts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final s = shifts[i];
              return Card(
                child: ListTile(
                  title: Text('${s.workDate} • ${s.shiftName}'),
                  subtitle: Text(
                    '${s.startTime.substring(0, 5)} – ${s.endTime.substring(0, 5)}${s.isOvernight ? ' (+1 day)' : ''}',
                  ),
                  trailing: Text(s.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
