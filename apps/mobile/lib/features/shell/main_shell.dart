import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/error_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../models/shift_models.dart';
import '../../repositories/attendance_repository.dart';
import '../dashboard/dashboard_screen.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _openQuickAttendance(BuildContext context, WidgetRef ref) {
    final shifts = ref.read(scheduleProvider).valueOrNull ?? [];
    final todayShift = findTodayShift(shifts);
    final records = ref.read(attendanceHistoryProvider).valueOrNull ?? [];
    final todaySession = todayShift == null
        ? null
        : records.where((r) => r.scheduledShiftId == todayShift.id).firstOrNull;
    final hasCheckedIn = todaySession?.checkInAt != null;
    final hasCheckedOut = todaySession?.checkOutAt != null;

    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Quick Attendance',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.slateDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              todayShift == null
                  ? 'No scheduled shift for today.'
                  : hasCheckedOut
                      ? 'Today\'s attendance is already completed.'
                      : '${todayShift.shiftName} • ${todayShift.startTime.substring(0, 5)} – ${todayShift.endTime.substring(0, 5)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
            const SizedBox(height: 20),
            if (todayShift != null && !hasCheckedOut) ...[
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(sheetCtx);
                  await _submitFromFab(
                    context,
                    ref,
                    todayShift.id,
                    hasCheckedIn,
                    scanQr: false,
                  );
                },
                icon: Icon(
                  hasCheckedIn ? Icons.logout_rounded : Icons.login_rounded,
                ),
                label: Text(
                  hasCheckedIn
                      ? 'Check Out (GPS + Selfie)'
                      : 'Check In (GPS + Selfie)',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(sheetCtx);
                  await _submitFromFab(
                    context,
                    ref,
                    todayShift.id,
                    hasCheckedIn,
                    scanQr: true,
                  );
                },
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: Text(
                  hasCheckedIn ? 'Scan QR & Check Out' : 'Scan QR & Check In',
                ),
              ),
            ] else
              FilledButton(
                onPressed: () {
                  Navigator.pop(sheetCtx);
                  navigationShell.goBranch(0);
                },
                child: const Text('Go to Home'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitFromFab(
    BuildContext context,
    WidgetRef ref,
    String shiftId,
    bool isCheckOut, {
    required bool scanQr,
  }) async {
    String? qrToken;
    if (scanQr) {
      qrToken = await context.push<String>('/qr-scan');
      if (qrToken == null || qrToken.isEmpty) return;
    }

    try {
      final result = await AttendanceRepository().submitAttendance(
        scheduledShiftId: shiftId,
        isCheckOut: isCheckOut,
        qrToken: qrToken,
      );
      ref.invalidate(attendanceHistoryProvider);
      if (context.mounted) {
        AppToast.show(
          context,
          message: isCheckOut
              ? 'Checked out (${result['distance_meters']}m from office)'
              : 'Checked in: ${result['status']} (${result['distance_meters']}m from office)',
        );
      }
    } catch (e) {
      if (context.mounted) {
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
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idx = navigationShell.currentIndex;

    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              height: 66,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppTheme.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x140F172A),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _NavItem(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home',
                    selected: idx == 0,
                    onTap: () => navigationShell.goBranch(0),
                  ),
                  _NavItem(
                    icon: Icons.calendar_month_outlined,
                    activeIcon: Icons.calendar_month_rounded,
                    label: 'Schedule',
                    selected: idx == 1,
                    onTap: () => navigationShell.goBranch(1),
                  ),
                  const SizedBox(width: 72),
                  _NavItem(
                    icon: Icons.history_outlined,
                    activeIcon: Icons.history_rounded,
                    label: 'History',
                    selected: idx == 2,
                    onTap: () => navigationShell.goBranch(2),
                  ),
                  _NavItem(
                    icon: Icons.assignment_outlined,
                    activeIcon: Icons.assignment_rounded,
                    label: 'Requests',
                    selected: idx == 3,
                    onTap: () => navigationShell.goBranch(3),
                  ),
                ],
              ),
            ),
            Positioned(
              top: -18,
              child: GestureDetector(
                onTap: () => _openQuickAttendance(context, ref),
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppTheme.primary, Color(0xFF312E81)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: AppTheme.canvas, width: 4),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x404F46E5),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.fingerprint_rounded,
                    color: Colors.white,
                    size: 30,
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

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.primary : const Color(0xFF64748B);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEEF2FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? activeIcon : icon, color: color, size: 21),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
