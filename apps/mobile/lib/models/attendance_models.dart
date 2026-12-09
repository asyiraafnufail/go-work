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

class AttendanceEventItem {
  const AttendanceEventItem({
    required this.id,
    required this.eventType,
    required this.recordedAt,
    this.distanceFromOffice,
    this.gpsAccuracy,
    this.notes,
  });

  final String id;
  final String eventType;
  final DateTime recordedAt;
  final double? distanceFromOffice;
  final double? gpsAccuracy;
  final String? notes;

  factory AttendanceEventItem.fromJson(Map<String, dynamic> json) {
    return AttendanceEventItem(
      id: json['id'] as String,
      eventType: json['event_type'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
      distanceFromOffice: (json['distance_from_office'] as num?)?.toDouble(),
      gpsAccuracy: (json['gps_accuracy'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
    );
  }
}

class AttendanceDetailData {
  const AttendanceDetailData({
    required this.status,
    required this.lateMinutes,
    required this.earlyLeaveMinutes,
    required this.overtimeMinutes,
    required this.events,
  });

  final String status;
  final int lateMinutes;
  final int earlyLeaveMinutes;
  final int overtimeMinutes;
  final List<AttendanceEventItem> events;
}
