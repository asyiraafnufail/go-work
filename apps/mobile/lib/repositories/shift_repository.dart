import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../models/shift_models.dart';

class ShiftRepository {
  SupabaseClient? get _client =>
      Env.isSupabaseConfigured ? Supabase.instance.client : null;

  Future<List<ScheduledShift>> getMySchedule() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return [];

    final res = await client.rpc('get_my_schedule') as Map<String, dynamic>;
    if (res['success'] != true) {
      throw Exception((res['error'] as Map<String, dynamic>?)?['message'] ??
          'Failed to load schedule.');
    }
    final list = res['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => ScheduledShift.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
