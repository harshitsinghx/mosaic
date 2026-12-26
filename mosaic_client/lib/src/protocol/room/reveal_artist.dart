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

abstract class RevealArtist
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RevealArtist._({
    required this.tileIndex,
    required this.nickname,
  });

  factory RevealArtist({
    required int tileIndex,
    required String nickname,
  }) = _RevealArtistImpl;

  factory RevealArtist.fromJson(Map<String, dynamic> jsonSerialization) {
    return RevealArtist(
      tileIndex: jsonSerialization['tileIndex'] as int,
      nickname: jsonSerialization['nickname'] as String,
    );
  }

  int tileIndex;

  String nickname;

  /// Returns a shallow copy of this [RevealArtist]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RevealArtist copyWith({
    int? tileIndex,
    String? nickname,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RevealArtist',
      'tileIndex': tileIndex,
      'nickname': nickname,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RevealArtist',
      'tileIndex': tileIndex,
      'nickname': nickname,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RevealArtistImpl extends RevealArtist {
  _RevealArtistImpl({
    required int tileIndex,
    required String nickname,
  }) : super._(
         tileIndex: tileIndex,
         nickname: nickname,
       );

  /// Returns a shallow copy of this [RevealArtist]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RevealArtist copyWith({
    int? tileIndex,
    String? nickname,
  }) {
    return RevealArtist(
      tileIndex: tileIndex ?? this.tileIndex,
      nickname: nickname ?? this.nickname,
    );
  }
}
