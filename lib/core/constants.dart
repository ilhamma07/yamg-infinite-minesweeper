/// Core game constants for Infinite Minesweeper.
library;

/// Size of each cell in logical pixels.
const double kCellSize = 44.0;

/// Minimum zoom level.
const double kMinZoom = 0.3;

/// Maximum zoom level.
const double kMaxZoom = 3.0;

/// Default zoom level.
const double kDefaultZoom = 1.0;

/// Base mine density at origin (percentage, 0-100).
const int kBaseMinePercentage = 12;

/// Maximum mine density far from origin (percentage, 0-100).
const int kMaxMinePercentage = 25;

/// Distance at which mine density reaches maximum.
const double kMaxDensityDistance = 200.0;

/// Base points awarded per cell reveal.
const double kBasePoints = 10.0;

/// Time window (ms) for speed combo.
const int kSpeedComboWindowMs = 1000;

/// Speed multiplier increment per fast tap.
const double kSpeedComboIncrement = 0.2;

/// Maximum speed multiplier.
const double kMaxSpeedMultiplier = 5.0;

/// Risk multiplier per adjacent mine.
const double kRiskPerAdjacentMine = 0.25;

/// Distance divisor for distance multiplier calculation.
const double kDistanceDivisor = 50.0;

/// Points awarded per correctly placed flag (on an actual mine).
const double kFlagBonusPoints = 20.0;

/// Directions for 8-neighbor adjacency.
const List<(int, int)> kNeighborOffsets = [
  (-1, -1), (0, -1), (1, -1),
  (-1,  0),          (1,  0),
  (-1,  1), (0,  1), (1,  1),
];
