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
const int kBaseMinePercentage = 18;

/// Maximum mine density far from origin (percentage, 0-100).
const int kMaxMinePercentage = 35;

/// Distance at which mine density reaches maximum.
const double kMaxDensityDistance = 300.0;

/// Exponent for the density curve. Values > 1 create a curve that starts
/// gentle and ramps up steeply at distance (quadratic feel).
const double kDensityCurveExponent = 1.8;

/// Maximum additional density (percentage points) from mine clustering.
/// Clusters create local "hotspots" where density can exceed the base curve.
const int kClusterBonusDensity = 12;

/// Distance at which clustering starts to appear (in cells from origin).
const double kClusterOnsetDistance = 40.0;

/// Scale of the cluster noise pattern (larger = bigger clusters).
const double kClusterScale = 12.0;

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

// ── Power-ups ────────────────────────────────────────────────

/// Chance (0-100) that a non-mine cell contains a power-up.
const int kPowerUpChance = 1;

/// Number of reveal actions the double-score effect lasts.
const int kDoubleScoreDuration = 10;

/// Minimum Chebyshev distance from the safe center for power-ups to spawn.
/// Must be larger than the safe zone radius (1) to ensure power-ups never
/// appear in the initial flood-fill area.
const int kPowerUpMinDistance = 5;

/// Maximum cells a single flood-fill reveal may uncover. Bounds the frame
/// cost of one tap and the per-reveal save-blob growth on large open regions.
const int kMaxFloodFillCells = 2000;

/// Directions for 8-neighbor adjacency.
const List<(int, int)> kNeighborOffsets = [
  (-1, -1), (0, -1), (1, -1),
  (-1,  0),          (1,  0),
  (-1,  1), (0,  1), (1,  1),
];
