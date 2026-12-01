/// Miroir de `EmployeeResponse` (app.schemas.employee).
class Employee {
  Employee({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.employeeCode,
    required this.isActive,
    this.department,
    this.phone,
    this.email,
  });

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: json['id'] as String,
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
      employeeCode: json['employee_code'] as String,
      department: json['department'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      isActive: json['is_active'] as bool,
    );
  }

  final String id;
  final String firstName;
  final String lastName;
  final String employeeCode;
  final String? department;
  final String? phone;
  final String? email;
  final bool isActive;

  String get fullName => '$firstName $lastName';
}
