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

enum RoomErrorCode implements _isc.SerializableModel {
  invalidCode,
  roomNotFound,
  roomNotWaiting,
  roomEnded,
  invalidNickname,
  nicknameTaken,
  roomFull,
  unauthorized,
  invalidImageKey,
  notEnoughPlayers,
  invalidStroke,
  spectatorCannotDraw,
  invalidDuration,
  timeUp,
  invalidTile,
  roomNotEnded,
  invalidReaction,
  rateLimited;

  static RoomErrorCode fromJson(String name) {
    switch (name) {
      case 'invalidCode':
        return RoomErrorCode.invalidCode;
      case 'roomNotFound':
        return RoomErrorCode.roomNotFound;
      case 'roomNotWaiting':
        return RoomErrorCode.roomNotWaiting;
      case 'roomEnded':
        return RoomErrorCode.roomEnded;
      case 'invalidNickname':
        return RoomErrorCode.invalidNickname;
      case 'nicknameTaken':
        return RoomErrorCode.nicknameTaken;
      case 'roomFull':
        return RoomErrorCode.roomFull;
      case 'unauthorized':
        return RoomErrorCode.unauthorized;
      case 'invalidImageKey':
        return RoomErrorCode.invalidImageKey;
      case 'notEnoughPlayers':
        return RoomErrorCode.notEnoughPlayers;
      case 'invalidStroke':
        return RoomErrorCode.invalidStroke;
      case 'spectatorCannotDraw':
        return RoomErrorCode.spectatorCannotDraw;
      case 'invalidDuration':
        return RoomErrorCode.invalidDuration;
      case 'timeUp':
        return RoomErrorCode.timeUp;
      case 'invalidTile':
        return RoomErrorCode.invalidTile;
      case 'roomNotEnded':
        return RoomErrorCode.roomNotEnded;
      case 'invalidReaction':
        return RoomErrorCode.invalidReaction;
      case 'rateLimited':
        return RoomErrorCode.rateLimited;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "RoomErrorCode"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
