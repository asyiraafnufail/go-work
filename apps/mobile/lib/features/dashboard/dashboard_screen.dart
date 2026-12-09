import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/error_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/floating_top_bar.dart';
import '../../core/widgets/status_badge.dart';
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

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Future<void> _refresh() async {
    ref.invalidate(myProfileProvider);
    ref.invalidate(scheduleProvider);
    ref.invalidate(attendanceHistoryProvider);
  }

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
        AppToast.show(
          context,
          message: isCheckOut
              ? 'Checked out (${result['distance_meters']}m from office)'
              : 'Checked in: ${result['status']} (${result['distance_meters']}m from office)',
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = friendlyErrorMessage(e);
        final lower = msg.toLowerCase();
        final needsDevice =
            lower.contains('not registered') || lower.contains('revoked');
        final needsAppSettings = lower.contains('permanently denied');
        final needsLocationSettings = lower.contains('services are disabled');
        AppToast.show(
          context,
          message: msg,
          isError: true,
          actionLabel: needsDevice
              ? 'Register'
              : needsAppSettings
                  ? 'Settings'
                  : needsLocationSettings
                      ? 'Enable GPS'
                      : null,
          onAction: needsDevice
              ? () => context.push('/device')
              : needsAppSettings
                  ? () => Geolocator.openAppSettings()
                  : needsLocationSettings
                      ? () => Geolocator.openLocationSettings()
                      : null,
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

    final topOffset = MediaQuery.of(context).padding.top + 82;

    return Scaffold(
      body: Stack(
        children: [
          profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (profile) {
              if (profile == null) {
                return const Center(child: Text('No profile loaded.'));
              }

              final shifts = scheduleAsync.valueOrNull ?? [];
              final todayShift = findTodayShift(shifts);
              final records = historyAsync.valueOrNull ?? [];
              final todaySession = todayShift == null
                  ? null
                  : records
                      .where((r) => r.scheduledShiftId == todayShift.id)
                      .firstOrNull;

              final hasCheckedIn = todaySession?.checkInAt != null;
              final hasCheckedOut = todaySession?.checkOutAt != null;
              final checkInStr = todaySession?.checkInAt != null
                  ? DateFormat('HH:mm')
                      .format(todaySession!.checkInAt!.toLocal())
                  : '--:--';
              final checkOutStr = todaySession?.checkOutAt != null
                  ? DateFormat('HH:mm')
                      .format(todaySession!.checkOutAt!.toLocal())
                  : '--:--';

              return RefreshIndicator(
                edgeOffset: topOffset,
                onRefresh: _refresh,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, topOffset, 16, 112),
                  children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.slateDark, Color(0xFF312E81)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_greeting()},',
                        style: const TextStyle(
                            color: Color(0xFFC7D2FE), fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.fullName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _HeroPill('${profile.employeeCode} • ${profile.departmentName ?? 'General'}'),
                          _HeroPill(DateFormat('EEE, d MMM yyyy').format(DateTime.now())),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Today's Shift",
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.slateDark,
                              ),
                            ),
                            if (todaySession != null)
                              StatusBadge(status: todaySession.status),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (todayShift == null)
                          const Text(
                            'No scheduled shift for today.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          )
                        else ...[
                          Text(
                            '${todayShift.shiftName} (${todayShift.startTime.substring(0, 5)} – ${todayShift.endTime.substring(0, 5)})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _TimeBox(label: 'Check In', value: checkInStr),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _TimeBox(label: 'Check Out', value: checkOutStr),
                              ),
                            ],
                          ),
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
                                hasCheckedIn ? Icons.logout_rounded : Icons.login_rounded,
                              ),
                              label: Text(
                                _submitting
                                    ? 'Processing GPS & Selfie...'
                                    : hasCheckedIn
                                        ? 'Check Out (GPS + Selfie)'
                                        : 'Check In (GPS + Selfie)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _submitting
                                  ? null
                                  : () => _handleAttendance(
                                        todayShift.id,
                                        hasCheckedIn,
                                        scanQr: true,
                                      ),
                              icon: const Icon(Icons.qr_code_scanner_rounded),
                              label: Text(
                                hasCheckedIn ? 'Scan QR & Check Out' : 'Scan QR & Check In',
                              ),
                            ),
                          ] else
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle, color: Color(0xFF047857), size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'Attendance completed for today',
                                    style: TextStyle(
                                      color: Color(0xFF047857),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Monthly Summary (30 Days)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.slateDark,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'Present',
                        value: records.where((r) => r.status == 'present').length,
                        color: const Color(0xFF047857),
                        bg: const Color(0xFFECFDF5),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: 'Late',
                        value: records.where((r) => r.status == 'late').length,
                        color: const Color(0xFFC2410C),
                        bg: const Color(0xFFFFF7ED),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: 'Review',
                        value: records.where((r) => r.needsReview).length,
                        color: const Color(0xFFB45309),
                        bg: const Color(0xFFFEF3C7),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: FloatingTopBar(title: 'Go-Work', showBrandIcon: true),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.slateDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final int value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
