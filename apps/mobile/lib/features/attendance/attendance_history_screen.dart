import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/status_badge.dart';
import '../dashboard/dashboard_screen.dart';

class AttendanceHistoryScreen extends ConsumerWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(attendanceHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance History'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              onPressed: () => context.push('/profile'),
              icon: const CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFFEEF2FF),
                child: Icon(Icons.person_rounded,
                    size: 18, color: Color(0xFF4F46E5)),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(attendanceHistoryProvider),
        child: historyAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Error: $err')),
          data: (records) {
            if (records.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(Icons.history_toggle_off,
                      size: 48, color: Color(0xFF94A3B8)),
                  SizedBox(height: 12),
                  Center(child: Text('No attendance records yet.')),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: records.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final r = records[i];
                final inTime = r.checkInAt != null
                    ? DateFormat('HH:mm').format(r.checkInAt!.toLocal())
                    : '--:--';
                final outTime = r.checkOutAt != null
                    ? DateFormat('HH:mm').format(r.checkOutAt!.toLocal())
                    : '--:--';

                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => context.push('/attendance/${r.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.workDate} • ${r.shiftName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'In: $inTime  •  Out: $outTime  •  Late: ${r.lateMinutes}m',
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(status: r.status),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right,
                              color: Color(0xFF94A3B8)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
