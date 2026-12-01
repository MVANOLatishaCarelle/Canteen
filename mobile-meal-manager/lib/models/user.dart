import 'enums.dart';

/// Miroir de `UserResponse` (app.schemas.auth).
class AppUser {
  AppUser({
    required this.id,
    required this.email,
    required this.role,
    required this.isActive,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      email: json['email'] as String,
      role: UserRole.fromApi(json['role'] as String),
      isActive: json['is_active'] as bool,
    );
  }

  final String id;
  final String email;
  final UserRole role;
  final bool isActive;

  /// Le Meal Manager pilote aussi les écrans réservés à ce rôle côté API :
  /// l'ADMIN y a également accès (voir `require_meal_manager` côté backend).
  bool get canManageMeals =>
      role == UserRole.mealManager || role == UserRole.admin;
}
