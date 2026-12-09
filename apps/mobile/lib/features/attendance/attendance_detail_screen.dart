import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/attendance_models.dart';
import '../../repositories/attendance_repository.dart';

final attendanceDetailProvider =
    FutureProvider.family<AttendanceDetailData, String>((ref, id) async {
  return AttendanceRepository().getAttendanceDetail(id);
});

class AttendanceDetailScreen extends ConsumerWidget {
  const AttendanceDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(attendanceDetailProvider(sessionId));

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance Detail')),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (detail) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Status: ${detail.status}',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Late: ${detail.lateMinutes}m • Early Leave: ${detail.earlyLeaveMinutes}m • Overtime: ${detail.overtimeMinutes}m',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Event Timeline',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...detail.events.map(
              (ev) => Card(
                child: ListTile(
                  title: Text(ev.eventType),
                  subtitle: Text(
                    '${ev.recordedAt.toLocal()}'
                    '${ev.distanceFromOffice != null ? '\nDistance: ${ev.distanceFromOffice!.round()}m' : ''}'
                    '${ev.notes != null ? '\nNote: ${ev.notes}' : ''}',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
