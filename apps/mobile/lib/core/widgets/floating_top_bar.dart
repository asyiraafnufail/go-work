import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

class FloatingTopBar extends StatelessWidget {
  const FloatingTopBar({
    super.key,
    required this.title,
    this.showBrandIcon = false,
    this.showBackButton = false,
    this.showProfileAction = true,
  });

  final String title;
  final bool showBrandIcon;
  final bool showBackButton;
  final bool showProfileAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (showBackButton) ...[
            InkWell(
              onTap: () => context.pop(),
              borderRadius: BorderRadius.circular(999),
              child: const CircleAvatar(
                radius: 17,
                backgroundColor: Color(0xFFF1F5F9),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 18,
                  color: AppTheme.slateDark,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ] else if (showBrandIcon) ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.fingerprint_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.slateDark,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (showProfileAction)
            InkWell(
              onTap: () => context.push('/profile'),
              borderRadius: BorderRadius.circular(999),
              child: const CircleAvatar(
                radius: 17,
                backgroundColor: Color(0xFFEEF2FF),
                child: Icon(
                  Icons.person_rounded,
                  size: 19,
                  color: AppTheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
