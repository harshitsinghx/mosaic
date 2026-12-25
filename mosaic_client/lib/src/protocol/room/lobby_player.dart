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

abstract class LobbyPlayer
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  LobbyPlayer._({
    required this.id,
    required this.nickname,
    required this.joinedAt,
    this.tileIndex,
  });

  factory LobbyPlayer({
    required int id,
    required String nickname,
    required DateTime joinedAt,
    int? tileIndex,
  }) = _LobbyPlayerImpl;

  factory LobbyPlayer.fromJson(Map<String, dynamic> jsonSerialization) {
    return LobbyPlayer(
      id: jsonSerialization['id'] as int,
      nickname: jsonSerialization['nickname'] as String,
      joinedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['joinedAt'],
      ),
      tileIndex: jsonSerialization['tileIndex'] as int?,
    );
  }

  int id;

  String nickname;

  DateTime joinedAt;

  int? tileIndex;

  /// Returns a shallow copy of this [LobbyPlayer]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  LobbyPlayer copyWith({
    int? id,
    String? nickname,
    DateTime? joinedAt,
    int? tileIndex,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LobbyPlayer',
      'id': id,
      'nickname': nickname,
      'joinedAt': joinedAt.toJson(),
      if (tileIndex != null) 'tileIndex': tileIndex,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'LobbyPlayer',
      'id': id,
      'nickname': nickname,
      'joinedAt': joinedAt.toJson(),
      if (tileIndex != null) 'tileIndex': tileIndex,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LobbyPlayerImpl extends LobbyPlayer {
  _LobbyPlayerImpl({
    required int id,
    required String nickname,
    required DateTime joinedAt,
    int? tileIndex,
  }) : super._(
         id: id,
         nickname: nickname,
         joinedAt: joinedAt,
         tileIndex: tileIndex,
       );

  /// Returns a shallow copy of this [LobbyPlayer]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  LobbyPlayer copyWith({
    int? id,
    String? nickname,
    DateTime? joinedAt,
    Object? tileIndex = _Undefined,
  }) {
    return LobbyPlayer(
      id: id ?? this.id,
      nickname: nickname ?? this.nickname,
      joinedAt: joinedAt ?? this.joinedAt,
      tileIndex: tileIndex is int? ? tileIndex : this.tileIndex,
    );
  }
}
