import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/format.dart';
import '../core/theme.dart';

/// Fournit l'heure courante à [builder], mise à jour pile au changement de
/// minute et immédiatement au retour de l'app au premier plan (le minuteur
/// est suspendu quand elle est en arrière-plan). Base commune des horloges.
class MinuteClock extends StatefulWidget {
  const MinuteClock({super.key, required this.builder, this.now});

  final Widget Function(BuildContext context, DateTime time) builder;

  /// Source de l'heure ; l'horloge du téléphone par défaut (à remplacer
  /// dans les tests).
  final DateTime Function()? now;

  @override
  State<MinuteClock> createState() => _MinuteClockState();
}

class _MinuteClockState extends State<MinuteClock> with WidgetsBindingObserver {
  late DateTime _current;
  Timer? _timer;

  DateTime _read() => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _current = _read();
    _scheduleNextMinute();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() => _current = _read());
    _scheduleNextMinute();
  }

  /// Un seul réveil par minute, calé sur la seconde 0.
  void _scheduleNextMinute() {
    _timer?.cancel();
    final now = _read();
    final untilNextMinute = Duration(
      seconds: 60 - now.second,
      milliseconds: -now.millisecond,
    );
    _timer = Timer(untilNextMinute, _refresh);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _current);
}

final _timeFormat = DateFormat('HH:mm', 'fr_FR');
final _spokenDateFormat = DateFormat('EEEE d MMMM', 'fr_FR');

/// « Il est 14 h 35, lundi 23 novembre » pour les lecteurs d'écran.
String _spokenTime(DateTime time) =>
    'Il est ${_timeFormat.format(time).replaceFirst(':', ' h ')}, '
    '${_spokenDateFormat.format(time)}';

/// Heure et date du jour, pour la barre de titre : « 14:35 » et, dessous,
/// « lun. 23 nov. ».
class LiveClock extends StatelessWidget {
  const LiveClock({super.key, this.now});

  final DateTime Function()? now;

  static final _date = DateFormat('EEE d MMM', 'fr_FR');

  @override
  Widget build(BuildContext context) {
    return MinuteClock(
      now: now,
      builder: (context, time) => Semantics(
        label: _spokenTime(time),
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _timeFormat.format(time),
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                _date.format(time),
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Moment de la journée : il nuance discrètement [ClockHero] (un fond à peine
/// teinté, un libellé et une icône colorés), sans changer la lisibilité — le
/// texte reste sombre à toute heure.
enum ClockPeriod {
  morning,
  afternoon,
  evening,
  night;

  static ClockPeriod forHour(int hour) {
    if (hour >= 5 && hour < 12) return ClockPeriod.morning;
    if (hour >= 12 && hour < 18) return ClockPeriod.afternoon;
    if (hour >= 18 && hour < 21) return ClockPeriod.evening;
    return ClockPeriod.night;
  }

  String get label => switch (this) {
        ClockPeriod.morning => 'Matin',
        ClockPeriod.afternoon => 'Après-midi',
        ClockPeriod.evening => 'Soirée',
        ClockPeriod.night => 'Nuit',
      };

  /// Fond : une simple teinte, proche de celui des autres cartes.
  Color get background => switch (this) {
        ClockPeriod.morning => AppColors.ember50,
        ClockPeriod.afternoon => AppColors.ember50,
        ClockPeriod.evening => AppColors.ember100.withValues(alpha: 0.55),
        ClockPeriod.night => AppColors.ink100,
      };

  /// Libellé et icône ; au moins 4,5:1 de contraste sur le fond.
  Color get accentColor => switch (this) {
        ClockPeriod.morning => AppColors.ember600,
        ClockPeriod.afternoon => AppColors.ember700,
        ClockPeriod.evening => AppColors.ember700,
        ClockPeriod.night => AppColors.ink600,
      };
}

/// Grande horloge : l'heure en gros, la date en dessous, sur un fond très
/// léger qui se teinte selon le moment de la journée.
class ClockHero extends StatelessWidget {
  const ClockHero({super.key, this.now});

  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    return MinuteClock(
      now: now,
      builder: (context, time) {
        final period = ClockPeriod.forHour(time.hour);

        return Semantics(
          label: _spokenTime(time),
          excludeSemantics: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            decoration: BoxDecoration(
              color: period.background,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: period.accentColor.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        period.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800,
                          color: period.accentColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _timeFormat.format(time),
                        style: const TextStyle(
                          fontSize: 52,
                          height: 1.05,
                          letterSpacing: -1.2,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatLongDate(time),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.ink600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
