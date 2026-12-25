/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:mosaic_client/src/protocol/protocol.dart' as _is3fi0ba;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../room/lobby_player.dart' as _i5wu3ow2;
import '../room/room_state.dart' as _ij0327cx;

abstract class RoomSnapshot
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomSnapshot._({
    required this.joinCode,
    required this.state,
    required this.players,
    required this.playerCount,
    this.imageKey,
    this.rows,
    this.cols,
    this.startedAt,
    this.durationSeconds,
    this.endsAt,
    this.endedAt,
    required this.serverNow,
  });

  factory RoomSnapshot({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required List<_i5wu3ow2.LobbyPlayer> players,
    required int playerCount,
    String? imageKey,
    int? rows,
    int? cols,
    DateTime? startedAt,
    int? durationSeconds,
    DateTime? endsAt,
    DateTime? endedAt,
    required DateTime serverNow,
  }) = _RoomSnapshotImpl;

  factory RoomSnapshot.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomSnapshot(
      joinCode: jsonSerialization['joinCode'] as String,
      state: _ij0327cx.RoomState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      players: _is3fi0ba.Protocol().deserialize<List<_i5wu3ow2.LobbyPlayer>>(
        jsonSerialization['players'],
      ),
      playerCount: jsonSerialization['playerCount'] as int,
      imageKey: jsonSerialization['imageKey'] as String?,
      rows: jsonSerialization['rows'] as int?,
      cols: jsonSerialization['cols'] as int?,
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      durationSeconds: jsonSerialization['durationSeconds'] as int?,
      endsAt: jsonSerialization['endsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endsAt']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      serverNow: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['serverNow'],
      ),
    );
  }

  String joinCode;

  _ij0327cx.RoomState state;

  List<_i5wu3ow2.LobbyPlayer> players;

  int playerCount;

  String? imageKey;

  int? rows;

  int? cols;

  DateTime? startedAt;

  int? durationSeconds;

  DateTime? endsAt;

  DateTime? endedAt;

  DateTime serverNow;

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomSnapshot copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    List<_i5wu3ow2.LobbyPlayer>? players,
    int? playerCount,
    String? imageKey,
    int? rows,
    int? cols,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    int? durationSeconds,
    DateTime? endsAt = const _isc.$UndefinedDateTime(),
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    DateTime? serverNow,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomSnapshot',
      'joinCode': joinCode,
      'state': state.toJson(),
      'players': players.toJson(valueToJson: (v) => v.toJson()),
      'playerCount': playerCount,
      if (imageKey != null) 'imageKey': imageKey,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (endsAt != null) 'endsAt': endsAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      'serverNow': serverNow.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomSnapshot',
      'joinCode': joinCode,
      'state': state.toJson(),
      'players': players.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'playerCount': playerCount,
      if (imageKey != null) 'imageKey': imageKey,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (endsAt != null) 'endsAt': endsAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      'serverNow': serverNow.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoomSnapshotImpl extends RoomSnapshot {
  _RoomSnapshotImpl({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required List<_i5wu3ow2.LobbyPlayer> players,
    required int playerCount,
    String? imageKey,
    int? rows,
    int? cols,
    DateTime? startedAt,
    int? durationSeconds,
    DateTime? endsAt,
    DateTime? endedAt,
    required DateTime serverNow,
  }) : super._(
         joinCode: joinCode,
         state: state,
         players: players,
         playerCount: playerCount,
         imageKey: imageKey,
         rows: rows,
         cols: cols,
         startedAt: startedAt,
         durationSeconds: durationSeconds,
         endsAt: endsAt,
         endedAt: endedAt,
         serverNow: serverNow,
       );

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomSnapshot copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    List<_i5wu3ow2.LobbyPlayer>? players,
    int? playerCount,
    Object? imageKey = _Undefined,
    Object? rows = _Undefined,
    Object? cols = _Undefined,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    Object? durationSeconds = _Undefined,
    DateTime? endsAt = const _isc.$UndefinedDateTime(),
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    DateTime? serverNow,
  }) {
    return RoomSnapshot(
      joinCode: joinCode ?? this.joinCode,
      state: state ?? this.state,
      players: players ?? this.players.map((e0) => e0.copyWith()).toList(),
      playerCount: playerCount ?? this.playerCount,
      imageKey: imageKey is String? ? imageKey : this.imageKey,
      rows: rows is int? ? rows : this.rows,
      cols: cols is int? ? cols : this.cols,
      startedAt: startedAt is _isc.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      durationSeconds: durationSeconds is int?
          ? durationSeconds
          : this.durationSeconds,
      endsAt: endsAt is _isc.UndefinedSentinel ? this.endsAt : endsAt,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
      serverNow: serverNow ?? this.serverNow,
    );
  }
}
