import 'employee.dart';

/// Résultat d'une identification au comptoir — par empreinte ou par
/// recherche manuelle. L'API `ConsumptionCreateRequest` n'accepte que l'un
/// des deux identifiants (jamais les deux), donc on les garde distincts ici
/// plutôt que de résoudre tout de suite vers un simple `employeeId` : passer
/// le code d'empreinte brut à l'enregistrement conserve la traçabilité
/// (`identified_by_fingerprint`) jusque côté API.
class EmployeeIdentification {
  EmployeeIdentification.byId(this.employee)
      : employeeId = employee.id,
        fingerprintCode = null;

  EmployeeIdentification.byFingerprint(this.employee, String code)
      : employeeId = null,
        fingerprintCode = code;

  final Employee employee;
  final String? employeeId;
  final String? fingerprintCode;
}
