import '../state/session_storage.dart';

/// Startup route decision when Mosaic loads or reloads.
enum StartupActionKind {
  /// Restore the saved host or player session (even if `?code=` matches it).
  resumeSaved,

  /// Open the Join form with [joinCode] pre-filled (no saved session, or URL
  /// points to a different room than the saved session).
  openJoin,

  /// Open the Home screen.
  openHome,
}

class StartupAction {
  final StartupActionKind kind;
  final SavedMosaicSession? savedSession;
  final String? joinCode;

  const StartupAction._({
    required this.kind,
    this.savedSession,
    this.joinCode,
  });

  /// Determines whether startup should resume a saved session, open Join for a
  /// different room (or new visitor), or show Home.
  ///
  /// When a saved session matches the URL's `?code=` (common after joining via
  /// QR link and reloading mid-round), the saved session ALWAYS wins.
  static StartupAction resolve({
    required SavedMosaicSession? saved,
    required String? urlJoinCode,
  }) {
    final normalizedUrlCode = urlJoinCode?.trim().toUpperCase();
    final hasUrlCode =
        normalizedUrlCode != null && normalizedUrlCode.isNotEmpty;

    if (saved != null) {
      final savedCode = saved.joinCode.trim().toUpperCase();
      if (!hasUrlCode || savedCode == normalizedUrlCode) {
        return StartupAction._(
          kind: StartupActionKind.resumeSaved,
          savedSession: saved,
        );
      }
      // URL explicitly links to a DIFFERENT room -> let user join that room.
      return StartupAction._(
        kind: StartupActionKind.openJoin,
        joinCode: normalizedUrlCode,
      );
    }

    if (hasUrlCode) {
      return StartupAction._(
        kind: StartupActionKind.openJoin,
        joinCode: normalizedUrlCode,
      );
    }

    return const StartupAction._(kind: StartupActionKind.openHome);
  }
}
