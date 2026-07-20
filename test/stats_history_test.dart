import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_minesweeper/features/daily/domain/daily_history.dart';
import 'package:infinite_minesweeper/features/profile/domain/profile_stats.dart';

void main() {
  group('ProfileStats.mergeMax', () {
    test('keeps the larger value of every metric', () {
      const a = ProfileStats(
        highestCellRevealed: 10,
        totalCellsRevealed: 100,
        highestDailyScore: 5,
        highScore: 200,
        highestFlagsRight: 3,
        totalFlagsRight: 30,
      );
      const b = ProfileStats(
        highestCellRevealed: 8,
        totalCellsRevealed: 150,
        highestDailyScore: 9,
        highScore: 100,
        highestFlagsRight: 7,
        totalFlagsRight: 20,
      );

      final merged = a.mergeMax(b);

      expect(merged.highestCellRevealed, 10);
      expect(merged.totalCellsRevealed, 150);
      expect(merged.highestDailyScore, 9);
      expect(merged.highScore, 200);
      expect(merged.highestFlagsRight, 7);
      expect(merged.totalFlagsRight, 30);
    });

    test('is symmetric — order does not change the result', () {
      const a = ProfileStats(highScore: 200, totalCellsRevealed: 100);
      const b = ProfileStats(highScore: 100, totalCellsRevealed: 150);
      expect(a.mergeMax(b).highScore, b.mergeMax(a).highScore);
      expect(a.mergeMax(b).totalCellsRevealed, b.mergeMax(a).totalCellsRevealed);
    });

    test('merging with defaults keeps the populated side', () {
      const a = ProfileStats(highScore: 42, totalFlagsRight: 9);
      const empty = ProfileStats();
      final merged = a.mergeMax(empty);
      expect(merged.highScore, 42);
      expect(merged.totalFlagsRight, 9);
    });
  });

  group('DailyHistory.mergeMax', () {
    test('keeps the larger score per date and unions keys', () {
      const a = DailyHistory({'2024-01-01': 5, '2024-01-02': 3});
      const b = DailyHistory({'2024-01-02': 8, '2024-01-03': 1});

      final merged = a.mergeMax(b);

      expect(merged.entries['2024-01-01'], 5);
      expect(merged.entries['2024-01-02'], 8); // larger of 3 and 8
      expect(merged.entries['2024-01-03'], 1);
    });

    test('never imports the remote value for today (local play wins)', () {
      final today = DailyHistory.todayKey;
      final a = DailyHistory({today: 0}); // played today, not completed
      final b = DailyHistory({today: 99}); // stale remote

      final merged = a.mergeMax(b);

      expect(merged.entries[today], 0);
    });
  });

  group('DailyHistory date helpers', () {
    test('todayKey is zero-padded YYYY-MM-DD', () {
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(DailyHistory.todayKey), isTrue);
    });

    test('monthDates returns every day of the month, zero-padded', () {
      final feb2024 = DailyHistory.monthDates(2024, 2); // leap year
      expect(feb2024.length, 29);
      expect(feb2024.first, '2024-02-01');
      expect(feb2024.last, '2024-02-29');
    });

    test('weekday parses the key into a DateTime weekday', () {
      // 2024-01-01 is a Monday.
      expect(DailyHistory.weekday('2024-01-01'), DateTime.monday);
    });

    test('streak counts consecutive days ending today', () {
      final now = DateTime.now().toUtc();
      String key(int backDays) {
        final d = now.subtract(Duration(days: backDays));
        return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      }

      final history = DailyHistory({key(0): 1, key(1): 1, key(2): 1});
      expect(history.streak, 3);
    });
  });
}
