import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config/env.dart';

class DeviceService {
  static const _storage = FlutterSecureStorage();
  static const _key = 'go_work_installation_id';

  Future<String> getOrCreateInstallationId() async {
    final existing = await _storage.read(key: _key);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = const Uuid().v4();
    await _storage.write(key: _key, value: created);
    return created;
  }

  String get platform => Platform.isIOS ? 'ios' : 'android';

  Future<String> registerCurrentDevice() async {
    if (!Env.isSupabaseConfigured) {
      throw Exception('Supabase is not configured.');
    }
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) {
      throw Exception('Not authenticated.');
    }

    final installationId = await getOrCreateInstallationId();
    final res = await client.rpc('register_device', params: {
      'p_installation_id': installationId,
      'p_platform': platform,
      'p_device_name': '${Platform.operatingSystem} (${Platform.operatingSystemVersion})',
    }) as Map<String, dynamic>;

    if (res['success'] != true) {
      throw Exception((res['error'] as Map<String, dynamic>?)?['message'] ??
          'Failed to register device.');
    }
    final data = res['data'] as Map<String, dynamic>;
    return data['status'] as String;
  }
}
