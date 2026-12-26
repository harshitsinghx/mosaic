import 'dart:collection';

/// Ephemeral in-memory rules and state for Reveal reactions and host spotlight.
///
/// Nothing here is persisted to PostgreSQL — reactions are broadcast live over
/// Message Central only, and stale entries are pruned automatically.
abstract final class RevealHub {
  /// Exact 7 allowed reaction emojis (shared across server validation and UI).
  static const List<String> allowedEmojis = [
    '👏',
    '😂',
    '😍',
    '🔥',
    '🎉',
    '👍',
    '👎',
  ];

  static final Set<String> _allowedEmojiSet = allowedEmojis.toSet();

  /// Per-person reaction limit: max 2 reactions per rolling 1-second window.
  static const int maxReactionsPerWindow = 2;
  static const Duration rateWindow = Duration(seconds: 1);

  static const Duration _staleRoomTtl = Duration(hours: 24);

  static int _reactionCounter = 0;

  // senderKey -> timestamps of recent accepted reactions within [rateWindow].
  static final Map<String, Queue<DateTime>> _reactionHistory = {};

  // normalizedCode -> active host spotlight tileIndex (null = none).
  static final Map<String, ({int? tileIndex, DateTime updatedAt})> _spotlights =
      {};

  static String revealChannel(String normalizedCode) =>
      'reveal:$normalizedCode';

  static bool isAllowedEmoji(String raw) => _allowedEmojiSet.contains(raw);

  static String nextReactionId() => 'rx-${++_reactionCounter}';

  /// Returns `true` and records the reaction when [senderKey] is within the
  /// ~2 reactions/sec allowance; returns `false` when rate-limited.
  static bool allowReaction(String senderKey, {DateTime? now}) {
    final ts = (now ?? DateTime.now()).toUtc();
    _pruneHistoryIfLarge(ts);

    final history = _reactionHistory.putIfAbsent(
      senderKey,
      Queue<DateTime>.new,
    );
    final cutoff = ts.subtract(rateWindow);
    while (history.isNotEmpty && !history.first.isAfter(cutoff)) {
      history.removeFirst();
    }

    if (history.length >= maxReactionsPerWindow) {
      return false;
    }
    history.addLast(ts);
    return true;
  }

  /// Stores the host's currently highlighted tile (or `null` to clear) in
  /// memory so reloading mid-reveal restores it without hitting the DB.
  static void setSpotlight(
    String normalizedCode,
    int? tileIndex, {
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toUtc();
    if (tileIndex == null) {
      _spotlights.remove(normalizedCode);
    } else {
      _spotlights[normalizedCode] = (tileIndex: tileIndex, updatedAt: ts);
    }
    _pruneSpotlights(ts);
  }

  static int? getSpotlight(String normalizedCode, {DateTime? now}) {
    final entry = _spotlights[normalizedCode];
    if (entry == null) return null;
    final ts = (now ?? DateTime.now()).toUtc();
    if (ts.difference(entry.updatedAt) > _staleRoomTtl) {
      _spotlights.remove(normalizedCode);
      return null;
    }
    return entry.tileIndex;
  }

  /// Resets in-memory state (used by unit tests).
  static void resetForTest() {
    _reactionHistory.clear();
    _spotlights.clear();
    _reactionCounter = 0;
  }

  static void _pruneHistoryIfLarge(DateTime now) {
    if (_reactionHistory.length < 512) return;
    final cutoff = now.subtract(rateWindow);
    _reactionHistory.removeWhere(
      (_, q) => q.isEmpty || !q.last.isAfter(cutoff),
    );
  }

  static void _pruneSpotlights(DateTime now) {
    if (_spotlights.length < 128) return;
    _spotlights.removeWhere(
      (_, v) => now.difference(v.updatedAt) > _staleRoomTtl,
    );
  }
}
