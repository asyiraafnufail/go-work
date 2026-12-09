import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../models/employee_profile.dart';
import '../services/device_service.dart';

class AuthRepository {
  SupabaseClient? get _client =>
      Env.isSupabaseConfigured ? Supabase.instance.client : null;

  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  Session? get currentSession => _client?.auth.currentSession;

  Future<void> signIn(String email, String password) async {
    final client = _client;
    if (client == null) {
      throw Exception('Supabase is not configured.');
    }
    await client.auth.signInWithPassword(email: email, password: password);
    try {
      await DeviceService().registerCurrentDevice();
    } catch (_) {
      // Allow login to succeed; attendance/device screen will surface device status if blocked.
    }
  }

  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut();
  }

  Future<void> resetPasswordForEmail(String email) async {
    final client = _client;
    if (client == null) throw Exception('Supabase is not configured.');
    await client.auth.resetPasswordForEmail(email);
  }

  Future<void> updatePassword(String newPassword) async {
    final client = _client;
    if (client == null) throw Exception('Supabase is not configured.');
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<EmployeeProfile?> getMyProfile() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return null;

    final response = await client.rpc('get_my_profile');
    final map = response as Map<String, dynamic>;
    if (map['success'] != true || map['data'] == null) {
      final err = map['error'] as Map<String, dynamic>?;
      throw Exception(err?['message'] ?? 'Failed to load profile.');
    }
    return EmployeeProfile.fromJson(map['data'] as Map<String, dynamic>);
  }
}
