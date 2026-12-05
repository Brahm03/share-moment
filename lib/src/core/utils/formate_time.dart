import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

extension FormateTime on BuildContext {
  String formatRelativeTime(DateTime dateTime, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(dateTime);

    if (diff.isNegative || diff.inSeconds < 45) {
      return 'just now';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return '$m ${m == 1 ? 'minute' : 'minutes'} ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return '$h ${h == 1 ? 'hour' : 'hours'} ago';
    }

    // Compare calendar dates (ignoring time of day) for days / weekdays
    final today = DateTime(current.year, current.month, current.day);
    final targetDay = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final dayDiff = today.difference(targetDay).inDays;

    if (dayDiff == 1) {
      return 'yesterday';
    }
    if (dayDiff < 7) {
      return '$dayDiff days ago';
    }
    if (dayDiff < 14) {
      final weekday = DateFormat('EEEE').format(dateTime); // e.g. Monday
      return 'last $weekday';
    }
    if (dateTime.year == current.year) {
      return DateFormat('MMM d').format(dateTime); // e.g. Oct 14
    }

    return DateFormat('MMM d, y').format(dateTime); // e.g. Oct 14, 2025
  }
}
