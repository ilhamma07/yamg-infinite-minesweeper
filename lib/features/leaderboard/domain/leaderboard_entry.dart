import 'package:cloud_firestore/cloud_firestore.dart';

/// A single leaderboard entry representing a player's best score.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.name,
    required this.score,
    required this.cellsRevealed,
    required this.timestamp,
    this.photoUrl,
    this.hints = 0,
    this.lives = 0,
  });

  /// Firebase Auth UID.
  final String uid;

  /// Display name at the time of submission.
  final String name;

  /// Total score (higher is better).
  final int score;

  /// Number of cells revealed in the run.
  final int cellsRevealed;

  /// When the score was submitted.
  final DateTime timestamp;

  /// Optional profile photo URL.
  final String? photoUrl;

  /// Player's hint inventory count.
  final int hints;

  /// Player's extra lives inventory count.
  final int lives;

  /// Creates a [LeaderboardEntry] from a Firestore document snapshot.
  factory LeaderboardEntry.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data()! as Map<String, dynamic>;
    return LeaderboardEntry(
      uid: doc.id,
      name: data['name'] as String? ?? 'Guest',
      score: data['score'] as int? ?? 0,
      cellsRevealed: data['cellsRevealed'] as int? ?? 0,
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      photoUrl: data['photoUrl'] as String?,
      hints: data['hints'] as int? ?? 0,
      lives: data['lives'] as int? ?? 0,
    );
  }

  /// Converts this entry to a Firestore-compatible map.
  Map<String, dynamic> toFirestore() => {
    'name': name,
    'score': score,
    'cellsRevealed': cellsRevealed,
    'timestamp': FieldValue.serverTimestamp(),
    'photoUrl': photoUrl,
    'hints': hints,
    'lives': lives,
  };
}
