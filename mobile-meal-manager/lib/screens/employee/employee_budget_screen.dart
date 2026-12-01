import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/api_exception.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/budget_status.dart';
import '../../models/enums.dart';
import '../../providers/employee_budget_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/month_navigator.dart';

/// Le budget de l'employé, mois par mois : utilisé / plafond / restant pour
/// chaque ligne budgétaire, plus le plafond global s'il en a fixé un, avec une
/// alerte à partir de 80 % d'un plafond.
///
/// C'est l'employé qui fixe ses plafonds (pas l'Admin, qui les consulte) :
/// pour le mois en cours et les mois à venir.
///
/// Version complète (Scaffold + AppBar), pour un accès direct depuis
/// l'accueil. Pour l'embarquer sous un `TabBar` (onglet « Finances »), voir
/// [EmployeeBudgetTab].
class EmployeeBudgetScreen extends StatelessWidget {
  const EmployeeBudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mon budget')),
      body: const EmployeeBudgetTab(),
    );
  }
}

/// Le contenu de [EmployeeBudgetScreen], sans Scaffold ni AppBar — pensé
/// pour être embarqué comme onglet d'un `TabBarView`.
class EmployeeBudgetTab extends StatefulWidget {
  const EmployeeBudgetTab({super.key});

  @override
  State<EmployeeBudgetTab> createState() => _EmployeeBudgetTabState();
}

