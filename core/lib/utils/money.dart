/// Money/measurement formatters shared by every Rebelo app/module.
///
/// # Ownership rule
/// **Core is the only home.** Never copy `formatMoney`/`formatMmSs`/… into an
/// app or module — import from `package:core/core.dart`.
///
/// # Millimes convention
/// All Rebelo API money amounts (catalog products, modifiers, cart lines,
/// orders, fares, wallet) are stored in **millimes** (÷1000 = major).
/// [formatMoney] divides by 1000 to display major units. [formatMillimes]
/// returns the bare converted decimal string.
library;

import 'package:localization/localization.dart';

String formatMillimes(num? value) => ((value ?? 0) / 1000).toStringAsFixed(3);

/// Formats an amount in **millimes** (÷1000 → major).
String formatMoney(num? value, {String? currency}) =>
    '${formatMillimes(value)} ${currency ?? 'TND'}';

/// Formats an order amount only when both the integer amount and currency are
/// known. TND amounts are millimes; PTS amounts are whole points.
String formatOrderMoney(num? value, {required String? currency}) {
  if (value == null || currency == null || currency.trim().isEmpty) {
    return 'price_unavailable'.i18n();
  }
  final code = currency.toUpperCase();
  if (code == 'TND') return '${(value / 1000).toStringAsFixed(3)} TND';
  if (code == 'PTS') return '${value.toStringAsFixed(0)} PTS';
  return 'price_unavailable'.i18n();
}

String formatKilos(int? grams) {
  if (grams == null) return '-';
  return grams >= 1000 ? '${(grams / 1000).toStringAsFixed(2)} kg' : '$grams g';
}

String formatCentimeters(int? mm) {
  if (mm == null) return '-';
  return mm % 10 == 0 ? '${mm ~/ 10} cm' : '${(mm / 10).toStringAsFixed(1)} cm';
}

String formatKilometers(int? meters) {
  if (meters == null) return '-';
  if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(2)} km';
  return '$meters m';
}

String formatMinutes(int? minutes) {
  if (minutes == null) return '-';
  return '$minutes ${'min'.i18n()}';
}

String formatEta(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '${minutes}min';
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  return '${hours}h ${mins}min';
}

/// Formats a countdown/duration as `mm:ss` (e.g. `05:09`).
String formatMmSs(int seconds) {
  final minutes = seconds ~/ 60;
  final secs = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

String yesNo(dynamic value) =>
    value == true || value == 1 || value == '1' ? 'yes'.i18n() : 'no'.i18n();
