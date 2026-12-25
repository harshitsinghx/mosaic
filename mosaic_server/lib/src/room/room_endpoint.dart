import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'room_images.dart';
import 'room_utils.dart';
import 'stroke_rules.dart';

/// Manages same-room party game lobbies: creating rooms, joining (including
/// late joining), starting the game with grid/tile assignment, token-verified
/// tile lookup, host recovery, and live lobby streaming without exposing tokens.
class RoomEndpoint extends Endpoint {
  static const int _maxJoinCodeAttempts = 5;

  /// Creates a new waiting room, deletes rooms older than 24 hours, and
  /// returns the join code plus the host's private token.
  Future<CreatedRoom> createRoom(Session session) async {
    final now = DateTime.now().toUtc();
    final cutoff = now.subtract(RoomUtils.roomTtl);

    // Opportunistic cleanup: participants cascade-delete via FK.
    await Room.db.deleteWhere(
      session,
      where: (t) => t.createdAt < cutoff,
    );

    final hostToken = RoomUtils.generateToken();
    Room? created;

    for (var attempt = 0; attempt < _maxJoinCodeAttempts; attempt++) {
      final candidate = RoomUtils.generateJoinCode();
      try {
        created = await Room.db.insertRow(
          session,
          Room(
            joinCode: candidate,
            state: RoomState.waiting,
            createdAt: now,
            hostToken: hostToken,
          ),
        );
        break;
      } on DatabaseQueryException catch (e) {
        // Unique constraint violation (PostgreSQL SQLSTATE 23505): retry.
        if (e.code == '23505' && attempt < _maxJoinCodeAttempts - 1) {
          continue;
        }
        rethrow;
      }
    }

    if (created == null) {
      throw StateError('Failed to allocate a unique room join code.');
    }

    final joinBaseUrl = RoomUtils.resolveJoinBaseUrl(
      session.serverpod.config.webServer,
    );

    return CreatedRoom(
      joinCode: created.joinCode,
      state: created.state,
      createdAt: created.createdAt,
      hostToken: created.hostToken,
      joinBaseUrl: joinBaseUrl,
    );
  }

  /// Verifies [hostToken] and starts a waiting room with [imageKey].
  ///
  /// Runs in a single transaction with a locked `Room` row, picks the smallest
  /// grid that fits (2x2, 2x3, 3x3, 3x4, or 4x4), assigns tile indices in join
  /// order (left-to-right, top-to-bottom), leaves players beyond 16 as
  /// spectators (`tileIndex = null`), and notifies watchers after commit.
  Future<RoomSnapshot> startRoom(
    Session session,
    String code,
    String hostToken,
    String imageKey,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedImageKey = imageKey.trim();
    if (!RoomImages.isValidImageKey(cleanedImageKey)) {
      throw RoomException(
        code: RoomErrorCode.invalidImageKey,
        message: 'Choose a valid picture to start the game.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can start this room.',
      );
    }

    final now = DateTime.now().toUtc();

    final snapshot = await session.db.transaction((tx) async {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Only the host can start this room.',
        );
      }

      if (room.state == RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomEnded,
          message: 'This room has already ended.',
        );
      }

      if (room.state != RoomState.waiting) {
        throw RoomException(
          code: RoomErrorCode.roomNotWaiting,
          message: 'This game has already started.',
        );
      }