class _EmployeeBudgetTabState extends State<EmployeeBudgetTab> {
  late final EmployeeBudgetProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeBudgetProvider(context.read<ApiServices>());
    _provider.load();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _editLimits(BudgetStatus status) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _BudgetFormSheet(provider: _provider, status: status),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Plafonds de ${monthLabel(status.year, status.month)} enregistrés.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<EmployeeBudgetProvider>(
        builder: (context, provider, _) {
          final status = provider.status;

          return RefreshIndicator(
            onRefresh: provider.load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                MonthNavigator(
                    year: provider.year,
                    month: provider.month,
                    onChanged: provider.setMonth),
                const SizedBox(height: 16),
                if (provider.loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (provider.error != null)
                  _ErrorCard(message: provider.error!, onRetry: provider.load)
                else if (status != null)
                  _BudgetBody(
                    status: status,
                    editable: provider.isEditable,
                    onEdit: () => _editLimits(status),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BudgetBody extends StatelessWidget {
  const _BudgetBody(
      {required this.status, required this.editable, required this.onEdit});

  final BudgetStatus status;
  final bool editable;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final alerts = <BudgetLine>[
      for (final line in status.lines)
        if (line.exceeded || line.isNearLimit) line,
      if (status.globalLine.exceeded || status.globalLine.isNearLimit)
        status.globalLine,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (editable) ...[
          status.hasBudget
              ? OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Modifier mes plafonds'),
                )
              : ElevatedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.tune),
                  label: const Text('Fixer mes plafonds'),
                ),
          const SizedBox(height: 16),
        ],
        if (!status.hasBudget)
          _InfoCard(
            message: editable
                ? "Vous n'avez pas encore fixé de plafond pour ce mois : "
                    "aucune consommation n'est limitée."
                : "Aucun plafond n'avait été fixé pour ce mois.",
          )
        else ...[
          if (!editable) ...[
            const Text(
              'Mois écoulé : ces plafonds ne sont plus modifiables.',
              style: TextStyle(color: AppColors.ink500, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
          ],
          for (final alert in alerts) ...[
            _AlertBanner(line: alert),
            const SizedBox(height: 10),
          ],
          for (final category in BudgetCategory.values) ...[
            _BudgetLineCard(
              title: 'Budget ${category.label.toLowerCase()}',
              line: status.lineFor(category),
            ),
            const SizedBox(height: 12),
          ],
          if (status.globalLine.limit != null)
            _BudgetLineCard(title: 'Budget global', line: status.globalLine),
        ],
      ],
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.line});

  final BudgetLine line;

  @override
  Widget build(BuildContext context) {
    final label = line.category?.label.toLowerCase() ?? 'global';
    final percent = ((line.usageRatio ?? 0) * 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: line.exceeded
            ? AppColors.danger.withValues(alpha: 0.08)
            : AppColors.ember50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: line.exceeded ? AppColors.danger : AppColors.ember200),
      ),
      child: Row(
        children: [
          Icon(
            line.exceeded ? Icons.error_outline : Icons.warning_amber_rounded,
            color: line.exceeded ? AppColors.danger : AppColors.ember600,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              line.exceeded
                  ? 'Plafond $label dépassé ce mois-ci.'
                  : 'Vous avez atteint $percent % de votre plafond $label.',
              style: TextStyle(
                color: line.exceeded ? AppColors.danger : AppColors.ember700,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetLineCard extends StatelessWidget {
  const _BudgetLineCard({required this.title, required this.line});

  final String title;
  final BudgetLine? line;

  @override
  Widget build(BuildContext context) {
    final line = this.line;
    final hasLimit = line != null && line.limit != null;
    final fraction =
        hasLimit ? (line.usageRatio ?? 0).clamp(0.0, 1.0).toDouble() : 0.0;
    final color = line == null
        ? AppColors.ink400
        : line.exceeded
            ? AppColors.danger
            : line.isNearLimit
                ? AppColors.ember500
                : AppColors.leaf600;

    return CardContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 12),
          if (!hasLimit)
            const Text('Aucun plafond défini.',
                style: TextStyle(color: AppColors.ink500, fontSize: 13))
          else ...[
            Row(
              children: [
                _AmountColumn(label: 'Utilisé', amount: line.consumed),
                _AmountColumn(label: 'Plafond', amount: line.limit!),
                _AmountColumn(
                  label: 'Restant',
                  amount: line.remaining ?? 0,
                  color: line.exceeded ? AppColors.danger : AppColors.leaf700,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 8,
                backgroundColor: AppColors.ink100,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AmountColumn extends StatelessWidget {
  const _AmountColumn({required this.label, required this.amount, this.color});

  final String label;
  final double amount;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11.5, color: AppColors.ink500)),
          const SizedBox(height: 2),
          Text(
            formatAmount(amount),
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: color ?? AppColors.ink900),
          ),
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

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

/// Formulaire des plafonds du mois affiché : trois plafonds obligatoires
/// (petit-déjeuner, déjeuner, avocat) et un plafond global facultatif.
class _BudgetFormSheet extends StatefulWidget {
  const _BudgetFormSheet({required this.provider, required this.status});

  final EmployeeBudgetProvider provider;
  final BudgetStatus status;

  @override
  State<_BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends State<_BudgetFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final Map<BudgetCategory, TextEditingController> _controllers;
  late final TextEditingController _globalController;
  bool _submitting = false;
  String? _error;

  static String _initial(double? value) =>
      value == null ? '' : value.toStringAsFixed(0);

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final category in BudgetCategory.values)
        category: TextEditingController(
            text: _initial(widget.status.lineFor(category)?.limit)),
    };
    _globalController =
        TextEditingController(text: _initial(widget.status.globalLine.limit));
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _globalController.dispose();
    super.dispose();
  }

  double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  String? _validateRequired(String? value) {
    final amount = _parse(value ?? '');
    if (amount == null) return 'Indiquez un montant.';
    if (amount < 0) return 'Le montant ne peut pas être négatif.';
    return null;
  }

  String? _validateOptional(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    return _validateRequired(value);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await widget.provider.saveLimits(
        breakfastLimit: _parse(_controllers[BudgetCategory.breakfast]!.text)!,
        lunchLimit: _parse(_controllers[BudgetCategory.lunch]!.text)!,
        avocadoLimit: _parse(_controllers[BudgetCategory.avocado]!.text)!,
        globalLimit: _parse(_globalController.text),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  Widget _amountField({
    required String label,
    required TextEditingController controller,
    required FormFieldValidator<String> validator,
    String? helper,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          suffixText: kCurrency,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Form(
          key: _formKey,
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
                      borderRadius: BorderRadius.circular(999)),
                ),
              ),
              Text(
                'Mes plafonds — ${monthLabel(widget.status.year, widget.status.month)}',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Une consommation qui dépasserait un plafond sera refusée au comptoir.',
                style: TextStyle(color: AppColors.ink500, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              for (final category in BudgetCategory.values)
                _amountField(
                  label: 'Plafond ${category.label.toLowerCase()}',
                  controller: _controllers[category]!,
                  validator: _validateRequired,
                ),
              _amountField(
                label: 'Plafond global (facultatif)',
                controller: _globalController,
                validator: _validateOptional,
                helper:
                    "S'ajoute aux trois autres ; laissez vide pour ne pas en fixer.",
              ),
              if (_error != null) ...[
                Text(_error!,
                    style:
                        const TextStyle(color: AppColors.danger, fontSize: 13)),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 4),
              ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: Colors.white),
                      )
                    : const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
