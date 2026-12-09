import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/error_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../repositories/attendance_repository.dart';
import '../dashboard/dashboard_screen.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _openQuickAttendance(BuildContext context, WidgetRef ref) {
    final shifts = ref.read(scheduleProvider).valueOrNull ?? [];
    final todayShift = shifts.isNotEmpty ? shifts.first : null;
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(e)),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idx = navigationShell.currentIndex;

    return Scaffold(
      body: navigationShell,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: SizedBox(
        width: 60,
        height: 60,
        child: FloatingActionButton(
          onPressed: () => _openQuickAttendance(context, ref),
          child: const Icon(Icons.fingerprint_rounded, size: 30),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        color: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 8,
        height: 68,
        padding: EdgeInsets.zero,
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
            const SizedBox(width: 64),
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
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
