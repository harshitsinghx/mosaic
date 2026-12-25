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

abstract class PlayerAssignment
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PlayerAssignment._({
    required this.joinCode,
    required this.state,
    required this.nickname,
    required this.joinedAt,
    this.imageKey,
    this.rows,
    this.cols,
    this.tileIndex,
    required this.isSpectator,
  });

  factory PlayerAssignment({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required String nickname,
    required DateTime joinedAt,
    String? imageKey,
    int? rows,
    int? cols,
    int? tileIndex,
    required bool isSpectator,
  }) = _PlayerAssignmentImpl;

  factory PlayerAssignment.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlayerAssignment(
      joinCode: jsonSerialization['joinCode'] as String,
      state: _ij0327cx.RoomState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      nickname: jsonSerialization['nickname'] as String,
      joinedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['joinedAt'],
      ),
      imageKey: jsonSerialization['imageKey'] as String?,
      rows: jsonSerialization['rows'] as int?,
      cols: jsonSerialization['cols'] as int?,
      tileIndex: jsonSerialization['tileIndex'] as int?,
      isSpectator: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['isSpectator'],
      ),
    );
  }

  String joinCode;

  _ij0327cx.RoomState state;

  String nickname;

  DateTime joinedAt;

  String? imageKey;

  int? rows;

  int? cols;

  int? tileIndex;

  bool isSpectator;

  /// Returns a shallow copy of this [PlayerAssignment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PlayerAssignment copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    String? nickname,
    DateTime? joinedAt,
    String? imageKey,
    int? rows,
    int? cols,
    int? tileIndex,
    bool? isSpectator,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlayerAssignment',
      'joinCode': joinCode,
      'state': state.toJson(),
      'nickname': nickname,
      'joinedAt': joinedAt.toJson(),
      if (imageKey != null) 'imageKey': imageKey,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (tileIndex != null) 'tileIndex': tileIndex,
      'isSpectator': isSpectator,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlayerAssignment',
      'joinCode': joinCode,
      'state': state.toJson(),
      'nickname': nickname,
      'joinedAt': joinedAt.toJson(),
      if (imageKey != null) 'imageKey': imageKey,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (tileIndex != null) 'tileIndex': tileIndex,
      'isSpectator': isSpectator,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PlayerAssignmentImpl extends PlayerAssignment {
  _PlayerAssignmentImpl({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required String nickname,
    required DateTime joinedAt,
    String? imageKey,
    int? rows,
    int? cols,
    int? tileIndex,
    required bool isSpectator,
  }) : super._(
         joinCode: joinCode,
         state: state,
         nickname: nickname,
         joinedAt: joinedAt,
         imageKey: imageKey,
         rows: rows,
         cols: cols,
         tileIndex: tileIndex,
         isSpectator: isSpectator,
       );

  /// Returns a shallow copy of this [PlayerAssignment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PlayerAssignment copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    String? nickname,
    DateTime? joinedAt,
    Object? imageKey = _Undefined,
    Object? rows = _Undefined,
    Object? cols = _Undefined,
    Object? tileIndex = _Undefined,
    bool? isSpectator,
  }) {
    return PlayerAssignment(
      joinCode: joinCode ?? this.joinCode,
      state: state ?? this.state,
      nickname: nickname ?? this.nickname,
      joinedAt: joinedAt ?? this.joinedAt,
      imageKey: imageKey is String? ? imageKey : this.imageKey,
      rows: rows is int? ? rows : this.rows,
      cols: cols is int? ? cols : this.cols,
      tileIndex: tileIndex is int? ? tileIndex : this.tileIndex,
      isSpectator: isSpectator ?? this.isSpectator,
    );
  }
}
