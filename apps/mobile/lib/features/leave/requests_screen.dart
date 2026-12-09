import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/error_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/floating_top_bar.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/hr_models.dart';
import '../../repositories/hr_repository.dart';
import '../auth/auth_provider.dart';
import '../dashboard/dashboard_screen.dart';

final leaveTypesProvider = FutureProvider<List<LeaveTypeItem>>((ref) async {
  ref.watch(authStateProvider);
  return HrRepository().getLeaveTypes();
});

final myLeaveRequestsProvider =
    FutureProvider<List<LeaveRequestItem>>((ref) async {
  ref.watch(authStateProvider);
  return HrRepository().getMyLeaveRequests();
});

final myOvertimeRequestsProvider =
    FutureProvider<List<OvertimeRequestItem>>((ref) async {
  ref.watch(authStateProvider);
  return HrRepository().getMyOvertimeRequests();
});

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  String? _selectedTypeId;
  final _leaveReasonCtrl = TextEditingController();
  DateTime _startDate = DateTime.now().add(const Duration(days: 1));
  DateTime _endDate = DateTime.now().add(const Duration(days: 1));
  bool _submittingLeave = false;

  DateTime _otDate = DateTime.now();
  TimeOfDay _otStart = const TimeOfDay(hour: 17, minute: 0);
  TimeOfDay _otEnd = const TimeOfDay(hour: 19, minute: 0);
  String? _otShiftId;
  final _otReasonCtrl = TextEditingController();
  bool _submittingOt = false;

  @override
  void dispose() {
    _leaveReasonCtrl.dispose();
    _otReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLeave() async {
    if (_selectedTypeId == null || _leaveReasonCtrl.text.trim().isEmpty) return;
    setState(() => _submittingLeave = true);
    try {
      await HrRepository().submitLeaveRequest(
        leaveTypeId: _selectedTypeId!,
        startDate: _startDate.toIso8601String().substring(0, 10),
        endDate: _endDate.toIso8601String().substring(0, 10),
        reason: _leaveReasonCtrl.text.trim(),
      );
      _leaveReasonCtrl.clear();
      ref.invalidate(myLeaveRequestsProvider);
      if (mounted) {
        AppToast.show(context, message: 'Leave request submitted.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, message: friendlyErrorMessage(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _submittingLeave = false);
    }
  }

  Future<void> _submitOvertime() async {
    if (_otReasonCtrl.text.trim().isEmpty) return;
    final startAt = DateTime(_otDate.year, _otDate.month, _otDate.day,
        _otStart.hour, _otStart.minute);
    final endAt = DateTime(
        _otDate.year, _otDate.month, _otDate.day, _otEnd.hour, _otEnd.minute);
    if (!endAt.isAfter(startAt)) {
      AppToast.show(
        context,
        message: 'End time must be after start time.',
        isError: true,
      );
      return;
    }

    setState(() => _submittingOt = true);
    try {
      await HrRepository().submitOvertimeRequest(
        scheduledShiftId: _otShiftId,
        startAt: startAt,
        endAt: endAt,
        reason: _otReasonCtrl.text.trim(),
      );
      _otReasonCtrl.clear();
      ref.invalidate(myOvertimeRequestsProvider);
      if (mounted) {
        AppToast.show(context, message: 'Overtime request submitted.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, message: friendlyErrorMessage(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _submittingOt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typesAsync = ref.watch(leaveTypesProvider);
    final leavesAsync = ref.watch(myLeaveRequestsProvider);
    final otAsync = ref.watch(myOvertimeRequestsProvider);
    final shifts = ref.watch(scheduleProvider).valueOrNull ?? [];
    final topOffset = MediaQuery.of(context).padding.top + 144;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Stack(
          children: [
            TabBarView(
              children: [
                RefreshIndicator(
                  edgeOffset: topOffset,
                  onRefresh: () async =>
                      ref.invalidate(myLeaveRequestsProvider),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, topOffset, 16, 112),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: const Icon(
                                      Icons.beach_access_rounded,
                                      color: AppTheme.primary,
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'New Leave Request',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.slateDark,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              typesAsync.when(
                                loading: () => const LinearProgressIndicator(),
                                error: (e, _) => Text('Error: $e'),
                                data: (types) {
                                  _selectedTypeId ??=
                                      types.isNotEmpty ? types.first.id : null;
                                  return DropdownButtonFormField<String>(
                                    value: _selectedTypeId,
                                    decoration: const InputDecoration(
                                      labelText: 'Leave Type',
                                    ),
                                    items: types
                                        .map((t) => DropdownMenuItem(
                                            value: t.id, child: Text(t.name)))
                                        .toList(),
                                    onChanged: (v) =>
                                        setState(() => _selectedTypeId = v),
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _PickerBox(
                                      icon: Icons.calendar_today_rounded,
                                      label: 'From',
                                      value: DateFormat('d MMM yyyy')
                                          .format(_startDate),
                                      onTap: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate: _startDate,
                                          firstDate: DateTime.now(),
                                          lastDate: DateTime.now()
                                              .add(const Duration(days: 365)),
                                        );
                                        if (picked != null) {
                                          setState(() {
                                            _startDate = picked;
                                            if (_endDate.isBefore(_startDate)) {
                                              _endDate = _startDate;
                                            }
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _PickerBox(
                                      icon: Icons.event_rounded,
                                      label: 'To',
                                      value: DateFormat('d MMM yyyy')
                                          .format(_endDate),
                                      onTap: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate: _endDate,
                                          firstDate: _startDate,
                                          lastDate: DateTime.now()
                                              .add(const Duration(days: 365)),
                                        );
                                        if (picked != null) {
                                          setState(() => _endDate = picked);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _leaveReasonCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Reason',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed:
                                    _submittingLeave ? null : _submitLeave,
                                child: Text(_submittingLeave
                                    ? 'Submitting...'
                                    : 'Submit Leave Request'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'My Leave Requests',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.slateDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      leavesAsync.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (e, _) => Text('Error: $e'),
                        data: (list) {
                          if (list.isEmpty) {
                            return const _EmptyRequestCard(
                                'No leave requests submitted yet.');
                          }
                          return Column(
                            children: list
                                .map(
                                  (r) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEEF2FF),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: const Icon(
                                                Icons.event_note_rounded,
                                                color: AppTheme.primary,
                                                size: 19,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${r.startDate} → ${r.endDate}',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    r.reason,
                                                    style: const TextStyle(
                                                      color: Color(0xFF64748B),
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            StatusBadge(status: r.status),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                RefreshIndicator(
                  edgeOffset: topOffset,
                  onRefresh: () async =>
                      ref.invalidate(myOvertimeRequestsProvider),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, topOffset, 16, 112),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: const Icon(
                                      Icons.more_time_rounded,
                                      color: AppTheme.primary,
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'New Overtime Request',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.slateDark,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String?>(
                                value: _otShiftId,
                                decoration: const InputDecoration(
                                  labelText: 'Linked Shift (Optional)',
                                ),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('No specific shift'),
                                  ),
                                  ...shifts.map(
                                    (s) => DropdownMenuItem<String?>(
                                      value: s.id,
                                      child:
                                          Text('${s.workDate} • ${s.shiftName}'),
                                    ),
                                  ),
                                ],
                                onChanged: (v) => setState(() => _otShiftId = v),
                              ),
                              const SizedBox(height: 12),
                              _PickerBox(
                                icon: Icons.calendar_today_rounded,
                                label: 'Overtime Date',
                                value: DateFormat('EEE, d MMM yyyy')
                                    .format(_otDate),
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _otDate,
                                    firstDate: DateTime.now()
                                        .subtract(const Duration(days: 7)),
                                    lastDate: DateTime.now()
                                        .add(const Duration(days: 60)),
                                  );
                                  if (picked != null) {
                                    setState(() => _otDate = picked);
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _PickerBox(
                                      icon: Icons.schedule_rounded,
                                      label: 'Start Time',
                                      value: _otStart.format(context),
                                      onTap: () async {
                                        final t = await showTimePicker(
                                            context: context,
                                            initialTime: _otStart);
                                        if (t != null) {
                                          setState(() => _otStart = t);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _PickerBox(
                                      icon: Icons.schedule_rounded,
                                      label: 'End Time',
                                      value: _otEnd.format(context),
                                      onTap: () async {
                                        final t = await showTimePicker(
                                            context: context,
                                            initialTime: _otEnd);
                                        if (t != null) {
                                          setState(() => _otEnd = t);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _otReasonCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Reason',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed:
                                    _submittingOt ? null : _submitOvertime,
                                child: Text(_submittingOt
                                    ? 'Submitting...'
                                    : 'Submit Overtime Request'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'My Overtime Requests',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.slateDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      otAsync.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (e, _) => Text('Error: $e'),
                        data: (list) {
                          if (list.isEmpty) {
                            return const _EmptyRequestCard(
                                'No overtime requests submitted yet.');
                          }
                          return Column(
                            children: list
                                .map(
                                  (o) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEEF2FF),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: const Icon(
                                                Icons.more_time_rounded,
                                                color: AppTheme.primary,
                                                size: 19,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${DateFormat('d MMM, HH:mm').format(o.startAt.toLocal())} → ${DateFormat('HH:mm').format(o.endAt.toLocal())}',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    o.reason,
                                                    style: const TextStyle(
                                                      color: Color(0xFF64748B),
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            StatusBadge(status: o.status),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FloatingTopBar(title: 'HR Requests'),
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.border),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0D0F172A),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: TabBar(
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        indicator: BoxDecoration(
                          color: AppTheme.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: const Color(0xFF64748B),
                        tabs: const [Tab(text: 'Leave'), Tab(text: 'Overtime')],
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

class _PickerBox extends StatelessWidget {
  const _PickerBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: AppTheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.slateDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRequestCard extends StatelessWidget {
  const _EmptyRequestCard(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
          ),
        ),
      ),
    );
  }
}
