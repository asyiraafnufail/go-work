import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (profile) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profile != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.primary,
                        child: Text(
                          profile.fullName.isNotEmpty
                              ? profile.fullName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.fullName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${profile.employeeCode} • ${profile.role}',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              profile.email,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.phonelink_lock_outlined),
                      title: const Text('Device Registration'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/device'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.event_available_outlined),
                      title: const Text('Annual Leave Quota'),
                      trailing: Text('${profile.annualLeaveQuota} days/yr'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.public_outlined),
                      title: const Text('Company Timezone'),
                      trailing: Text(profile.companyTimezone ?? 'Asia/Jakarta'),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      leading: Icon(Icons.privacy_tip_outlined),
                      title: Text('Privacy & GPS'),
                      subtitle: Text(
                        'Foreground GPS only during check-in/out.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('Application Version'),
                      trailing: Text('0.1.0-mvp'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            OutlinedButton.icon(
              onPressed: () async {
                await ref.read(authRepositoryProvider).signOut();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout_rounded, color: Color(0xFFB91C1C)),
              label: const Text(
                'Sign Out',
                style: TextStyle(color: Color(0xFFB91C1C)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
