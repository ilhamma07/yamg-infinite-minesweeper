import 'dart:convert';

import '../../../core/constants.dart';

/// Immutable score state with per-tile multiplier tracking.
///
/// Multipliers shown in the HUD reflect the *last reveal action*:
///   - distance: based on each tile's distance from origin
///   - risk: based on each tile's adjacent mine count
///   - speed: based on time elapsed since previous reveal
class ScoreState {
  const ScoreState({
    this.totalScore = 0,
    this.lastDistanceMultiplier = 1.0,
    this.lastSpeedMultiplier = 1.0,
    this.lastRiskMultiplier = 1.0,
    this.lastRevealTimeMs = 0,
    this.correctFlags = 0,
  });

  /// Accumulated total score.
  final double totalScore;

  /// Distance multiplier from the most recent reveal action (for HUD).
  final double lastDistanceMultiplier;

  /// Speed multiplier from the most recent reveal action (for HUD).
  final double lastSpeedMultiplier;

  /// Risk multiplier from the most recent reveal action (for HUD).
  final double lastRiskMultiplier;

  /// Timestamp of last reveal in milliseconds (for speed calculation).
  final int lastRevealTimeMs;

  /// Number of correctly placed flags (flags on actual mines).
  final int correctFlags;

  /// Bonus score awarded for correctly placed flags (derived).
  double get flagBonus => correctFlags * kFlagBonusPoints;

  /// Formatted display score.
  String get displayScore => totalScore.toInt().toString();

  ScoreState copyWith({
    double? totalScore,
    double? lastDistanceMultiplier,
    double? lastSpeedMultiplier,
    double? lastRiskMultiplier,
    int? lastRevealTimeMs,
    int? correctFlags,
  }) =>
      ScoreState(
        totalScore: totalScore ?? this.totalScore,
        lastDistanceMultiplier:
            lastDistanceMultiplier ?? this.lastDistanceMultiplier,
        lastSpeedMultiplier: lastSpeedMultiplier ?? this.lastSpeedMultiplier,
        lastRiskMultiplier: lastRiskMultiplier ?? this.lastRiskMultiplier,
        lastRevealTimeMs: lastRevealTimeMs ?? this.lastRevealTimeMs,
        correctFlags: correctFlags ?? this.correctFlags,
      );

  String toJson() => jsonEncode({
        'totalScore': totalScore,
        'lastDistanceMultiplier': lastDistanceMultiplier,
        'lastSpeedMultiplier': lastSpeedMultiplier,
        'lastRiskMultiplier': lastRiskMultiplier,
        'lastRevealTimeMs': lastRevealTimeMs,
        'correctFlags': correctFlags,
      });

  factory ScoreState.fromJson(String jsonStr) {
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;
    return ScoreState(
      totalScore: (json['totalScore'] as num).toDouble(),
      lastDistanceMultiplier:
          (json['lastDistanceMultiplier'] as num).toDouble(),
      lastSpeedMultiplier: (json['lastSpeedMultiplier'] as num).toDouble(),
      lastRiskMultiplier: (json['lastRiskMultiplier'] as num).toDouble(),
      lastRevealTimeMs: json['lastRevealTimeMs'] as int,
      correctFlags: json['correctFlags'] as int,
    );
  }
}
