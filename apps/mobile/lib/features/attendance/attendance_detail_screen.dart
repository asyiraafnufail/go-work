import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/floating_top_bar.dart';
import '../../core/widgets/status_badge.dart';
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
      body: SafeArea(
        child: Column(
          children: [
            const FloatingTopBar(
              title: 'Attendance Detail',
              showBackButton: true,
              showProfileAction: false,
            ),
            Expanded(
              child: detailAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
                data: (detail) => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Session Summary',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                StatusBadge(status: detail.status),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Late: ${detail.lateMinutes}m • Early Leave: ${detail.earlyLeaveMinutes}m • Overtime: ${detail.overtimeMinutes}m',
                              style: const TextStyle(color: Color(0xFF64748B)),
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
                      (ev) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            title: Text(ev.eventType.replaceAll('_', ' ').toUpperCase()),
                            subtitle: Text(
                              '${ev.recordedAt.toLocal()}'
                              '${ev.distanceFromOffice != null ? '\nDistance: ${ev.distanceFromOffice!.round()}m' : ''}'
                              '${ev.notes != null ? '\nNote: ${ev.notes}' : ''}',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
