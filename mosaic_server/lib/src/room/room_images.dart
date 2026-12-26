/// Server allowlist of built-in Mosaic picture keys, timer durations, and
/// grid-sizing logic.
abstract final class RoomImages {
  /// Stable image keys matching the Flutter asset pictures (easy first).
  static const List<String> allowedKeys = [
    'big_rainbow',
    'friendly_fish',
    'sunset_lighthouse',
    'cozy_island',
    'space_rocket',
  ];

  static const Set<String> _allowedKeySet = {
    'big_rainbow',
    'friendly_fish',
    'sunset_lighthouse',
    'cozy_island',
    'space_rocket',
  };

  /// Allowed round durations in seconds.
  static const List<int> allowedDurations = [60, 90, 120];
  static const Set<int> _allowedDurationSet = {60, 90, 120};

  /// Grace window after `endsAt` allowing the final 100ms stroke batch.
  static const Duration strokeGracePeriod = Duration(seconds: 1);

  /// Minimum players required before the host can start the game.
  static const int minPlayersToStart = 2;

  /// Maximum number of drawable tiles (4x4 grid).
  static const int maxTiles = 16;

  /// Returns true when [imageKey] is a known picture key.
  static bool isValidImageKey(String imageKey) =>
      _allowedKeySet.contains(imageKey);

  /// Returns true when [durationSeconds] is 60, 90, or 120.
  static bool isValidDuration(int durationSeconds) =>
      _allowedDurationSet.contains(durationSeconds);

  /// Chooses the smallest grid from `2x2`, `2x3`, `3x3`, `3x4`, `4x4` that fits
  /// [playerCount]. Players beyond 16 become spectators on a `4x4` grid.
  static ({int rows, int cols}) chooseGrid(int playerCount) {
    if (playerCount <= 4) return (rows: 2, cols: 2);
    if (playerCount <= 6) return (rows: 2, cols: 3);
    if (playerCount <= 9) return (rows: 3, cols: 3);
    if (playerCount <= 12) return (rows: 3, cols: 4);
    return (rows: 4, cols: 4);
  }

  /// Returns the lowest unused tile index in `[0, rows * cols)`, or `null` if
  /// all tiles are already assigned.
  static int? firstFreeTileIndex({
    required int rows,
    required int cols,
    required Iterable<int?> assignedIndices,
  }) {
    final total = rows * cols;
    final used = <int>{};
    for (final index in assignedIndices) {
      if (index != null) used.add(index);
    }
    for (var i = 0; i < total; i++) {
      if (!used.contains(i)) return i;
    }
    return null;
  }
}
