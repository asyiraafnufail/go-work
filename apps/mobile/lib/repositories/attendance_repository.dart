import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config/env.dart';
import '../models/attendance_models.dart';

class AttendanceRepository {
  SupabaseClient? get _client =>
      Env.isSupabaseConfigured ? Supabase.instance.client : null;

  Future<List<AttendanceRecord>> getMyAttendance() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return [];

    final res = await client.rpc('get_my_attendance') as Map<String, dynamic>;
    if (res['success'] != true) {
      throw Exception((res['error'] as Map<String, dynamic>?)?['message'] ??
          'Failed to load attendance.');
    }
    final list = res['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Position> _captureForegroundGps() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled. Please enable GPS.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required for attendance.');
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  Future<String> _captureAndUploadSelfie(SupabaseClient client) async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      imageQuality: 65,
      maxWidth: 720,
      maxHeight: 720,
    );
    if (photo == null) {
      throw Exception('Live selfie is required to complete attendance.');
    }

    final uid = client.auth.currentUser!.id;
    final path = '$uid/${const Uuid().v4()}.jpg';
    await client.storage.from('attendance-selfies').upload(
          path,
          File(photo.path),
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return path;
  }

  Future<Map<String, dynamic>> submitAttendance({
    required String scheduledShiftId,
    required bool isCheckOut,
  }) async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) {
      throw Exception('Not authenticated.');
    }

    final position = await _captureForegroundGps();
    final selfiePath = await _captureAndUploadSelfie(client);

    final rpcName = isCheckOut ? 'check_out' : 'check_in';
    final res = await client.rpc(rpcName, params: {
      'p_scheduled_shift_id': scheduledShiftId,
      'p_latitude': position.latitude,
      'p_longitude': position.longitude,
      'p_gps_accuracy': position.accuracy,
      'p_client_captured_at': DateTime.now().toUtc().toIso8601String(),
      'p_selfie_storage_path': selfiePath,
      'p_is_mock_location': position.isMocked,
      'p_idempotency_key': const Uuid().v4(),
    }) as Map<String, dynamic>;

    if (res['success'] != true) {
      throw Exception((res['error'] as Map<String, dynamic>?)?['message'] ??
          'Attendance submission failed.');
    }
    return res['data'] as Map<String, dynamic>;
  }
}
