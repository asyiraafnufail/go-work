import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_models.dart';
import '../../repositories/hr_repository.dart';

final leaveTypesProvider = FutureProvider<List<LeaveTypeItem>>((ref) async {
  return HrRepository().getLeaveTypes();
});

final myLeaveRequestsProvider =
    FutureProvider<List<LeaveRequestItem>>((ref) async {
  return HrRepository().getMyLeaveRequests();
});

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  String? _selectedTypeId;
  final _reasonController = TextEditingController();
  DateTime _startDate = DateTime.now().add(const Duration(days: 1));
  DateTime _endDate = DateTime.now().add(const Duration(days: 1));
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_selectedTypeId == null || _reasonController.text.trim().isEmpty) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await HrRepository().submitLeaveRequest(
        leaveTypeId: _selectedTypeId!,
        startDate: _startDate.toIso8601String().substring(0, 10),
        endDate: _endDate.toIso8601String().substring(0, 10),
        reason: _reasonController.text.trim(),
      );
      _reasonController.clear();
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
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typesAsync = ref.watch(leaveTypesProvider);
    final requestsAsync = ref.watch(myLeaveRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Leave Requests')),
      body: ListView(
        padding: const EdgeInsets.all(16),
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
                        onChanged: (v) => setState(() => _selectedTypeId = v),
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
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365)),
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
                            'From: ${_startDate.toIso8601String().substring(0, 10)}',
                          ),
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
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setState(() => _endDate = picked);
                            }
                          },
                          child: Text(
                            'To: ${_endDate.toIso8601String().substring(0, 10)}',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Reason',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(_submitting ? 'Submitting...' : 'Submit'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('My Requests', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          requestsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (list) => Column(
              children: list
                  .map(
                    (r) => Card(
                      child: ListTile(
                        title: Text('${r.startDate} → ${r.endDate}'),
                        subtitle: Text(r.reason),
                        trailing: Text(r.status),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
