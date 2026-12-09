import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/error_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/floating_top_bar.dart';
import '../auth/auth_provider.dart';
import '../dashboard/dashboard_screen.dart';
import '../leave/requests_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _openChangePasswordSheet(
      BuildContext context, WidgetRef ref) async {
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Change Password',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.slateDark,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  validator: (v) => (v == null || v.length < 8)
                      ? 'Minimum 8 characters'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  validator: (v) =>
                      v != newCtrl.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref
                                .read(authRepositoryProvider)
                                .updatePassword(newCtrl.text);
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            if (context.mounted) {
                              AppToast.show(
                                context,
                                message: 'Password updated successfully.',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppToast.show(
                                context,
                                message: friendlyErrorMessage(e),
                                isError: true,
                              );
                            }
                          } finally {
                            if (sheetCtx.mounted) {
                              setSheetState(() => saving = false);
                            }
                          }
                        },
                  child: Text(saving ? 'Updating...' : 'Update Password'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);

    final topOffset = MediaQuery.of(context).padding.top + 82;

    return Scaffold(
      body: Stack(
        children: [
          profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (profile) => ListView(
              padding: EdgeInsets.fromLTRB(16, topOffset, 16, 28),
              children: [
                    if (profile != null) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.slateDark, Color(0xFF312E81)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.35),
                                  width: 2,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 30,
                                backgroundColor: AppTheme.primary,
                                child: Text(
                                  profile.fullName.isNotEmpty
                                      ? profile.fullName[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.fullName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    profile.email,
                                    style: const TextStyle(
                                      color: Color(0xFFC7D2FE),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _ProfilePill(profile.employeeCode),
                                      _ProfilePill(profile.role.replaceAll('_', ' ')),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _InfoCard(
                              icon: Icons.event_available_rounded,
                              iconColor: const Color(0xFF047857),
                              iconBg: const Color(0xFFECFDF5),
                              label: 'Leave Quota',
                              value: '${profile.annualLeaveQuota} days/yr',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _InfoCard(
                              icon: Icons.public_rounded,
                              iconColor: AppTheme.primary,
                              iconBg: const Color(0xFFEEF2FF),
                              label: 'Timezone',
                              value: profile.companyTimezone ?? 'Asia/Jakarta',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Column(
                          children: [
                            _SettingsRow(
                              icon: Icons.phonelink_lock_rounded,
                              iconColor: AppTheme.primary,
                              iconBg: const Color(0xFFEEF2FF),
                              title: 'Device Registration',
                              subtitle: 'Manage bound attendance device',
                              trailing: const Icon(Icons.chevron_right_rounded,
                                  color: Color(0xFF94A3B8)),
                              onTap: () => context.push('/device'),
                            ),
                            const Divider(height: 1, indent: 68),
                            _SettingsRow(
                              icon: Icons.lock_reset_rounded,
                              iconColor: AppTheme.primary,
                              iconBg: const Color(0xFFEEF2FF),
                              title: 'Change Password',
                              subtitle: 'Update your account password',
                              trailing: const Icon(Icons.chevron_right_rounded,
                                  color: Color(0xFF94A3B8)),
                              onTap: () => _openChangePasswordSheet(context, ref),
                            ),
                            const Divider(height: 1, indent: 68),
                            const _SettingsRow(
                              icon: Icons.privacy_tip_rounded,
                              iconColor: Color(0xFF047857),
                              iconBg: Color(0xFFECFDF5),
                              title: 'Privacy & GPS',
                              subtitle: 'Foreground GPS only during check-in/out',
                            ),
                            const Divider(height: 1, indent: 68),
                            const _SettingsRow(
                              icon: Icons.info_rounded,
                              iconColor: Color(0xFF475569),
                              iconBg: Color(0xFFF1F5F9),
                              title: 'Application Version',
                              subtitle: '0.1.0-mvp',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF2F2),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        foregroundColor: const Color(0xFFB91C1C),
                      ),
                      onPressed: () async {
                        await ref.read(authRepositoryProvider).signOut();
                        ref.invalidate(myProfileProvider);
                        ref.invalidate(scheduleProvider);
                        ref.invalidate(attendanceHistoryProvider);
                        ref.invalidate(leaveTypesProvider);
                        ref.invalidate(myLeaveRequestsProvider);
                        ref.invalidate(myOvertimeRequestsProvider);
                        if (context.mounted) context.go('/login');
                      },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Sign Out'),
                    ),
                  ],
                ),
              ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: FloatingTopBar(
                title: 'Profile & Settings',
                showBackButton: true,
                showProfileAction: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePill extends StatelessWidget {
  const _ProfilePill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(height: 10),
            Text(label,
                style:
                    const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.slateDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.slateDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
