class EmployeeProfile {
  const EmployeeProfile({
    required this.id,
    required this.companyId,
    required this.employeeCode,
    required this.fullName,
    required this.email,
    required this.role,
    required this.isActive,
    required this.annualLeaveQuota,
    this.departmentId,
    this.departmentName,
    this.companyName,
    this.companyTimezone,
  });

  final String id;
  final String companyId;
  final String? departmentId;
  final String employeeCode;
  final String fullName;
  final String email;
  final String role;
  final bool isActive;
  final int annualLeaveQuota;
  final String? departmentName;
  final String? companyName;
  final String? companyTimezone;

  factory EmployeeProfile.fromJson(Map<String, dynamic> json) {
    return EmployeeProfile(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      departmentId: json['department_id'] as String?,
      employeeCode: json['employee_code'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      role: json['role'] as String,
      isActive: json['is_active'] as bool? ?? true,
      annualLeaveQuota: json['annual_leave_quota'] as int? ?? 12,
      departmentName: json['department_name'] as String?,
      companyName: json['company_name'] as String?,
      companyTimezone: json['company_timezone'] as String?,
    );
  }
}
