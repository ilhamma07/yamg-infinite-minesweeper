import 'dart:convert';

/// Lifetime aggregate gameplay stats shown on the profile summary.
///
/// New metrics can be added as extra fields with a default and a line in
/// [toJson]/[fromJson] — old saved JSON keeps working via the `??` fallbacks.
class ProfileStats {
  const ProfileStats({
    this.highestCellRevealed = 0,
    this.totalCellsRevealed = 0,
    this.highestDailyScore = 0,
    this.highScore = 0,
    this.highestFlagsRight = 0,
    this.totalFlagsRight = 0,
  });

  /// Most cells revealed in a single game.
  final int highestCellRevealed;

  /// Sum of cells revealed across every game.
  final int totalCellsRevealed;

  /// Best score achieved in a daily challenge.
  final int highestDailyScore;

  /// Best score achieved in classic mode.
  final int highScore;

  /// Most correctly-flagged mines in a single game.
  final int highestFlagsRight;

  /// Sum of correctly-flagged mines across every game.
  final int totalFlagsRight;
  ProfileStats copyWith({
    int? highestCellRevealed,
    int? totalCellsRevealed,
    int? highestDailyScore,
    int? highScore,
    int? highestFlagsRight,
    int? totalFlagsRight,
  }) => ProfileStats(
    highestCellRevealed: highestCellRevealed ?? this.highestCellRevealed,
    totalCellsRevealed: totalCellsRevealed ?? this.totalCellsRevealed,
    highestDailyScore: highestDailyScore ?? this.highestDailyScore,
    highScore: highScore ?? this.highScore,
    highestFlagsRight: highestFlagsRight ?? this.highestFlagsRight,
    totalFlagsRight: totalFlagsRight ?? this.totalFlagsRight,
  );

  /// Combine with another stats snapshot, keeping the best of each metric.
  /// Totals take the larger side rather than summing to avoid double-counting
  /// when local and remote overlap.
  ProfileStats mergeMax(ProfileStats o) => ProfileStats(
    highestCellRevealed:
        highestCellRevealed > o.highestCellRevealed ? highestCellRevealed : o.highestCellRevealed,
    totalCellsRevealed:
        totalCellsRevealed > o.totalCellsRevealed ? totalCellsRevealed : o.totalCellsRevealed,
    highestDailyScore:
        highestDailyScore > o.highestDailyScore ? highestDailyScore : o.highestDailyScore,
    highScore: highScore > o.highScore ? highScore : o.highScore,
    highestFlagsRight:
        highestFlagsRight > o.highestFlagsRight ? highestFlagsRight : o.highestFlagsRight,
    totalFlagsRight: totalFlagsRight > o.totalFlagsRight ? totalFlagsRight : o.totalFlagsRight,
  );

  String toJson() => jsonEncode({
    'highestCellRevealed': highestCellRevealed,
    'totalCellsRevealed': totalCellsRevealed,
    'highestDailyScore': highestDailyScore,
    'highScore': highScore,
    'highestFlagsRight': highestFlagsRight,
    'totalFlagsRight': totalFlagsRight,
  });

  factory ProfileStats.fromJson(String jsonStr) {
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;
    return ProfileStats(
      highestCellRevealed: (json['highestCellRevealed'] as int?) ?? 0,
      totalCellsRevealed: (json['totalCellsRevealed'] as int?) ?? 0,
      highestDailyScore: (json['highestDailyScore'] as int?) ?? 0,
      highScore: (json['highScore'] as int?) ?? 0,
      highestFlagsRight: (json['highestFlagsRight'] as int?) ?? 0,
      totalFlagsRight: (json['totalFlagsRight'] as int?) ?? 0,
    );
  }
}
