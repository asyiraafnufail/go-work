import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/error_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/floating_top_bar.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/hr_models.dart';
import '../../repositories/hr_repository.dart';
import '../dashboard/dashboard_screen.dart';

final leaveTypesProvider = FutureProvider<List<LeaveTypeItem>>((ref) async {
  return HrRepository().getLeaveTypes();
});

final myLeaveRequestsProvider =
    FutureProvider<List<LeaveRequestItem>>((ref) async {
  return HrRepository().getMyLeaveRequests();
});

final myOvertimeRequestsProvider =
    FutureProvider<List<OvertimeRequestItem>>((ref) async {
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Leave request submitted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(e)),
            backgroundColor: Colors.red.shade700,
          ),
        );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('End time must be after start time.'),
          backgroundColor: Colors.red.shade700,
        ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Overtime request submitted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(e)),
            backgroundColor: Colors.red.shade700,
          ),
        );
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

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const FloatingTopBar(title: 'HR Requests'),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.border),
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
              Expanded(
                child: TabBarView(
                  children: [
                    ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('New Leave Request',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 12),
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
                                border: OutlineInputBorder(),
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
                              child: OutlinedButton(
                                onPressed: () async {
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
                                child: Text(
                                    'From: ${_startDate.toIso8601String().substring(0, 10)}'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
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
                                child: Text(
                                    'To: ${_endDate.toIso8601String().substring(0, 10)}'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _leaveReasonCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Reason',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _submittingLeave ? null : _submitLeave,
                          child: Text(
                              _submittingLeave ? 'Submitting...' : 'Submit'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('My Leave Requests',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                leavesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Error: $e'),
                  data: (list) => Column(
                    children: list
                        .map((r) => Card(
                              child: ListTile(
                                title: Text('${r.startDate} → ${r.endDate}'),
                                subtitle: Text(r.reason),
                                trailing: StatusBadge(status: r.status),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('New Overtime Request',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String?>(
                          value: _otShiftId,
                          decoration: const InputDecoration(
                            labelText: 'Linked Shift (Optional)',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('No specific shift'),
                            ),
                            ...shifts.map(
                              (s) => DropdownMenuItem<String?>(
                                value: s.id,
                                child: Text('${s.workDate} • ${s.shiftName}'),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _otShiftId = v),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _otDate,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 7)),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 60)),
                            );
                            if (picked != null) {
                              setState(() => _otDate = picked);
                            }
                          },
                          child: Text(
                              'Date: ${_otDate.toIso8601String().substring(0, 10)}'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  final t = await showTimePicker(
                                      context: context, initialTime: _otStart);
                                  if (t != null) setState(() => _otStart = t);
                                },
                                child: Text('Start: ${_otStart.format(context)}'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  final t = await showTimePicker(
                                      context: context, initialTime: _otEnd);
                                  if (t != null) setState(() => _otEnd = t);
                                },
                                child: Text('End: ${_otEnd.format(context)}'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _otReasonCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Reason',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _submittingOt ? null : _submitOvertime,
                          child:
                              Text(_submittingOt ? 'Submitting...' : 'Submit'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('My Overtime Requests',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                otAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Error: $e'),
                  data: (list) => Column(
                    children: list
                        .map((o) => Card(
                              child: ListTile(
                                title: Text(
                                    '${o.startAt.toLocal().toString().substring(0, 16)} → ${o.endAt.toLocal().toString().substring(11, 16)}'),
                                subtitle: Text(o.reason),
                                trailing: StatusBadge(status: o.status),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
