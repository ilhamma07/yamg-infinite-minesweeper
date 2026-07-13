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
  }) => _submitTo(
    collection: _collection,
    docId: uid,
    uid: uid,
    name: name,
    score: score,
    cellsRevealed: cellsRevealed,
    photoUrl: photoUrl,
  );

  /// Updates the display name on existing leaderboard entries.
  /// Does nothing if the user has no entry yet.
  Future<void> updateName(String uid, String name) async {
    final docRef = _collection.doc(uid);
    final doc = await docRef.get();
    if (doc.exists) {
      await docRef.update({'name': name});
    }

    // Also update today's daily entry if it exists.
    final dailyDocRef = _dailyCollection.doc('${todayKey}_$uid');
    final dailyDoc = await dailyDocRef.get();
    if (dailyDoc.exists) {
      await dailyDocRef.update({'name': name});
    }
  }

  /// Syncs the player's inventory (hints/lives) to their leaderboard doc.
  /// Creates the doc with zero score if it doesn't exist yet.
  Future<void> syncInventory(String uid, {required int hints, required int lives}) async {
    await _collection.doc(uid).set({'hints': hints, 'lives': lives}, SetOptions(merge: true));
  }

  /// Deletes a user's leaderboard entry and all daily entries.
  Future<void> deleteEntry(String uid) async {
    await _collection.doc(uid).delete();

    // Delete all daily_scores docs belonging to this user.
    final dailyDocs = await _dailyCollection.where('uid', isEqualTo: uid).get();
    for (final doc in dailyDocs.docs) {
      await doc.reference.delete();
    }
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

  // ─────────────────────────────────────────────────────────────
  //  Daily challenge leaderboard
  // ─────────────────────────────────────────────────────────────

  /// Today's date key in UTC (e.g. "2026-07-08").
  static String get todayKey {
    final now = DateTime.now().toUtc();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  CollectionReference get _dailyCollection => _firestore.collection('daily_scores');

  /// Submit a daily challenge score. Only overwrites if the new score is higher.
  Future<bool> submitDailyScore({
    required String uid,
    required String name,
    required int score,
    required int cellsRevealed,
    String? photoUrl,
  }) => _submitTo(
    collection: _dailyCollection,
    docId: '${todayKey}_$uid',
    uid: uid,
    name: name,
    score: score,
    cellsRevealed: cellsRevealed,
    photoUrl: photoUrl,
    extraFields: {'date': todayKey, 'uid': uid},
  );

  /// Fetch today's top daily scores.
  Future<List<LeaderboardEntry>> getDailyTopScores({int limit = 50}) async {
    final snapshot = await _dailyCollection
        .where('date', isEqualTo: todayKey)
        .orderBy('score', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map((doc) {
      final data = doc.data()! as Map<String, dynamic>;
      return LeaderboardEntry(
        uid: data['uid'] as String? ?? doc.id,
        name: data['name'] as String? ?? 'Guest',
        score: data['score'] as int? ?? 0,
        cellsRevealed: data['cellsRevealed'] as int? ?? 0,
        timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
        photoUrl: data['photoUrl'] as String?,
      );
    }).toList();
  }

  /// Get a user's rank in today's daily leaderboard.
  Future<int?> getDailyUserRank(String uid) async {
    final docId = '${todayKey}_$uid';
    final userDoc = await _dailyCollection.doc(docId).get();
    if (!userDoc.exists) return null;
    final userData = userDoc.data()! as Map<String, dynamic>;
    final userScore = userData['score'] as int? ?? 0;
    final higherCount = await _dailyCollection
        .where('date', isEqualTo: todayKey)
        .where('score', isGreaterThan: userScore)
        .count()
        .get();
    return (higherCount.count ?? 0) + 1;
  }

  /// Check whether the user has already submitted a daily score today.
  Future<bool> hasDailyEntry(String uid) async {
    final docId = '${todayKey}_$uid';
    final doc = await _dailyCollection.doc(docId).get();
    return doc.exists;
  }

  // ─────────────────────────────────────────────────────────────
  //  Shared submit helper
  // ─────────────────────────────────────────────────────────────

  /// ponytail: single compare-and-write path for both leaderboards.
  Future<bool> _submitTo({
    required CollectionReference collection,
    required String docId,
    required String uid,
    required String name,
    required int score,
    required int cellsRevealed,
    String? photoUrl,
    Map<String, dynamic>? extraFields,
  }) async {
    final docRef = collection.doc(docId);
    final doc = await docRef.get();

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

    await docRef.set({...entry.toFirestore(), ...?extraFields});
    return true;
  }
}
