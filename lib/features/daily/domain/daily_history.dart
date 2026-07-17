import 'dart:convert';

class DailyHistory {
  final Map<String, int> entries;
  const DailyHistory([this.entries = const {}]);

  int get streak {
    var d = DateTime.now().toUtc();
    var count = 0;
    while (entries.containsKey(_dateKey(d))) {
      count++;
      d = d.subtract(const Duration(days: 1));
    }
    return count;
  }

  bool hasPlayed(String dateKey) => entries.containsKey(dateKey);

  bool isCompleted(String dateKey) => (entries[dateKey] ?? 0) > 0;

  DailyHistory mergeMax(DailyHistory other) {
    final merged = Map<String, int>.from(entries);
    for (final e in other.entries.entries) {
      if (e.key == todayKey) continue;
      merged.update(e.key, (v) => v > e.value ? v : e.value, ifAbsent: () => e.value);
    }
    return DailyHistory(merged);
  }

  String toJson() => jsonEncode(entries);

  factory DailyHistory.fromJson(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    return DailyHistory(map.map((k, v) => MapEntry(k, (v as num).toInt())));
  }

  static String get todayKey => _dateKey(DateTime.now().toUtc());

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static List<String> monthDates(int year, int month) {
    final days = DateTime(year, month + 1, 0).day;
    return [
      for (var d = 1; d <= days; d++)
        '$year-${month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}',
    ];
  }

  static int weekday(String dateKey) {
    final parts = dateKey.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2])).weekday;
  }
}
