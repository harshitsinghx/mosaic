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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../room/room_state.dart' as _ij0327cx;

abstract class JoinedRoom
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  JoinedRoom._({
    required this.joinCode,
    required this.state,
    required this.nickname,
    required this.playerToken,
    required this.joinedAt,
    this.imageKey,
    this.rows,
    this.cols,
    this.tileIndex,
  });

  factory JoinedRoom({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required String nickname,
    required String playerToken,
    required DateTime joinedAt,
    String? imageKey,
    int? rows,
    int? cols,
    int? tileIndex,
  }) = _JoinedRoomImpl;

  factory JoinedRoom.fromJson(Map<String, dynamic> jsonSerialization) {
    return JoinedRoom(
      joinCode: jsonSerialization['joinCode'] as String,
      state: _ij0327cx.RoomState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      nickname: jsonSerialization['nickname'] as String,
      playerToken: jsonSerialization['playerToken'] as String,
      joinedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['joinedAt'],
      ),
      imageKey: jsonSerialization['imageKey'] as String?,
      rows: jsonSerialization['rows'] as int?,
      cols: jsonSerialization['cols'] as int?,
      tileIndex: jsonSerialization['tileIndex'] as int?,
    );
  }

  String joinCode;

  _ij0327cx.RoomState state;

  String nickname;

  String playerToken;

  DateTime joinedAt;

  String? imageKey;

  int? rows;

  int? cols;

  int? tileIndex;

  /// Returns a shallow copy of this [JoinedRoom]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  JoinedRoom copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    String? nickname,
    String? playerToken,
    DateTime? joinedAt,
    String? imageKey,
    int? rows,
    int? cols,
    int? tileIndex,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'JoinedRoom',
      'joinCode': joinCode,
      'state': state.toJson(),
      'nickname': nickname,
      'playerToken': playerToken,
      'joinedAt': joinedAt.toJson(),
      if (imageKey != null) 'imageKey': imageKey,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (tileIndex != null) 'tileIndex': tileIndex,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'JoinedRoom',
      'joinCode': joinCode,
      'state': state.toJson(),
      'nickname': nickname,
      'playerToken': playerToken,
      'joinedAt': joinedAt.toJson(),
      if (imageKey != null) 'imageKey': imageKey,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (tileIndex != null) 'tileIndex': tileIndex,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _JoinedRoomImpl extends JoinedRoom {
  _JoinedRoomImpl({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required String nickname,
    required String playerToken,
    required DateTime joinedAt,
    String? imageKey,
    int? rows,
    int? cols,
    int? tileIndex,
  }) : super._(
         joinCode: joinCode,
         state: state,
         nickname: nickname,
         playerToken: playerToken,
         joinedAt: joinedAt,
         imageKey: imageKey,
         rows: rows,
         cols: cols,
         tileIndex: tileIndex,
       );

  /// Returns a shallow copy of this [JoinedRoom]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  JoinedRoom copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    String? nickname,
    String? playerToken,
    DateTime? joinedAt,
    Object? imageKey = _Undefined,
    Object? rows = _Undefined,
    Object? cols = _Undefined,
    Object? tileIndex = _Undefined,
  }) {
    return JoinedRoom(
      joinCode: joinCode ?? this.joinCode,
      state: state ?? this.state,
      nickname: nickname ?? this.nickname,
      playerToken: playerToken ?? this.playerToken,
      joinedAt: joinedAt ?? this.joinedAt,
      imageKey: imageKey is String? ? imageKey : this.imageKey,
      rows: rows is int? ? rows : this.rows,
      cols: cols is int? ? cols : this.cols,
      tileIndex: tileIndex is int? ? tileIndex : this.tileIndex,
    );
  }
}
