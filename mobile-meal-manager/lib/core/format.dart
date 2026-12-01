import 'package:intl/intl.dart';

final NumberFormat _numberFormat = NumberFormat.decimalPattern('fr_FR');
final DateFormat _longDate = DateFormat('EEEE d MMMM', 'fr_FR');
final DateFormat _shortDate = DateFormat('dd/MM', 'fr_FR');
final DateFormat _fullDate = DateFormat('dd/MM/yyyy', 'fr_FR');
final DateFormat _dateKey = DateFormat('yyyy-MM-dd');
final DateFormat _time = DateFormat('HH:mm', 'fr_FR');

String formatAmount(num amount, {String currency = 'BIF'}) {
  return '${_numberFormat.format(amount.round())} $currency';
}

String formatNumber(num value) => _numberFormat.format(value);

String formatLongDate(DateTime date) {
  final label = _longDate.format(date);
  return label[0].toUpperCase() + label.substring(1);
}

String formatShortDate(DateTime date) => _shortDate.format(date);

String formatFullDate(DateTime date) => _fullDate.format(date);

/// Heure locale du téléphone (« 07:42 »), y compris pour un horodatage reçu
/// de l'API en UTC ou avec un décalage.
String formatTime(DateTime dateTime) => _time.format(dateTime.toLocal());

final DateFormat _monthLabel = DateFormat('MMMM yyyy', 'fr_FR');

String monthLabel(int year, int month) {
  final label = _monthLabel.format(DateTime(year, month));
  return label[0].toUpperCase() + label.substring(1);
}

/// Sérialise une date au format `yyyy-MM-dd` attendu par l'API (type `date`
/// côté FastAPI), sans composante horaire ni fuseau.
String toApiDate(DateTime date) => _dateKey.format(date);

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
