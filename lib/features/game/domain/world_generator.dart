import 'dart:math';

import '../../../core/constants.dart';
import 'cell_state.dart';
import 'power_up.dart';

/// Deterministic procedural world generator.
///
/// Uses hash-based mine placement so cells are generated on demand
/// without storing the entire infinite grid. Given the same seed and
/// coordinates, the result is always identical.
///
/// A safe zone (no mines) is guaranteed around [safeCenterX],[safeCenterY].
/// This defaults to (0,0) but is set to the player's first reveal
/// position at the start of each game.
class WorldGenerator {
  const WorldGenerator(this.seed, {this.safeCenterX = 0, this.safeCenterY = 0});

  final int seed;

  /// Center of the guaranteed mine-free zone.
  final int safeCenterX;
  final int safeCenterY;

  /// Determines if a cell at (x, y) contains a mine.
  ///
  /// Uses a fast integer hash combining seed, x, y to produce a
  /// deterministic pseudo-random value. The mine probability scales
  /// with distance from origin.
  bool isMine(int x, int y) {
    // Protect the safe zone: a 3x3 area around the safe center
    // is always mine-free so the player can begin safely.
    if ((x - safeCenterX).abs() <= 1 && (y - safeCenterY).abs() <= 1) {
      return false;
    }

    final hash = _hash(x, y);
    final density = _mineDensity(x, y);
    return (hash % 100) < density;
  }

  /// Count adjacent mines for a given cell position.
  int adjacentMineCount(int x, int y) {
    int count = 0;
    for (final (dx, dy) in kNeighborOffsets) {
      if (isMine(x + dx, y + dy)) count++;
    }
    return count;
  }

  /// Generate a full [CellState] for a position (always starts hidden).
  CellState generateCell(int x, int y) {
    final mine = isMine(x, y);
    final adjacent = mine ? 0 : adjacentMineCount(x, y);
    return CellState(x: x, y: y, isMine: mine, adjacentMines: adjacent);
  }

  /// Deterministically check if a cell has a power-up.
  /// Returns the power-up type, or null if no power-up at this position.
  ///
  /// Power-ups can appear on any cell (safe or mine) — the player doesn't
  /// know what's underneath, creating a risk/reward dynamic.
  /// Uses a separate hash channel (offset by large primes) so power-up
  /// placement is independent of mine placement. Power-ups only spawn
  /// beyond [kPowerUpMinDistance] from the safe center so they never
  /// appear in the initial flood-fill area.
  PowerUpType? powerUpAt(int x, int y) {
    // Don't place power-ups near the starting area
    final dx = (x - safeCenterX).abs();
    final dy = (y - safeCenterY).abs();
    if (dx <= kPowerUpMinDistance && dy <= kPowerUpMinDistance) {
      return null;
    }

    final h = _hash(x + 49979, y + 86969);
    if ((h % 100) >= kPowerUpChance) return null;

    // Weighted distribution: doubleScore (50%) > hint (30%) > extraLife (20%).
    final typeHash = _hash(x + 15731, y + 78929);
    final bucket = typeHash % 10;
    if (bucket < 5) return PowerUpType.doubleScore;
    if (bucket < 8) return PowerUpType.hint;
    return PowerUpType.extraLife;
  }

  /// Create a copy with a different safe center.
  WorldGenerator withSafeCenter(int cx, int cy) =>
      WorldGenerator(seed, safeCenterX: cx, safeCenterY: cy);

  /// Public hash for external use (e.g. deterministic shuffling).
  int hash(int x, int y) => _hash(x, y);

  /// Mine density (0-100) that scales with distance from origin.
  ///
  /// Uses a non-linear (power) curve so density starts gentle near origin
  /// but ramps up aggressively at greater distances. Additionally, a
  /// clustering system creates local "hotspot" zones at distance, making
  /// mine placement less uniform and more threatening.
  int _mineDensity(int x, int y) {
    final distance = sqrt((x * x + y * y).toDouble());

    // Non-linear base density: gentle near origin, steep far away.
    final t = (distance / kMaxDensityDistance).clamp(0.0, 1.0);
    final curve = pow(t, kDensityCurveExponent).toDouble();
    final baseDensity = kBaseMinePercentage + curve * (kMaxMinePercentage - kBaseMinePercentage);

    // Cluster bonus: localized density spikes that appear at distance.
    // Uses a secondary hash at a coarser grid scale to create "hotspots".
    final clusterIntensity = ((distance - kClusterOnsetDistance) / kMaxDensityDistance).clamp(
      0.0,
      1.0,
    );
    double clusterBonus = 0.0;
    if (clusterIntensity > 0) {
      // Sample cluster noise at a coarser scale
      final cx = (x / kClusterScale).floor();
      final cy = (y / kClusterScale).floor();
      final clusterHash = _hash(cx + 7919, cy + 104729);
      // Normalize to 0.0-1.0 range
      final clusterValue = (clusterHash % 1000) / 1000.0;
      // Only some areas become hotspots (top ~40% of noise values)
      if (clusterValue > 0.6) {
        final hotspotStrength = (clusterValue - 0.6) / 0.4; // 0.0 - 1.0
        clusterBonus = hotspotStrength * kClusterBonusDensity * clusterIntensity;
      }
    }

    return (baseDensity + clusterBonus).round().clamp(0, 55);
  }

  /// Fast deterministic hash from (seed, x, y) -> positive int.
  ///
  /// Based on a simplified variant of MurmurHash-style mixing.
  int _hash(int x, int y) {
    int h = seed;
    h = _mix(h, x);
    h = _mix(h, y);
    // Final avalanche
    h ^= h >> 16;
    h = (h * 0x85ebca6b) & 0x7FFFFFFF;
    h ^= h >> 13;
    h = (h * 0xc2b2ae35) & 0x7FFFFFFF;
    h ^= h >> 16;
    return h & 0x7FFFFFFF;
  }

  int _mix(int h, int value) {
    int k = value;
    k = (k * 0xcc9e2d51) & 0x7FFFFFFF;
    k ^= k >> 15;
    k = (k * 0x1b873593) & 0x7FFFFFFF;
    h ^= k;
    h = ((h << 13) | (h >> 18)) & 0x7FFFFFFF;
    h = (h * 5 + 0xe6546b64) & 0x7FFFFFFF;
    return h;
  }
}
