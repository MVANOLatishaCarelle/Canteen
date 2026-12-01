import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import 'day_orders_widgets.dart';
import 'month_navigator.dart';

enum PeriodMode { day, week, month }

/// Une période consultée : un jour, une semaine (du lundi au dimanche) ou un
/// mois, repéré par une date qui s'y trouve.
class Period {
  Period(this.mode, DateTime anchor) : anchor = dateOnly(anchor);

  factory Period.today() => Period(PeriodMode.day, DateTime.now());

  final PeriodMode mode;
  final DateTime anchor;

  DateTime get from {
    switch (mode) {
      case PeriodMode.day:
        return anchor;
      case PeriodMode.week:
        return DateTime(
            anchor.year, anchor.month, anchor.day - (anchor.weekday - 1));
      case PeriodMode.month:
        return DateTime(anchor.year, anchor.month);
    }
  }

  DateTime get to {
    switch (mode) {
      case PeriodMode.day:
        return anchor;
      case PeriodMode.week:
        return DateTime(from.year, from.month, from.day + 6);
      case PeriodMode.month:
        return DateTime(anchor.year, anchor.month + 1, 0);
    }
  }
}

/// « Jour / Semaine / Mois », puis le choix du jour ou du mois voulu.
class PeriodFilter extends StatelessWidget {
  const PeriodFilter(
      {super.key, required this.period, required this.onChanged});

  final Period period;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<PeriodMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: PeriodMode.day, label: Text('Jour')),
            ButtonSegment(value: PeriodMode.week, label: Text('Semaine')),
            ButtonSegment(value: PeriodMode.month, label: Text('Mois')),
          ],
          selected: {period.mode},
          // Changer de vue repart de la date du jour.
          onSelectionChanged: (selection) =>
              onChanged(Period(selection.first, DateTime.now())),
        ),
        const SizedBox(height: 10),
        switch (period.mode) {
          PeriodMode.day => DateNavigator(
              date: period.anchor,
              onDateChanged: (date) => onChanged(Period(PeriodMode.day, date)),
            ),
          PeriodMode.week => Text(
              'Du ${formatFullDate(period.from)} au ${formatFullDate(period.to)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.ink700, fontWeight: FontWeight.w600),
            ),
          PeriodMode.month => MonthNavigator(
              year: period.anchor.year,
              month: period.anchor.month,
              onChanged: (year, month) =>
                  onChanged(Period(PeriodMode.month, DateTime(year, month))),
            ),
        },
      ],
    );
  }
}
