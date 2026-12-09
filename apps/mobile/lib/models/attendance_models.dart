class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.scheduledShiftId,
    required this.workDate,
    required this.shiftName,
    required this.lateMinutes,
    required this.earlyLeaveMinutes,
    required this.overtimeMinutes,
    required this.status,
    required this.needsReview,
    this.checkInAt,
    this.checkOutAt,
  });

  final String id;
  final String scheduledShiftId;
  final String workDate;
  final String shiftName;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final int lateMinutes;
  final int earlyLeaveMinutes;
  final int overtimeMinutes;
  final String status;
  final bool needsReview;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: json['id'] as String,
      scheduledShiftId: json['scheduled_shift_id'] as String,
      workDate: json['work_date'] as String,
      shiftName: json['shift_name'] as String,
      checkInAt: json['check_in_at'] != null
          ? DateTime.parse(json['check_in_at'] as String)
          : null,
      checkOutAt: json['check_out_at'] != null
          ? DateTime.parse(json['check_out_at'] as String)
          : null,
      lateMinutes: json['late_minutes'] as int? ?? 0,
      earlyLeaveMinutes: json['early_leave_minutes'] as int? ?? 0,
      overtimeMinutes: json['overtime_minutes'] as int? ?? 0,
      status: json['status'] as String,
      needsReview: json['needs_review'] as bool? ?? false,
    );
  }
}
