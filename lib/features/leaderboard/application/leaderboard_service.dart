import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/leaderboard_entry.dart';

/// Firestore service for the global leaderboard.
///
/// Uses a single `leaderboard` collection where each document is keyed
/// by the user's UID. Only the player's best score is stored — if a new
/// score is lower than the existing one, the submission is skipped.
class LeaderboardService {
  LeaderboardService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference get _collection => _firestore.collection('leaderboard');

  /// Submits a score for the given user. Only overwrites if the new score
  /// is higher than the existing one. Returns `true` if the score was saved.
  Future<bool> submitScore({
    required String uid,
    required String name,
    required int score,
    required int cellsRevealed,
    String? photoUrl,
  }) async {
    final docRef = _collection.doc(uid);
    final doc = await docRef.get();

    // Only update if the new score is higher than the stored one.
    if (doc.exists) {
      final existing = doc.data()! as Map<String, dynamic>;
      final existingScore = existing['score'] as int? ?? 0;
      if (score <= existingScore) return false;
    }

    final entry = LeaderboardEntry(
      uid: uid,
      name: name,
      score: score,
      cellsRevealed: cellsRevealed,
      timestamp: DateTime.now(),
      photoUrl: photoUrl,
    );

    await docRef.set(entry.toFirestore());
    return true;
  }

  /// Updates the display name on an existing leaderboard entry.
  /// Does nothing if the user has no entry yet.
  Future<void> updateName(String uid, String name) async {
    final docRef = _collection.doc(uid);
    final doc = await docRef.get();
    if (doc.exists) {
      await docRef.update({'name': name});
    }
  }

  /// Syncs the player's inventory (hints/lives) to their leaderboard doc.
  /// Creates the doc with zero score if it doesn't exist yet.
  Future<void> syncInventory(String uid, {required int hints, required int lives}) async {
    await _collection.doc(uid).set(
      {'hints': hints, 'lives': lives},
      SetOptions(merge: true),
    );
  }

  /// Deletes a user's leaderboard entry.
  Future<void> deleteEntry(String uid) async {
    await _collection.doc(uid).delete();
  }

  /// Fetches the top [limit] scores ordered by score descending.
  Future<List<LeaderboardEntry>> getTopScores({int limit = 50}) async {
    final snapshot = await _collection.orderBy('score', descending: true).limit(limit).get();

    return snapshot.docs.map(LeaderboardEntry.fromFirestore).toList();
  }

  /// Fetches a single user's leaderboard entry, or `null` if not found.
  Future<LeaderboardEntry?> getUserEntry(String uid) async {
    final doc = await _collection.doc(uid).get();
    if (!doc.exists) return null;
    return LeaderboardEntry.fromFirestore(doc);
  }

  /// Returns the rank (1-based) of a user in the leaderboard,
  /// or `null` if the user has no entry.
  Future<int?> getUserRank(String uid) async {
    final userDoc = await _collection.doc(uid).get();
    if (!userDoc.exists) return null;
    final userData = userDoc.data()! as Map<String, dynamic>;
    final userScore = userData['score'] as int? ?? 0;

    // Count how many players have a higher score.
    final higherCount = await _collection.where('score', isGreaterThan: userScore).count().get();

    return (higherCount.count ?? 0) + 1;
  }
}
