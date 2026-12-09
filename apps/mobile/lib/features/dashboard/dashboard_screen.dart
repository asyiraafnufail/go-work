import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/error_helper.dart';
import '../../models/attendance_models.dart';
import '../../models/shift_models.dart';
import '../../repositories/attendance_repository.dart';
import '../../repositories/shift_repository.dart';
import '../auth/auth_provider.dart';

final scheduleProvider = FutureProvider<List<ScheduledShift>>((ref) async {
  ref.watch(authStateProvider);
  return ShiftRepository().getMySchedule();
});

final attendanceHistoryProvider =
    FutureProvider<List<AttendanceRecord>>((ref) async {
  ref.watch(authStateProvider);
  return AttendanceRepository().getMyAttendance();
});

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _submitting = false;

  Future<void> _handleAttendance(
    String scheduledShiftId,
    bool isCheckOut, {
    bool scanQr = false,
  }) async {
    String? qrToken;
    if (scanQr) {
      qrToken = await context.push<String>('/qr-scan');
      if (qrToken == null || qrToken.isEmpty) return;
    }

    setState(() => _submitting = true);
    try {
      final result = await AttendanceRepository().submitAttendance(
        scheduledShiftId: scheduledShiftId,
        isCheckOut: isCheckOut,
        qrToken: qrToken,
      );
      ref.invalidate(attendanceHistoryProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCheckOut
                  ? 'Checked out (${result['distance_meters']}m from office)'
                  : 'Checked in: ${result['status']} (${result['distance_meters']}m from office)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = friendlyErrorMessage(e);
        final needsDevice = msg.toLowerCase().contains('not registered') ||
            msg.toLowerCase().contains('revoked');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.red.shade700,
            action: needsDevice
                ? SnackBarAction(
                    label: 'Register Device',
                    textColor: Colors.white,
                    onPressed: () => context.push('/device'),
                  )
                : null,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(myProfileProvider);
    final scheduleAsync = ref.watch(scheduleProvider);
    final historyAsync = ref.watch(attendanceHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Go-Work Attendance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('No profile loaded.'));
          }

          final shifts = scheduleAsync.valueOrNull ?? [];
          final todayShift = shifts.isNotEmpty ? shifts.first : null;
          final records = historyAsync.valueOrNull ?? [];
          final todaySession = todayShift == null
              ? null
              : records
                  .where((r) => r.scheduledShiftId == todayShift.id)
                  .firstOrNull;

          final hasCheckedIn = todaySession?.checkInAt != null;
          final hasCheckedOut = todaySession?.checkOutAt != null;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text('${profile.employeeCode} • ${profile.role}'),
                      const SizedBox(height: 4),
                      Text(
                        '${profile.companyName ?? ''} (${profile.departmentName ?? 'No Department'})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        "Today's Shift",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (todayShift == null)
                        const Text('No scheduled shift for today.')
                      else ...[
                        Text(
                          '${todayShift.shiftName} (${todayShift.startTime.substring(0, 5)} – ${todayShift.endTime.substring(0, 5)})',
                        ),
                        const SizedBox(height: 4),
                        Text('Date: ${todayShift.workDate}'),
                        if (todaySession != null) ...[
                          const SizedBox(height: 4),
                          Text('Status: ${todaySession.status}'),
                        ],
                        const SizedBox(height: 16),
                        if (!hasCheckedOut) ...[
                          FilledButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _handleAttendance(
                                      todayShift.id,
                                      hasCheckedIn,
                                    ),
                            icon: Icon(
                              hasCheckedIn ? Icons.logout : Icons.login,
                            ),
                            label: Text(
                              _submitting
                                  ? 'Processing GPS & Selfie...'
                                  : hasCheckedIn
                                      ? 'Check Out (GPS + Selfie)'
                                      : 'Check In (GPS + Selfie)',
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _handleAttendance(
                                      todayShift.id,
                                      hasCheckedIn,
                                      scanQr: true,
                                    ),
                            icon: const Icon(Icons.qr_code_scanner),
                            label: Text(
                              hasCheckedIn
                                  ? 'Scan QR & Check Out'
                                  : 'Scan QR & Check In',
                            ),
                          ),
                        ] else
                          const Text(
                            'Attendance completed for this shift.',
                            style: TextStyle(color: Colors.green),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monthly Summary (Last 30 Days)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Present: ${records.where((r) => r.status == 'present').length}  •  '
                        'Late: ${records.where((r) => r.status == 'late').length}  •  '
                        'Review: ${records.where((r) => r.needsReview).length}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.history, size: 18),
                    label: const Text('History'),
                    onPressed: () => context.push('/attendance'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.calendar_today, size: 18),
                    label: const Text('Schedule'),
                    onPressed: () => context.push('/schedule'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.event_note, size: 18),
                    label: const Text('Requests (Leave & OT)'),
                    onPressed: () => context.push('/requests'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
