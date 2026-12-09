abstract final class InventoryBusinessDate {
  static const utcOffset = Duration(hours: 8);

  static DateTime at(DateTime instant) {
    final malaysia = instant.toUtc().add(utcOffset);
    return DateTime.utc(malaysia.year, malaysia.month, malaysia.day);
  }

  static DateTime today() => at(DateTime.now());

  static DateTime calendarDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  static int daysUntil(DateTime expiry, DateTime instant) =>
      calendarDate(expiry).difference(at(instant)).inDays;

  static bool isExpired(DateTime expiry, DateTime instant) =>
      daysUntil(expiry, instant) < 0;
}
