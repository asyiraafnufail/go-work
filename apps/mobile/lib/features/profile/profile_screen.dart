import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Employee Profile')),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (profile) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (profile != null) ...[
              ListTile(title: const Text('Name'), subtitle: Text(profile.fullName)),
              ListTile(title: const Text('Email'), subtitle: Text(profile.email)),
              ListTile(title: const Text('Employee Code'), subtitle: Text(profile.employeeCode)),
              ListTile(title: const Text('Role'), subtitle: Text(profile.role)),
              ListTile(
                title: const Text('Annual Leave Quota'),
                subtitle: Text('${profile.annualLeaveQuota} days/year'),
              ),
              ListTile(
                title: const Text('Company Timezone'),
                subtitle: Text(profile.companyTimezone ?? 'Asia/Jakarta'),
              ),
              const ListTile(
                title: Text('Privacy & Location'),
                subtitle: Text('Foreground GPS only during check-in/out. No background tracking.'),
              ),
              const ListTile(
                title: Text('Application Version'),
                subtitle: Text('0.1.0-mvp'),
              ),
              ListTile(
                leading: const Icon(Icons.phonelink_lock),
                title: const Text('Device Registration'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/device'),
              ),
              const SizedBox(height: 20),
            ],
            OutlinedButton.icon(
              onPressed: () async {
                await ref.read(authRepositoryProvider).signOut();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign Out'),
            ),
          ],
        ),
      ),
    );
  }
}
