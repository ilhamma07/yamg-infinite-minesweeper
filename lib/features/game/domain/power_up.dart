/// Types of power-ups scattered across the map.
enum PowerUpType {
  /// Reveals a random safe hidden neighbor when used.
  hint,

  /// Grants one extra life — survive hitting a mine once.
  extraLife,

  /// Doubles score for the next [kDoubleScoreDuration] reveal actions.
  doubleScore,
}
