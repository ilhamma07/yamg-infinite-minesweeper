import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../daily/domain/daily_history.dart';
import '../../profile/domain/profile_stats.dart';
import '../domain/leaderboard_entry.dart';

/// Firestore service for leaderboards and user profiles.
///
/// Collections:
///   - `leaderboard`    – all-time best score per user, keyed by UID.
///   - `daily_scores`   – daily challenge scores, keyed by `{date}_{uid}`.
///   - `users`          – per-user profile & inventory, keyed by UID.
class LeaderboardService {
  LeaderboardService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference get _collection => _firestore.collection('leaderboard');
  CollectionReference get _dailyCollection =>
      _firestore.collection('daily_scores');
  CollectionReference get _usersCollection => _firestore.collection('users');

  // ─────────────────────────────────────────────────────────────
  //  All-time leaderboard
  // ─────────────────────────────────────────────────────────────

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
    // ponytail: parallel fire-and-ignore if doc doesn't exist
    await Future.wait([
      _collection.doc(uid).update({'name': name}).catchError((_) {}),
      _dailyCollection
          .doc('${todayKey}_$uid')
          .update({'name': name})
          .catchError((_) {}),
    ]);
  }

  /// Fetches the top [limit] scores ordered by score descending.
  Future<List<LeaderboardEntry>> getTopScores({int limit = 50}) async {
    final snapshot =
        await _collection.orderBy('score', descending: true).limit(limit).get();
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
    final higherCount =
        await _collection
            .where('score', isGreaterThan: userScore)
            .count()
            .get();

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
    final snapshot =
        await _dailyCollection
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
        timestamp:
            (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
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
    final higherCount =
        await _dailyCollection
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
  //  User profile & inventory  (users/{uid})
  // ─────────────────────────────────────────────────────────────

  /// Syncs the player's inventory (hints/lives) to their users/{uid} doc.
  Future<void> syncInventory(
    String uid, {
    required int hints,
    required int lives,
  }) async {
    await _usersCollection.doc(uid).set(
      {'hints': hints, 'lives': lives},
      SetOptions(merge: true),
    );
  }

  /// Reads the player's inventory from users/{uid}.
  /// Returns `{hints: 0, lives: 0}` if the doc doesn't exist.
  Future<({int hints, int lives})> getUserInventory(String uid) async {
    final doc = await _usersCollection.doc(uid).get();
    if (!doc.exists) return (hints: 0, lives: 0);
    final data = doc.data()! as Map<String, dynamic>;
    return (
      hints: data['hints'] as int? ?? 0,
      lives: data['lives'] as int? ?? 0,
    );
  }

  /// Syncs the player's lifetime summary stats to their users/{uid} doc.
  Future<void> syncStats(String uid, ProfileStats stats) async {
    await _usersCollection.doc(uid).set(
      {'stats': jsonDecode(stats.toJson())},
      SetOptions(merge: true),
    );
  }

  /// Reads lifetime summary stats from users/{uid}, or `null` if absent.
  Future<ProfileStats?> getUserStats(String uid) async {
    final doc = await _usersCollection.doc(uid).get();
    if (!doc.exists) return null;
    final data = doc.data()! as Map<String, dynamic>;
    final stats = data['stats'];
    if (stats == null) return null;
    return ProfileStats.fromJson(jsonEncode(stats));
  }

  /// Syncs the player's daily challenge history to their users/{uid} doc.
  Future<void> syncDailyHistory(String uid, DailyHistory history) async {
    await _usersCollection.doc(uid).set(
      {'dailyHistory': history.entries},
      SetOptions(merge: true),
    );
  }

  /// Reads daily challenge history from users/{uid}, or `null` if absent.
  Future<DailyHistory?> getDailyHistory(String uid) async {
    final doc = await _usersCollection.doc(uid).get();
    if (!doc.exists) return null;
    final data = doc.data()! as Map<String, dynamic>;
    final map = data['dailyHistory'] as Map<String, dynamic>?;
    if (map == null) return null;
    return DailyHistory(
      map.map((k, v) => MapEntry(k, (v as num).toInt())),
    );
  }

  // ─────────────────────────────────────────────────────────────
  //  Account deletion
  // ─────────────────────────────────────────────────────────────

  /// Deletes a user's leaderboard entry, all daily entries, and profile doc.
  Future<void> deleteEntry(String uid) async {
    final dailyDocs =
        await _dailyCollection.where('uid', isEqualTo: uid).get();

    final batch = _firestore.batch();
    batch.delete(_collection.doc(uid));
    batch.delete(_usersCollection.doc(uid));
    for (final doc in dailyDocs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ─────────────────────────────────────────────────────────────
  //  Shared submit helper
  // ─────────────────────────────────────────────────────────────

  /// ponytail: transactional compare-and-write for both leaderboards.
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

    final entry = LeaderboardEntry(
      uid: uid,
      name: name,
      score: score,
      cellsRevealed: cellsRevealed,
      timestamp: DateTime.now(),
      photoUrl: photoUrl,
    );

    var saved = false;
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (snap.exists) {
        final existing = snap.data()! as Map<String, dynamic>;
        if (score <= (existing['score'] as int? ?? 0)) return;
      }
      tx.set(docRef, {...entry.toFirestore(), ...?extraFields});
      saved = true;
    });
    return saved;
  }
}
