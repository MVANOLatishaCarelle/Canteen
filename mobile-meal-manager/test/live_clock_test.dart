import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:meal_manager/widgets/live_clock.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  heroTests();

  testWidgets("Affiche l'heure et la date, puis passe à la minute suivante",
      (tester) async {
    var now = DateTime(2026, 11, 23, 14, 35, 20);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(actions: [LiveClock(now: () => now)]),
        ),
      ),
    );

    expect(find.text('14:35'), findsOneWidget);
    expect(find.text('lun. 23 nov.'), findsOneWidget);

    // 40 s plus tard, on a franchi la minute : l'horloge doit suivre.
    now = DateTime(2026, 11, 23, 14, 36, 0);
    await tester.pump(const Duration(seconds: 40));

    expect(find.text('14:36'), findsOneWidget);
    expect(find.text('14:35'), findsNothing);
  });

  testWidgets('Passe au lendemain à minuit', (tester) async {
    var now = DateTime(2026, 11, 23, 23, 59, 30);

    await tester.pumpWidget(MaterialApp(home: LiveClock(now: () => now)));
    expect(find.text('23:59'), findsOneWidget);

    now = DateTime(2026, 11, 24, 0, 0, 0);
    await tester.pump(const Duration(seconds: 30));

    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('mar. 24 nov.'), findsOneWidget);
  });
}

void heroTests() {
  group('Horloge de l\'accueil (ClockHero)', () {
    test('Le moment de la journée suit l\'heure', () {
      expect(ClockPeriod.forHour(4), ClockPeriod.night);
      expect(ClockPeriod.forHour(5), ClockPeriod.morning);
      expect(ClockPeriod.forHour(11), ClockPeriod.morning);
      expect(ClockPeriod.forHour(12), ClockPeriod.afternoon);
      expect(ClockPeriod.forHour(17), ClockPeriod.afternoon);
      expect(ClockPeriod.forHour(18), ClockPeriod.evening);
      expect(ClockPeriod.forHour(20), ClockPeriod.evening);
      expect(ClockPeriod.forHour(21), ClockPeriod.night);
      expect(ClockPeriod.forHour(0), ClockPeriod.night);
    });

    testWidgets('Affiche le moment, l\'heure et la date en toutes lettres',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ClockHero(now: () => DateTime(2026, 11, 23, 16, 46, 10)),
        ),
      ));

      expect(find.text('APRÈS-MIDI'), findsOneWidget);
      expect(find.text('16:46'), findsOneWidget);
      expect(find.text('Lundi 23 novembre'), findsOneWidget);
    });

    testWidgets('Change de couleurs et de libellé à la tombée de la nuit',
        (tester) async {
      var now = DateTime(2026, 11, 23, 20, 59, 30);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ClockHero(now: () => now)),
      ));
      expect(find.text('SOIRÉE'), findsOneWidget);

      now = DateTime(2026, 11, 23, 21, 0, 0);
      await tester.pump(const Duration(seconds: 30));

      expect(find.text('NUIT'), findsOneWidget);
      expect(find.text('21:00'), findsOneWidget);
    });
  });
}