      final participants = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );

      if (participants.length < RoomImages.minPlayersToStart) {
        throw RoomException(
          code: RoomErrorCode.notEnoughPlayers,
          message:
              'Need at least ${RoomImages.minPlayersToStart} players to start.',
        );
      }

      final grid = RoomImages.chooseGrid(participants.length);
      final updatedParticipants = <Participant>[];
      final maxAssigned = participants.length < RoomImages.maxTiles
          ? participants.length
          : RoomImages.maxTiles;

      for (var i = 0; i < participants.length; i++) {
        final participant = participants[i];
        if (i < maxAssigned) {
          final updated = await Participant.db.updateRow(
            session,
            participant.copyWith(tileIndex: i),
            transaction: tx,
          );
          updatedParticipants.add(updated);
        } else {
          // Players beyond 16 remain spectators (tileIndex == null).
          updatedParticipants.add(participant);
        }
      }

      final updatedRoom = await Room.db.updateRow(
        session,
        room.copyWith(
          state: RoomState.live,
          imageKey: cleanedImageKey,
          rows: grid.rows,
          cols: grid.cols,
          startedAt: now,
        ),
        transaction: tx,
      );

      return _buildSnapshot(updatedRoom, updatedParticipants);
    });

    await session.messages.postMessage(
      RoomUtils.roomChannel(normalizedCode),
      snapshot,
    );

    return snapshot;
  }

  /// Verifies [hostToken] so a refreshed host browser restores the lobby or
  /// game screen without exposing tokens in snapshots.
  Future<HostRoomSession> resumeHost(
    Session session,
    String code,
    String hostToken,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Host session is invalid.',
      );
    }

    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Host session is invalid.',
      );
    }

    if (room.state == RoomState.ended) {
      throw RoomException(
        code: RoomErrorCode.roomEnded,
        message: 'This room has already ended.',
      );
    }

    final participants = await Participant.db.find(
      session,
      where: (t) => t.roomId.equals(room.id!),
      orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
    );

    return HostRoomSession(
      joinCode: room.joinCode,
      state: room.state,
      createdAt: room.createdAt,
      joinBaseUrl: RoomUtils.resolveJoinBaseUrl(
        session.serverpod.config.webServer,
      ),
      snapshot: _buildSnapshot(room, participants),
    );
  }

  /// Validates input, adds a participant to a waiting or live room (assigning
  /// the first free tile to late joiners when available, else spectator),
  /// broadcasts the updated token-free snapshot, and returns the player's own
  /// token. Ended rooms still reject joins.
  Future<JoinedRoom> joinRoom(
    Session session,
    String code,
    String nickname,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final normalizedNickname = RoomUtils.normalizeNickname(nickname);
    if (!RoomUtils.isValidNickname(normalizedNickname)) {
      throw RoomException(
        code: RoomErrorCode.invalidNickname,
        message:
            'Nickname must be between 1 and ${RoomUtils.maxNicknameLength} characters.',
      );
    }

    final playerToken = RoomUtils.generateToken();
    final now = DateTime.now().toUtc();

    final result = await session.db.transaction((tx) async {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (room.state == RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomEnded,
          message: 'This room has already ended.',
        );
      }

      final existingPlayers = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );

      if (existingPlayers.length >= RoomUtils.maxParticipantsPerRoom) {
        throw RoomException(
          code: RoomErrorCode.roomFull,
          message:
              'This room is full (max ${RoomUtils.maxParticipantsPerRoom} players).',
        );
      }

      final lowerNickname = normalizedNickname.toLowerCase();
      final isTaken = existingPlayers.any(
        (p) => p.nickname.toLowerCase() == lowerNickname,
      );
      if (isTaken) {
        throw RoomException(
          code: RoomErrorCode.nicknameTaken,
          message:
              'Someone named "$normalizedNickname" is already in this room.',
        );
      }

      int? assignedTile;
      if (room.state == RoomState.live &&
          room.rows != null &&
          room.cols != null) {
        assignedTile = RoomImages.firstFreeTileIndex(
          rows: room.rows!,
          cols: room.cols!,
          assignedIndices: existingPlayers.map((p) => p.tileIndex),
        );
      }

      final inserted = await Participant.db.insertRow(
        session,
        Participant(
          roomId: room.id!,
          nickname: normalizedNickname,
          token: playerToken,
          joinedAt: now,
          tileIndex: assignedTile,
        ),
        transaction: tx,
      );

      final allParticipants = [...existingPlayers, inserted];
      final snapshot = _buildSnapshot(room, allParticipants);

      final joined = JoinedRoom(
        joinCode: room.joinCode,
        state: room.state,
        nickname: inserted.nickname,
        playerToken: inserted.token,
        joinedAt: inserted.joinedAt,
        imageKey: room.imageKey,
        rows: room.rows,
        cols: room.cols,
        tileIndex: inserted.tileIndex,
      );

      return (snapshot: snapshot, joined: joined);
    });

    // Broadcast AFTER commit so listeners never see uncommitted data.
    await session.messages.postMessage(
      RoomUtils.roomChannel(normalizedCode),
      result.snapshot,
    );

    return result.joined;
  }

  /// Verifies [playerToken] for [code] and returns only that player's own
  /// assignment (tile index or spectator status), never exposing any token.
  Future<PlayerAssignment> getMyTile(
    Session session,
    String code,
    String playerToken,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = playerToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    final participant = await Participant.db.findFirstRow(
      session,
      where: (t) => t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
    );

    if (participant == null ||
        !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final isSpectator =
        room.state == RoomState.live && participant.tileIndex == null;

    return PlayerAssignment(
      joinCode: room.joinCode,
      state: room.state,
      nickname: participant.nickname,
      joinedAt: participant.joinedAt,
      imageKey: room.imageKey,
      rows: room.rows,
      cols: room.cols,
      tileIndex: participant.tileIndex,
      isSpectator: isSpectator,
    );
  }

  /// Streams the current lobby state first (including `state`, `rows`, `cols`,
  /// `imageKey`, `startedAt`, and each player's `tileIndex`) and then every
  /// subsequent change, subscribing BEFORE the initial database read so no
  /// events are missed.
  Stream<RoomSnapshot> watchRoom(Session session, String code) async* {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final channel = RoomUtils.roomChannel(normalizedCode);
    // Single-subscription controller buffers events emitted during the initial
    // database query so nothing is lost between subscribe and first yield.
    final updates = StreamController<RoomSnapshot>();
    void onRoomUpdate(SerializableModel message) {
      if (message is RoomSnapshot && !updates.isClosed) {
        updates.add(message);
      }
    }

    session.messages.addListener(channel, onRoomUpdate);
    try {
      final initial = await _fetchSnapshot(session, normalizedCode);
      if (initial == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      var lastSignature = _snapshotSignature(initial);
      var lastMaxPlayerId = _maxPlayerId(initial);
      var lastState = initial.state;

      yield initial;

      await for (final update in updates.stream) {
        final signature = _snapshotSignature(update);
        final maxId = _maxPlayerId(update);

        // Skip duplicates (already present in initial snapshot) and stale
        // out-of-order messages from earlier commits.
        if (signature == lastSignature) continue;
        if (update.state == lastState && maxId < lastMaxPlayerId) continue;

        lastSignature = signature;
        lastMaxPlayerId = maxId;
        lastState = update.state;

        yield update;
      }
    } finally {
      session.messages.removeListener(channel, onRoomUpdate);
      // Do not await close(): on a single-subscription controller that was
      // never listened to (e.g. roomNotFound thrown before `await for`),
      // awaiting close() waits forever and blocks emitting the error.
      if (!updates.isClosed) {
        unawaited(updates.close());
      }
    }
  }

  Future<RoomSnapshot?> _fetchSnapshot(
    Session session,
    String normalizedCode,
  ) async {
    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) return null;

    final participants = await Participant.db.find(
      session,
      where: (t) => t.roomId.equals(room.id!),
      orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
    );

    return _buildSnapshot(room, participants);
  }

  /// Validates and persists a drawing stroke for the verified player's own
  /// tile, ignoring duplicate `clientStrokeId` values, then broadcasts it live.
  Future<PublicStroke> addStroke(
    Session session,
    String code,
    String playerToken,
    StrokeInput stroke,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = playerToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final validationError = StrokeRules.validate(stroke);
    if (validationError != null) {
      throw RoomException(
        code: RoomErrorCode.invalidStroke,
        message: validationError,
      );
    }

    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    if (room.state == RoomState.waiting) {
      throw RoomException(
        code: RoomErrorCode.roomNotWaiting,
        message: 'The game has not started yet.',
      );
    }
    if (room.state == RoomState.ended) {
      throw RoomException(
        code: RoomErrorCode.roomEnded,
        message: 'This room has already ended.',
      );
    }

    final participant = await Participant.db.findFirstRow(
      session,
      where: (t) => t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
    );
    if (participant == null ||
        !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final tileIndex = participant.tileIndex;
    if (tileIndex == null) {
      throw RoomException(
        code: RoomErrorCode.spectatorCannotDraw,
        message: 'Spectators cannot draw on tiles.',
      );
    }

    final strokeId = stroke.clientStrokeId.trim();
    final existing = await Stroke.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(room.id!) &
          t.participantId.equals(participant.id!) &
          t.clientStrokeId.equals(strokeId),
    );
    if (existing != null) {
      return _toPublicStroke(existing);
    }

    final normalizedColor = StrokeRules.normalizeColor(stroke.color);
    final now = DateTime.now().toUtc();

    Stroke inserted;
    try {
      inserted = await Stroke.db.insertRow(
        session,
        Stroke(
          roomId: room.id!,
          participantId: participant.id!,
          tileIndex: tileIndex,
          clientStrokeId: strokeId,
          color: normalizedColor,
          width: stroke.width,
          points: stroke.points,
          createdAt: now,
        ),
      );
    } on DatabaseQueryException catch (e) {
      if (e.code == '23505') {
        final duplicate = await Stroke.db.findFirstRow(
          session,
          where: (t) =>
              t.roomId.equals(room.id!) &
              t.participantId.equals(participant.id!) &
              t.clientStrokeId.equals(strokeId),
        );
        if (duplicate != null) {
          return _toPublicStroke(duplicate);
        }
      }
      rethrow;
    }

    final publicStroke = _toPublicStroke(inserted);
    await session.messages.postMessage(
      StrokeRules.drawChannel(normalizedCode),
      publicStroke,
    );
    return publicStroke;
  }

  /// Streams saved strokes first and then every new stroke live without
  /// missing events. Host receives all tiles; a player receives only their own
  /// tile; spectators and unauthorized callers are rejected.
  Stream<PublicStroke> watchStrokes(
    Session session,
    String code,
    String token,
  ) async* {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = token.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Session is invalid.',
      );
    }

    final channel = StrokeRules.drawChannel(normalizedCode);
    final updates = StreamController<PublicStroke>();
    void onStroke(SerializableModel message) {
      if (message is PublicStroke && !updates.isClosed) {
        updates.add(message);
      }
    }

    // Subscribe BEFORE querying saved strokes so nothing is missed in between.
    session.messages.addListener(channel, onStroke);
    try {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
      );
      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      final isHost = RoomUtils.constantTimeEquals(room.hostToken, cleanedToken);
      int? allowedTileIndex;
      if (!isHost) {
        final participant = await Participant.db.findFirstRow(
          session,
          where: (t) =>
              t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
        );
        if (participant == null ||
            !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
          throw RoomException(
            code: RoomErrorCode.unauthorized,
            message: 'Session is invalid.',
          );
        }
        if (participant.tileIndex == null) {
          throw RoomException(
            code: RoomErrorCode.spectatorCannotDraw,
            message: 'Spectators do not have a drawable tile.',
          );
        }
        allowedTileIndex = participant.tileIndex!;
      }

      final saved = await Stroke.db.find(
        session,
        where: (t) => allowedTileIndex == null
            ? t.roomId.equals(room.id!)
            : t.roomId.equals(room.id!) & t.tileIndex.equals(allowedTileIndex),
        orderBy: (t) => t.id.asc(),
      );

      final seenIds = <int>{};
      for (final stroke in saved) {
        final publicStroke = _toPublicStroke(stroke);
        if (seenIds.add(publicStroke.id)) {
          yield publicStroke;
        }
      }

      await for (final incoming in updates.stream) {
        if (allowedTileIndex != null &&
            incoming.tileIndex != allowedTileIndex) {
          continue;
        }
        if (!seenIds.add(incoming.id)) continue;
        yield incoming;
      }
    } finally {
      session.messages.removeListener(channel, onStroke);
      if (!updates.isClosed) {
        unawaited(updates.close());
      }
    }
  }

  static PublicStroke _toPublicStroke(Stroke stroke) => PublicStroke(
    id: stroke.id!,
    tileIndex: stroke.tileIndex,
    clientStrokeId: stroke.clientStrokeId,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
    createdAt: stroke.createdAt,
  );

  static RoomSnapshot _buildSnapshot(
    Room room,
    List<Participant> participants,
  ) {
    final players = participants.map(_toLobbyPlayer).toList();
    return RoomSnapshot(
      joinCode: room.joinCode,
      state: room.state,
      players: players,
      playerCount: players.length,
      imageKey: room.imageKey,
      rows: room.rows,
      cols: room.cols,
      startedAt: room.startedAt,
    );
  }

  static LobbyPlayer _toLobbyPlayer(Participant participant) => LobbyPlayer(
    id: participant.id!,
    nickname: participant.nickname,
    joinedAt: participant.joinedAt,
    tileIndex: participant.tileIndex,
  );

  static String _snapshotSignature(RoomSnapshot snapshot) {
    final playerPairs = snapshot.players
        .map((p) => '${p.id}:${p.tileIndex ?? -1}')
        .join(',');
    return '${snapshot.state.name}|${snapshot.imageKey ?? ''}|'
        '${snapshot.rows ?? 0}x${snapshot.cols ?? 0}|$playerPairs';
  }

  static int _maxPlayerId(RoomSnapshot snapshot) {
    var maxId = 0;
    for (final player in snapshot.players) {
      if (player.id > maxId) {
        maxId = player.id;
      }
    }
    return maxId;
  }
}
