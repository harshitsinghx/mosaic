/// Helpers for server-synchronized round countdowns (immune to device clock skew).
abstract final class RoundTimer {
  /// Allowed round lengths matching the server's `RoomImages.allowedDurations`.
  static const List<int> allowedDurations = [60, 90, 120];

  /// Computes `serverNow - localNow` so clients can estimate true server time.
  static Duration computeServerOffset({
    required DateTime serverNow,
    DateTime? localNow,
  }) {
    final local = (localNow ?? DateTime.now()).toUtc();
    return serverNow.toUtc().difference(local);
  }

  /// Remaining time until [endsAt] using [serverOffset] to correct local clock.
  static Duration remaining({
    required DateTime endsAt,
    required Duration serverOffset,
    DateTime? localNow,
  }) {
    final estimatedServerNow = (localNow ?? DateTime.now()).toUtc().add(
      serverOffset,
    );
    final diff = endsAt.toUtc().difference(estimatedServerNow);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Formats a duration as `M:SS` (e.g. `1:30`, `0:07`, `0:00`).
  static String format(Duration duration) {
    final totalSeconds = duration.isNegative
        ? 0
        : (duration.inMilliseconds / 1000).ceil();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
