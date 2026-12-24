import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';

extension FormateTime on BuildContext {
  String formatRelativeTime(DateTime dateTime, {DateTime? now}) {
    final l10n = this.l10n;
    final current = now ?? DateTime.now();
    final diff = current.difference(dateTime);

    if (diff.isNegative || diff.inSeconds < 45) {
      return l10n.justNow;
    }
    if (diff.inMinutes < 60) {
      return l10n.minutesAgo(diff.inMinutes);
    }
    if (diff.inHours < 24) {
      return l10n.hoursAgo(diff.inHours);
    }

    // Compare calendar dates (ignoring time of day) for days / weekdays
    final today = DateTime(current.year, current.month, current.day);
    final targetDay = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final dayDiff = today.difference(targetDay).inDays;

    if (dayDiff == 1) {
      return l10n.yesterday;
    }
    if (dayDiff < 7) {
      return l10n.daysAgo(dayDiff);
    }
    if (dayDiff < 14) {
      final weekday = DateFormat('EEEE').format(dateTime);
      return l10n.lastWeekday(weekday);
    }
    if (dateTime.year == current.year) {
      return DateFormat('MMM d').format(dateTime);
    }

    return DateFormat('MMM d, y').format(dateTime);
  }
}
