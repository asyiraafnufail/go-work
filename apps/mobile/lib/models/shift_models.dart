class ScheduledShift {
  const ScheduledShift({
    required this.id,
    required this.workDate,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.shiftName,
    required this.startTime,
    required this.endTime,
    required this.isOvernight,
  });

  final String id;
  final String workDate;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final String shiftName;
  final String startTime;
  final String endTime;
  final bool isOvernight;

  factory ScheduledShift.fromJson(Map<String, dynamic> json) {
    return ScheduledShift(
      id: json['id'] as String,
      workDate: json['work_date'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String),
      endsAt: DateTime.parse(json['ends_at'] as String),
      status: json['status'] as String,
      shiftName: json['shift_name'] as String,
      startTime: json['start_time'] as String,
      endTime: json['end_time'] as String,
      isOvernight: json['is_overnight'] as bool? ?? false,
    );
  }
}

ScheduledShift? findTodayShift(List<ScheduledShift> shifts, [DateTime? now]) {
  final d = now ?? DateTime.now();
  final todayStr =
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  for (final s in shifts) {
    if (s.workDate == todayStr) return s;
  }
  return null;
}
