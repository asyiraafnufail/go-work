import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/floating_top_bar.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/attendance_models.dart';
import '../../repositories/attendance_repository.dart';
import '../auth/auth_provider.dart';

final attendanceDetailProvider =
    FutureProvider.family<AttendanceDetailData, String>((ref, id) async {
  ref.watch(authStateProvider);
  return AttendanceRepository().getAttendanceDetail(id);
});

class AttendanceDetailScreen extends ConsumerWidget {
  const AttendanceDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(attendanceDetailProvider(sessionId));
    final topOffset = MediaQuery.of(context).padding.top + 82;

    return Scaffold(
      body: Stack(
        children: [
          detailAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (detail) => ListView(
              padding: EdgeInsets.fromLTRB(16, topOffset, 16, 28),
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
                            const Text(
                              'Session Summary',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.slateDark,
                              ),
                            ),
                            StatusBadge(status: detail.status),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Late: ${detail.lateMinutes}m  •  Early Leave: ${detail.earlyLeaveMinutes}m  •  Overtime: ${detail.overtimeMinutes}m',
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Event Timeline',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.slateDark,
                  ),
                ),
                const SizedBox(height: 10),
                ...detail.events.map((ev) {
                  final isOut = ev.eventType == 'check_out';
                  final isAdmin = ev.eventType == 'admin_correction';
                  final icon = isAdmin
                      ? Icons.edit_note_rounded
                      : isOut
                          ? Icons.logout_rounded
                          : Icons.login_rounded;
                  final timeStr = DateFormat('d MMM yyyy, HH:mm')
                      .format(ev.recordedAt.toLocal());

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child:
                                  Icon(icon, color: AppTheme.primary, size: 19),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ev.eventType
                                        .replaceAll('_', ' ')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: AppTheme.slateDark,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    timeStr,
                                    style: const TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  if (ev.distanceFromOffice != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Distance: ${ev.distanceFromOffice!.round()}m from office',
                                      style: const TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  if (ev.notes != null) ...[
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        ev.notes!,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: FloatingTopBar(
                title: 'Attendance Detail',
                showBackButton: true,
                showProfileAction: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
