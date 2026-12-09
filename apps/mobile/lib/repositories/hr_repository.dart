import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../models/hr_models.dart';

class HrRepository {
  SupabaseClient? get _client =>
      Env.isSupabaseConfigured ? Supabase.instance.client : null;

  Future<List<LeaveTypeItem>> getLeaveTypes() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return [];
    final rows = await client.from('leave_types').select('id, name').order('name');
    return (rows as List<dynamic>)
        .map((e) => LeaveTypeItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LeaveRequestItem>> getMyLeaveRequests() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return [];
    final rows = await client
        .from('leave_requests')
        .select('id, start_date, end_date, reason, status')
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => LeaveRequestItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> submitLeaveRequest({
    required String leaveTypeId,
    required String startDate,
    required String endDate,
    required String reason,
  }) async {
    final client = _client;
    if (client == null) throw Exception('Supabase not configured.');
    final res = await client.rpc('submit_leave_request', params: {
      'p_leave_type_id': leaveTypeId,
      'p_start_date': startDate,
      'p_end_date': endDate,
      'p_reason': reason,
    }) as Map<String, dynamic>;

    if (res['success'] != true) {
      throw Exception((res['error'] as Map<String, dynamic>?)?['message'] ??
          'Failed to submit leave request.');
    }
  }

  Future<List<OvertimeRequestItem>> getMyOvertimeRequests() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return [];
    final rows = await client
        .from('overtime_requests')
        .select('id, scheduled_shift_id, start_at, end_at, reason, status')
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => OvertimeRequestItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> submitOvertimeRequest({
    String? scheduledShiftId,
    required DateTime startAt,
    required DateTime endAt,
    required String reason,
  }) async {
    final client = _client;
    if (client == null) throw Exception('Supabase not configured.');
    final res = await client.rpc('submit_overtime_request', params: {
      'p_scheduled_shift_id': scheduledShiftId,
      'p_start_at': startAt.toUtc().toIso8601String(),
      'p_end_at': endAt.toUtc().toIso8601String(),
      'p_reason': reason,
    }) as Map<String, dynamic>;

    if (res['success'] != true) {
      throw Exception((res['error'] as Map<String, dynamic>?)?['message'] ??
          'Failed to submit overtime request.');
    }
  }
}
