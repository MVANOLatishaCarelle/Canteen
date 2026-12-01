import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/theme.dart';
import '../../models/employee.dart';
import '../../providers/employees_provider.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/identify_employee_sheet.dart';
import 'employee_detail_screen.dart';
import '../../widgets/live_clock.dart';

/// Onglet « Employés » : recherche en lecture seule (statut, coordonnées),
/// plus un accès rapide à l'identification par empreinte pour retrouver
/// quelqu'un au comptoir sans connaître son nom.
class EmployeesListScreen extends StatefulWidget {
  const EmployeesListScreen({super.key});

  @override
  State<EmployeesListScreen> createState() => _EmployeesListScreenState();
}

class _EmployeesListScreenState extends State<EmployeesListScreen> {
  late final EmployeesProvider _provider;
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _provider = EmployeesProvider(context.read<ApiServices>());
    _provider.load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
        const Duration(milliseconds: 350), () => _provider.setQuery(value));
  }

  Future<void> _identify() async {
    final services = context.read<ApiServices>();
    final identification =
        await showIdentifyEmployeeSheet(context, services: services);

    if (identification != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
            builder: (_) =>
                EmployeeDetailScreen(employeeId: identification.employee.id)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Employés'),
          actions: [
            const LiveClock(),
            IconButton(
              icon: const Icon(Icons.fingerprint),
              tooltip: 'Identifier un employé',
              onPressed: _identify,
            ),
          ],
        ),
        body: Consumer<EmployeesProvider>(
          builder: (context, provider, _) {
            return RefreshIndicator(
              onRefresh: provider.load,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: const InputDecoration(
                        hintText: 'Nom, matricule, département, email…',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _FilterChip(
                            label: 'Tous',
                            value: EmployeesFilter.all,
                            current: provider.filter),
                        const SizedBox(width: 8),
                        _FilterChip(
                            label: 'Actifs',
                            value: EmployeesFilter.active,
                            current: provider.filter),
                        const SizedBox(width: 8),
                        _FilterChip(
                            label: 'Inactifs',
                            value: EmployeesFilter.inactive,
                            current: provider.filter),
                      ],
                    ),
                  ),
                  Expanded(
                    child: AsyncStateView(
                      loading: provider.loading,
                      error: provider.error,
                      onRetry: provider.load,
                      isEmpty: provider.employees.isEmpty,
                      emptyMessage:
                          'Aucun employé ne correspond à cette recherche.',
                      emptyIcon: Icons.people_outline,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                        itemCount: provider.employees.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) =>
                            _EmployeeTile(employee: provider.employees[index]),
                      ),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip(
      {required this.label, required this.value, required this.current});

  final String label;
  final EmployeesFilter value;
  final EmployeesFilter current;

  @override
  Widget build(BuildContext context) {
    final selected = value == current;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => context.read<EmployeesProvider>().setFilter(value),
      selectedColor: AppColors.ember100,
      labelStyle: TextStyle(
        color: selected ? AppColors.ember700 : AppColors.ink600,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: AppColors.ink100,
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => EmployeeDetailScreen(employeeId: employee.id)),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.ink200),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor:
                  employee.isActive ? AppColors.leaf100 : AppColors.ink100,
              foregroundColor:
                  employee.isActive ? AppColors.leaf700 : AppColors.ink500,
              child: Text(employee.firstName.isNotEmpty
                  ? employee.firstName[0].toUpperCase()
                  : '?'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(employee.fullName,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      employee.employeeCode,
                      if (employee.department != null) employee.department!
                    ].join(' · '),
                    style: const TextStyle(
                        color: AppColors.ink500, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: employee.isActive ? AppColors.leaf50 : AppColors.ink100,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                employee.isActive ? 'Actif' : 'Inactif',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color:
                      employee.isActive ? AppColors.leaf700 : AppColors.ink500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
