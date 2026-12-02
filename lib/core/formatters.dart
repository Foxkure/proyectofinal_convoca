import 'package:flutter/material.dart';

/// Fechas localizadas (es) usando MaterialLocalizations, sin dependencias extra.
String formatDateTimeLong(BuildContext context, DateTime date) {
  final loc = MaterialLocalizations.of(context);
  final time = loc.formatTimeOfDay(TimeOfDay.fromDateTime(date));
  return '${loc.formatFullDate(date)} · $time';
}

String formatDateTimeShort(BuildContext context, DateTime date) {
  final loc = MaterialLocalizations.of(context);
  final time = loc.formatTimeOfDay(TimeOfDay.fromDateTime(date));
  return '${loc.formatMediumDate(date)} · $time';
}

String formatDate(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatMediumDate(date);

String formatTime(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(date));
