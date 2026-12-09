import 'package:flutter/material.dart';

import '../../config/env.dart';

class DashboardPlaceholderScreen extends StatelessWidget {
  const DashboardPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final configured = Env.isSupabaseConfigured;

    return Scaffold(
      appBar: AppBar(title: const Text('Go-Work Attendance')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  configured ? Icons.check_circle : Icons.info_outline,
                  color: configured ? Colors.green : Colors.amber.shade700,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Phase 0 — Project Foundation',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        configured
                            ? 'Supabase Cloud Dev credentials configured.'
                            : 'Supabase Dev credentials not configured yet. Pass SUPABASE_URL and SUPABASE_ANON_KEY via --dart-define in Phase 1.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
