import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/debt.dart';
import '../../models/enums.dart';
import '../../providers/employee_deduction_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/month_navigator.dart';

/// Dette et déduction salariale de l'employé : consommation du jour,
/// répartition du mois par ligne budgétaire, montant prévu pour la
/// déduction, et un historique navigable mois par mois.
class EmployeeDeductionTab extends StatefulWidget {
  const EmployeeDeductionTab({super.key});

  @override
  State<EmployeeDeductionTab> createState() => _EmployeeDeductionTabState();
}

class _EmployeeDeductionTabState extends State<EmployeeDeductionTab> {
  late final EmployeeDeductionProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeDeductionProvider(context.read<ApiServices>());
    _provider.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<EmployeeDeductionProvider>(
        builder: (context, provider, _) {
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
                else if (provider.monthly != null)
                  _DeductionBody(
                    monthly: provider.monthly!,
                    todayAmount: provider.todayAmount,
                    isCurrentMonth: provider.isCurrentMonth,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DeductionBody extends StatelessWidget {
  const _DeductionBody(
      {required this.monthly,
      required this.todayAmount,
      required this.isCurrentMonth});

  final MonthlyDebt monthly;
  final double? todayAmount;
  final bool isCurrentMonth;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isCurrentMonth && todayAmount != null) ...[
          _StatCard(
              label: "Consommation d'aujourd'hui",
              value: formatAmount(todayAmount!, currency: monthly.currency)),
          const SizedBox(height: 12),
        ],
        CardContainer(
          borderRadius: 16,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(monthLabel(monthly.year, monthly.month),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 12),
              for (final category in BudgetCategory.values) ...[
                _DeductionLineRow(
                    label: category.label,
                    line: monthly.lineFor(category),
                    currency: monthly.currency),
                const SizedBox(height: 8),
              ],
              const Divider(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text('Total',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                  Text(
                    formatAmount(monthly.total, currency: monthly.currency),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.ember500,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Déduction prévue',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13)),
              const SizedBox(height: 4),
              Text(
                formatAmount(monthly.total, currency: monthly.currency),
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 22),
              ),
              if (monthly.globalLimit != null) ...[
                const SizedBox(height: 6),
                Text(
                  monthly.overGlobalLimit
                      ? 'Dépasse le plafond global (${formatAmount(monthly.globalLimit!, currency: monthly.currency)}).'
                      : 'Plafond global : ${formatAmount(monthly.globalLimit!, currency: monthly.currency)}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DeductionLineRow extends StatelessWidget {
  const _DeductionLineRow(
      {required this.label, required this.line, required this.currency});

  final String label;
  final DebtLine? line;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final line = this.line;

    return Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: AppColors.ink700)),
        ),
        if (line != null && line.overLimit) ...[
          const Icon(Icons.warning_amber_rounded,
              size: 14, color: AppColors.danger),
          const SizedBox(width: 4),
        ],
        Text(
          formatAmount(line?.amount ?? 0, currency: currency),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: line != null && line.overLimit
                ? AppColors.danger
                : AppColors.ink900,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return CardContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13.5)),
          ),
          Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: AppColors.ember600)),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return CardContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(20),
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
