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

abstract class CreatedRoom
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CreatedRoom._({
    required this.joinCode,
    required this.state,
    required this.createdAt,
    required this.hostToken,
    required this.joinBaseUrl,
  });

  factory CreatedRoom({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required DateTime createdAt,
    required String hostToken,
    required String joinBaseUrl,
  }) = _CreatedRoomImpl;

  factory CreatedRoom.fromJson(Map<String, dynamic> jsonSerialization) {
    return CreatedRoom(
      joinCode: jsonSerialization['joinCode'] as String,
      state: _ij0327cx.RoomState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      hostToken: jsonSerialization['hostToken'] as String,
      joinBaseUrl: jsonSerialization['joinBaseUrl'] as String,
    );
  }

  String joinCode;

  _ij0327cx.RoomState state;

  DateTime createdAt;

  String hostToken;

  String joinBaseUrl;

  /// Returns a shallow copy of this [CreatedRoom]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CreatedRoom copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    DateTime? createdAt,
    String? hostToken,
    String? joinBaseUrl,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CreatedRoom',
      'joinCode': joinCode,
      'state': state.toJson(),
      'createdAt': createdAt.toJson(),
      'hostToken': hostToken,
      'joinBaseUrl': joinBaseUrl,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CreatedRoom',
      'joinCode': joinCode,
      'state': state.toJson(),
      'createdAt': createdAt.toJson(),
      'hostToken': hostToken,
      'joinBaseUrl': joinBaseUrl,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _CreatedRoomImpl extends CreatedRoom {
  _CreatedRoomImpl({
    required String joinCode,
    required _ij0327cx.RoomState state,
    required DateTime createdAt,
    required String hostToken,
    required String joinBaseUrl,
  }) : super._(
         joinCode: joinCode,
         state: state,
         createdAt: createdAt,
         hostToken: hostToken,
         joinBaseUrl: joinBaseUrl,
       );

  /// Returns a shallow copy of this [CreatedRoom]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CreatedRoom copyWith({
    String? joinCode,
    _ij0327cx.RoomState? state,
    DateTime? createdAt,
    String? hostToken,
    String? joinBaseUrl,
  }) {
    return CreatedRoom(
      joinCode: joinCode ?? this.joinCode,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      hostToken: hostToken ?? this.hostToken,
      joinBaseUrl: joinBaseUrl ?? this.joinBaseUrl,
    );
  }
}
