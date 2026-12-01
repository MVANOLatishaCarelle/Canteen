import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/theme.dart';
import '../../models/employee.dart';
import '../../providers/auth_provider.dart';
import '../../providers/employee_profile_provider.dart';
import '../../widgets/card_container.dart';

/// Profil de l'employé : informations personnelles (issues de sa fiche
/// employé), compte de connexion, et paramètres (déconnexion, et un
/// emplacement pour le changement de mot de passe, pas encore supporté
/// par l'API).
class EmployeeProfileScreen extends StatefulWidget {
  const EmployeeProfileScreen({super.key});

  @override
  State<EmployeeProfileScreen> createState() => _EmployeeProfileScreenState();
}

class _EmployeeProfileScreenState extends State<EmployeeProfileScreen> {
  late final EmployeeProfileProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeProfileProvider(context.read<ApiServices>());
    _provider.load();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Se déconnecter',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        appBar: AppBar(title: const Text('Mon profil')),
        body: Consumer<EmployeeProfileProvider>(
          builder: (context, provider, _) {
            return RefreshIndicator(
              onRefresh: provider.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _Header(
                      employee: provider.employee,
                      fallbackEmail: user?.email ?? ''),
                  const SizedBox(height: 20),
                  if (provider.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (provider.error != null)
                    _InfoCard(message: provider.error!)
                  else if (provider.employee != null) ...[
                    const _SectionTitle('Informations personnelles'),
                    _InfoGroup(rows: [
                      _Row(
                          label: 'Nom complet',
                          value: provider.employee!.fullName),
                      _Row(
                          label: 'Matricule',
                          value: provider.employee!.employeeCode),
                      _Row(
                          label: 'Département',
                          value: provider.employee!.department),
                      _Row(label: 'Téléphone', value: provider.employee!.phone),
                      _Row(label: 'Email', value: provider.employee!.email),
                    ]),
                  ],
                  const SizedBox(height: 20),
                  const _SectionTitle('Compte'),
                  _InfoGroup(rows: [
                    _Row(label: 'Email de connexion', value: user?.email),
                    _Row(label: 'Rôle', value: user?.role.label),
                    _Row(
                        label: 'Statut',
                        value:
                            (user?.isActive ?? true) ? 'Actif' : 'Désactivé'),
                  ]),
                  const SizedBox(height: 20),
                  const _SectionTitle('Paramètres'),
                  CardContainer(
                    child: Column(
                      children: [
                        const ListTile(
                          leading:
                              Icon(Icons.lock_outline, color: AppColors.ink400),
                          title: Text('Modifier le mot de passe'),
                          subtitle: Text('Bientôt disponible'),
                          enabled: false,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading:
                              const Icon(Icons.logout, color: AppColors.danger),
                          title: const Text('Se déconnecter',
                              style: TextStyle(color: AppColors.danger)),
                          onTap: _confirmLogout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.employee, required this.fallbackEmail});

  final Employee? employee;
  final String fallbackEmail;

  String get _initials {
    final e = employee;
    if (e != null && e.firstName.isNotEmpty && e.lastName.isNotEmpty) {
      return '${e.firstName[0]}${e.lastName[0]}'.toUpperCase();
    }
    return fallbackEmail.isNotEmpty
        ? fallbackEmail.substring(0, 2).toUpperCase()
        : '?';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: AppColors.ember100,
          foregroundColor: AppColors.ember700,
          child: Text(_initials,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                employee?.fullName ?? fallbackEmail,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              if (employee != null)
                Text(employee!.employeeCode,
                    style:
                        const TextStyle(color: AppColors.ink500, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
    );
  }
}

class _Row {
  const _Row({required this.label, required this.value});

  final String label;
  final String? value;
}

class _InfoGroup extends StatelessWidget {
  const _InfoGroup({required this.rows});

  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    return CardContainer(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              title: Text(rows[i].label,
                  style:
                      const TextStyle(fontSize: 12.5, color: AppColors.ink500)),
              subtitle: Text(
                rows[i].value == null || rows[i].value!.trim().isEmpty
                    ? 'Non renseigné'
                    : rows[i].value!,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: rows[i].value == null || rows[i].value!.trim().isEmpty
                      ? AppColors.ink400
                      : AppColors.ink900,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return CardContainer(
      padding: const EdgeInsets.all(16),
      child: Text(message, style: const TextStyle(color: AppColors.ink500)),
    );
  }
}
