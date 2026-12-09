class LeaveTypeItem {
  const LeaveTypeItem({required this.id, required this.name});

  final String id;
  final String name;

  factory LeaveTypeItem.fromJson(Map<String, dynamic> json) {
    return LeaveTypeItem(
      id: json['id'] as String,
      name: json['name'] as String,
    );
  }
}

class LeaveRequestItem {
  const LeaveRequestItem({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
  });

  final String id;
  final String startDate;
  final String endDate;
  final String reason;
  final String status;

  factory LeaveRequestItem.fromJson(Map<String, dynamic> json) {
    return LeaveRequestItem(
      id: json['id'] as String,
      startDate: json['start_date'] as String,
      endDate: json['end_date'] as String,
      reason: json['reason'] as String,
      status: json['status'] as String,
    );
  }
}

class OvertimeRequestItem {
  const OvertimeRequestItem({
    required this.id,
    required this.startAt,
    required this.endAt,
    required this.reason,
    required this.status,
    this.scheduledShiftId,
  });

  final String id;
  final String? scheduledShiftId;
  final DateTime startAt;
  final DateTime endAt;
  final String reason;
  final String status;

  factory OvertimeRequestItem.fromJson(Map<String, dynamic> json) {
    return OvertimeRequestItem(
      id: json['id'] as String,
      scheduledShiftId: json['scheduled_shift_id'] as String?,
      startAt: DateTime.parse(json['start_at'] as String),
      endAt: DateTime.parse(json['end_at'] as String),
      reason: json['reason'] as String,
      status: json['status'] as String,
    );
  }
}
