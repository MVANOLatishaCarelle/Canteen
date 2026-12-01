import 'package:flutter/material.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/theme.dart';
import '../models/employee_identification.dart';
import 'employee_picker.dart';

/// Identifie un employé au comptoir, par empreinte (un lecteur qui « tape »
/// le code lu dans le champ, comme le font la plupart des lecteurs USB) ou,
/// en secours si le lecteur est indisponible, par recherche manuelle.
///
/// Flux : Employé arrive → Empreinte (ou recherche) → Identification.
Future<EmployeeIdentification?> showIdentifyEmployeeSheet(
  BuildContext context, {
  required ApiServices services,
}) {
  return showModalBottomSheet<EmployeeIdentification>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _IdentifyEmployeeSheet(services: services),
  );
}

class _IdentifyEmployeeSheet extends StatefulWidget {
  const _IdentifyEmployeeSheet({required this.services});

  final ApiServices services;

  @override
  State<_IdentifyEmployeeSheet> createState() => _IdentifyEmployeeSheetState();
}

class _IdentifyEmployeeSheetState extends State<_IdentifyEmployeeSheet> {
  final _codeController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _identifyByFingerprint() async {
    final code = _codeController.text.trim();

    if (code.isEmpty) {
      setState(() => _error = "Scannez ou saisissez le code de l'empreinte.");
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final employee = await widget.services.identifications.identify(code);
      if (!mounted) return;
      Navigator.of(context)
          .pop(EmployeeIdentification.byFingerprint(employee, code));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  Future<void> _searchManually() async {
    final employee =
        await showEmployeePicker(context, widget.services.employees);
    if (employee != null && mounted) {
      Navigator.of(context).pop(EmployeeIdentification.byId(employee));
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppColors.ink200,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const Text('Identifier un employé',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              "Passez l'empreinte sur le lecteur, ou identifiez manuellement en cas de panne.",
              style: TextStyle(color: AppColors.ink500, fontSize: 12.5),
            ),
            const SizedBox(height: 20),
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: AppColors.ember100,
                  borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.fingerprint,
                  color: AppColors.ember600, size: 30),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _codeController,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _identifyByFingerprint(),
              decoration: const InputDecoration(
                labelText: 'Code lu par le lecteur',
                hintText: 'Le lecteur le saisit automatiquement ici',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  style:
                      const TextStyle(color: AppColors.danger, fontSize: 13)),
            ],
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _submitting ? null : _identifyByFingerprint,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white),
                    )
                  : const Text('Identifier'),
            ),
            const SizedBox(height: 20),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('ou',
                      style: TextStyle(color: AppColors.ink400, fontSize: 12)),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _submitting ? null : _searchManually,
              icon: const Icon(Icons.search),
              label: const Text('Rechercher un employé manuellement'),
            ),
          ],
        ),
      ),
    );
  }
}
