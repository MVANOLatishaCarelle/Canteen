import 'dart:async';

import 'package:flutter/material.dart';

import '../api/employee_api.dart';
import '../core/api_exception.dart';
import '../core/theme.dart';
import '../models/employee.dart';

/// Ouvre une feuille de recherche d'employé (nom, matricule, département ou
/// email) et retourne l'employé choisi, ou `null` si l'utilisateur annule.
Future<Employee?> showEmployeePicker(
    BuildContext context, EmployeeApi employeeApi) {
  return showModalBottomSheet<Employee>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _EmployeePickerSheet(employeeApi: employeeApi),
  );
}

class _EmployeePickerSheet extends StatefulWidget {
  const _EmployeePickerSheet({required this.employeeApi});

  final EmployeeApi employeeApi;

  @override
  State<_EmployeePickerSheet> createState() => _EmployeePickerSheetState();
}

class _EmployeePickerSheetState extends State<_EmployeePickerSheet> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Employee> _results = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await widget.employeeApi.list(
        search: query.trim().isEmpty ? null : query.trim(),
        isActive: true,
        limit: 30,
      );

      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.ink200,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Choisir un employé',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: _onChanged,
                decoration: const InputDecoration(
                  hintText: 'Nom, matricule, département…',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildBody()),
          ],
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
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }

    if (_results.isEmpty) {
      return const Center(
        child: Text('Aucun employé trouvé.',
            style: TextStyle(color: AppColors.ink500)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final employee = _results[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: AppColors.ember100,
            foregroundColor: AppColors.ember700,
            child: Text(employee.firstName.isNotEmpty
                ? employee.firstName[0].toUpperCase()
                : '?'),
          ),
          title: Text(employee.fullName),
          subtitle: Text([
            employee.employeeCode,
            if (employee.department != null) employee.department!
          ].join(' · ')),
          onTap: () => Navigator.of(context).pop(employee),
        );
      },
    );
  }
}
