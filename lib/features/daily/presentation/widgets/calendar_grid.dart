import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../application/daily_history_provider.dart';
import '../../domain/daily_history.dart';

class CalendarGrid extends ConsumerStatefulWidget {
  const CalendarGrid({super.key});

  @override
  ConsumerState<CalendarGrid> createState() => _CalendarGridState();
}

class _CalendarGridState extends ConsumerState<CalendarGrid> {
  int _year = DateTime.now().toUtc().year;
  int _month = DateTime.now().toUtc().month;

  void _prevMonth() {
    if (_month == 1) {
      setState(() { _year--; _month = 12; });
    } else {
      setState(() { _month--; });
    }
  }

  void _nextMonth() {
    if (_month == 12) {
      setState(() { _year++; _month = 1; });
    } else {
      setState(() { _month++; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(dailyHistoryProvider);
    final today = DailyHistory.todayKey;
    final dates = DailyHistory.monthDates(_year, _month);
    final firstWeekday = DailyHistory.weekday(dates.first);
    final leadingBlanks = firstWeekday - 1;

    return Column(
      children: [
        _MonthHeader(year: _year, month: _month, onPrev: _prevMonth, onNext: _nextMonth),
        const SizedBox(height: 12),
        const _DayHeaders(),
        const SizedBox(height: 4),
        _Grid(
          leadingBlanks: leadingBlanks,
          dates: dates,
          history: history,
          today: today,
        ),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final int year;
  final int month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _MonthHeader({required this.year, required this.month, required this.onPrev, required this.onNext});

  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    final isCurrent = year == now.year && month == now.month;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: onPrev,
          child: Icon(Icons.chevron_left, color: AppTheme.hudAccent, size: 28),
        ),
        const SizedBox(width: 12),
        Text(
          '${_monthNames[month - 1]} $year',
          style: TextStyle(
            color: AppTheme.hudText,
            fontSize: 15,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            letterSpacing: 1,
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: isCurrent ? null : onNext,
          child: Icon(
            Icons.chevron_right,
            color: isCurrent ? AppTheme.hudText.withValues(alpha: 0.15) : AppTheme.hudAccent,
            size: 28,
          ),
        ),
      ],
    );
  }
}

class _DayHeaders extends StatelessWidget {
  const _DayHeaders();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map((d) {
        return Expanded(
          child: Text(
            d,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.4),
              fontSize: 11,
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _Grid extends StatelessWidget {
  final int leadingBlanks;
  final List<String> dates;
  final DailyHistory history;
  final String today;

  const _Grid({required this.leadingBlanks, required this.dates, required this.history, required this.today});

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (var i = 0; i < leadingBlanks; i++) {
      cells.add(const Expanded(child: SizedBox()));
    }
    for (final d in dates) {
      cells.add(_DayCell(dateKey: d, history: history, today: today));
    }
    final total = cells.length;
    final remainder = total % 7;
    if (remainder > 0) {
      for (var i = 0; i < 7 - remainder; i++) {
        cells.add(const Expanded(child: SizedBox()));
      }
    }

    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 7) {
      rows.add(
        AspectRatio(
          aspectRatio: 7 / 1,
          child: Row(children: cells.sublist(i, i + 7)),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _DayCell extends StatelessWidget {
  final String dateKey;
  final DailyHistory history;
  final String today;

  const _DayCell({required this.dateKey, required this.history, required this.today});

  @override
  Widget build(BuildContext context) {
    final day = int.parse(dateKey.split('-').last);
    final isToday = dateKey == today;
    final played = history.hasPlayed(dateKey);
    final completed = history.isCompleted(dateKey);
    final isFuture = dateKey.compareTo(today) > 0;

    Color? bgColor;
    Color textColor;

    if (isFuture) {
      textColor = AppTheme.hudText.withValues(alpha: 0.15);
    } else if (completed) {
      bgColor = AppTheme.hudScore.withValues(alpha: 0.25);
      textColor = AppTheme.hudScore;
    } else if (played) {
      bgColor = AppTheme.hudScore.withValues(alpha: 0.1);
      textColor = AppTheme.hudText.withValues(alpha: 0.7);
    } else {
      textColor = AppTheme.hudText.withValues(alpha: 0.5);
    }

    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(6),
              border: isToday
                  ? Border.all(color: AppTheme.hudAccent.withValues(alpha: 0.7), width: 2)
                  : null,
            ),
            child: Center(
              child: Text(
                '$day',
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontFamily: 'monospace',
                  fontWeight: (isToday || completed) ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
