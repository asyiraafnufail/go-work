import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    Color bg;
    Color fg;

    if (s == 'present' || s == 'approved' || s == 'completed') {
      bg = const Color(0xFFECFDF5);
      fg = const Color(0xFF047857);
    } else if (s == 'late' || s == 'pending') {
      bg = const Color(0xFFFFF7ED);
      fg = const Color(0xFFC2410C);
    } else if (s == 'needs_review') {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFB45309);
    } else if (s == 'rejected' || s == 'absent') {
      bg = const Color(0xFFFEF2F2);
      fg = const Color(0xFFB91C1C);
    } else {
      bg = const Color(0xFFEEF2FF);
      fg = const Color(0xFF4338CA);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
