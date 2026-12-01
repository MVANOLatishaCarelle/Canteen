import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/consumption.dart';
import '../../models/employee.dart';
import '../../models/employee_identification.dart';
import '../../models/order.dart';
import '../../models/user.dart';
import '../../widgets/card_container.dart';
import '../../widgets/record_consumption_sheet.dart';
import '../../widgets/status_pill.dart';

/// Fiche d'un employé, en lecture seule pour le Meal Manager : statut,
/// commandes récentes, consommation du jour, et l'action d'enregistrer une
/// nouvelle consommation directement depuis ici (l'employé est déjà connu,
/// pas besoin de ré-identifier).
class EmployeeDetailScreen extends StatefulWidget {
  const EmployeeDetailScreen({super.key, required this.employeeId});

  final String employeeId;

  @override
  State<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends State<EmployeeDetailScreen> {
  late final ApiServices _services;

  Employee? _employee;
  bool _loading = true;
  String? _error;

  bool _loadingConsumptions = true;
  List<Consumption> _consumptionsToday = [];

  bool _loadingOrders = true;
  List<Order>? _orders;
  String? _ordersNote;

  @override
  void initState() {
    super.initState();
    _services = context.read<ApiServices>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final employee = await _services.employees.get(widget.employeeId);
      setState(() {
        _employee = employee;
        _loading = false;
      });

      unawaited(_loadConsumptionsToday());
      unawaited(_loadLinkedOrders(employee));
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadConsumptionsToday() async {
    setState(() => _loadingConsumptions = true);

    final today = dateOnly(DateTime.now());

    try {
      final items = await _services.consumptions.list(
        employeeId: widget.employeeId,
        dateFrom: today,
        dateTo: today,
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _consumptionsToday = items;
        _loadingConsumptions = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingConsumptions = false);
    }
  }

  /// Un employé (fiche cantine) et un compte de connexion (celui qui passe
  /// des commandes) sont deux entités distinctes côté API, non reliées par
  /// une clé étrangère — seul l'email permet de les rapprocher, au mieux.
  Future<void> _loadLinkedOrders(Employee employee) async {
    setState(() => _loadingOrders = true);

    if (employee.email == null || employee.email!.trim().isEmpty) {
      setState(() {
        _loadingOrders = false;
        _ordersNote =
            'Aucun email enregistré pour retrouver un compte de connexion associé.';
      });
      return;
    }

    try {
      final users = await _services.users.search(employee.email!);
      final targetEmail = employee.email!.toLowerCase();

      AppUser? match;
      for (final user in users) {
        if (user.email.toLowerCase() == targetEmail) {
          match = user;
          break;
        }
      }

      if (match == null) {
        if (!mounted) return;
        setState(() {
          _loadingOrders = false;
          _ordersNote = 'Aucun compte de connexion associé à cet email.';
        });
        return;
      }

      final orders = await _services.orders.list(userId: match.id, limit: 20);
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loadingOrders = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingOrders = false;
        _ordersNote = 'Impossible de charger les commandes.';
      });
    }
  }

  void _recordConsumption() {
    final employee = _employee;
    if (employee == null) return;

    showRecordConsumptionSheet(
      context,
      services: _services,
      presetEmployee: EmployeeIdentification.byId(employee),
      onRecorded: _loadConsumptionsToday,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fiche employé')),
      body: _buildBody(),
      bottomNavigationBar: _employee == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ElevatedButton.icon(
                  onPressed: _recordConsumption,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Enregistrer une consommation'),
                ),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final employee = _employee!;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(employee.fullName,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color:
                      employee.isActive ? AppColors.leaf50 : AppColors.ink100,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  employee.isActive ? 'Actif' : 'Inactif',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: employee.isActive
                        ? AppColors.leaf700
                        : AppColors.ink500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(employee.employeeCode,
              style: const TextStyle(color: AppColors.ink500, fontSize: 13)),
          const SizedBox(height: 16),
          CardContainer(
            child: Column(
              children: [
                _InfoRow(
                    icon: Icons.apartment_outlined,
                    label: 'Département',
                    value: employee.department),
                const Divider(height: 1),
                _InfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Téléphone',
                    value: employee.phone),
                const Divider(height: 1),
                _InfoRow(
                    icon: Icons.mail_outline,
                    label: 'Email',
                    value: employee.email),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('Consommation du jour',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_loadingConsumptions)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_consumptionsToday.isEmpty)
            const _EmptyCard(
                message: "Rien d'enregistré aujourd'hui pour cet employé.")
          else
            CardContainer(
              child: Column(
                children: [
                  for (var i = 0; i < _consumptionsToday.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(_consumptionsToday[i].label),
                      subtitle:
                          Text(_consumptionsToday[i].budgetCategory.label),
                      trailing: Text(
                        formatAmount(_consumptionsToday[i].amount),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 24),
          const Text('Commandes récentes',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_loadingOrders)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_orders == null || _orders!.isEmpty)
            _EmptyCard(message: _ordersNote ?? 'Aucune commande récente.')
          else
            CardContainer(
              child: Column(
                children: [
                  for (var i = 0; i < _orders!.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(
                          '${_orders![i].orderType.label} · ${formatFullDate(_orders![i].serviceDate)}'),
                      subtitle: Text('Quantité : ${_orders![i].quantity}'),
                      trailing: StatusPill.order(_orders![i].status),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.ink500, size: 20),
      title: Text(label,
          style: const TextStyle(fontSize: 12.5, color: AppColors.ink500)),
      subtitle: Text(
        value == null || value!.trim().isEmpty ? 'Non renseigné' : value!,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: value == null || value!.trim().isEmpty
              ? AppColors.ink400
              : AppColors.ink900,
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.ink500)),
    );
  }
}
