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
import '../room/room_snapshot.dart' as _ipdx3lv2;
import '../room/room_state.dart' as _ij0327cx;

abstract class HostRoomSession
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  HostRoomSession._({
    required this.joinCode,
    required this.state,
    required this.createdAt,
    required this.joinBaseUrl,
    required this.snapshot,
  });

  factory HostRoomSession({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required DateTime createdAt,
    required String joinBaseUrl,
    required _ipdx3lv2.RoomSnapshot snapshot,
  }) = _HostRoomSessionImpl;

  factory HostRoomSession.fromJson(Map<String, dynamic> jsonSerialization) {
    return HostRoomSession(
      joinCode: jsonSerialization['joinCode'] as String,
      state: _ij0327cx.RoomState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      joinBaseUrl: jsonSerialization['joinBaseUrl'] as String,
      snapshot: _is3fi0ba.Protocol().deserialize<_ipdx3lv2.RoomSnapshot>(
        jsonSerialization['snapshot'],
      ),
    );
  }

  String joinCode;

  _ij0327cx.RoomState state;

  DateTime createdAt;

  String joinBaseUrl;

  _ipdx3lv2.RoomSnapshot snapshot;

  /// Returns a shallow copy of this [HostRoomSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  HostRoomSession copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    DateTime? createdAt,
    String? joinBaseUrl,
    _ipdx3lv2.RoomSnapshot? snapshot,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HostRoomSession',
      'joinCode': joinCode,
      'state': state.toJson(),
      'createdAt': createdAt.toJson(),
      'joinBaseUrl': joinBaseUrl,
      'snapshot': snapshot.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'HostRoomSession',
      'joinCode': joinCode,
      'state': state.toJson(),
      'createdAt': createdAt.toJson(),
      'joinBaseUrl': joinBaseUrl,
      'snapshot': snapshot.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _HostRoomSessionImpl extends HostRoomSession {
  _HostRoomSessionImpl({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required DateTime createdAt,
    required String joinBaseUrl,
    required _ipdx3lv2.RoomSnapshot snapshot,
  }) : super._(
         joinCode: joinCode,
         state: state,
         createdAt: createdAt,
         joinBaseUrl: joinBaseUrl,
         snapshot: snapshot,
       );

  /// Returns a shallow copy of this [HostRoomSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  HostRoomSession copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    DateTime? createdAt,
    String? joinBaseUrl,
    _ipdx3lv2.RoomSnapshot? snapshot,
  }) {
    return HostRoomSession(
      joinCode: joinCode ?? this.joinCode,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      joinBaseUrl: joinBaseUrl ?? this.joinBaseUrl,
      snapshot: snapshot ?? this.snapshot.copyWith(),
    );
  }
}
