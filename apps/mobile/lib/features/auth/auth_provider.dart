import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/employee_profile.dart';
import '../../repositories/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

final myProfileProvider = FutureProvider<EmployeeProfile?>((ref) async {
  ref.watch(authStateProvider);
  return ref.read(authRepositoryProvider).getMyProfile();
});
