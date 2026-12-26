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
import '../room/reveal_artist.dart' as _i7bd2t4h;
import '../room/reveal_event_type.dart' as _i9k7kthb;

abstract class RevealEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RevealEvent._({
    required this.type,
    this.emoji,
    this.reactionId,
    this.tileIndex,
    this.artists,
  });

  factory RevealEvent({
    required _i9k7kthb.RevealEventType type,
    String? emoji,
    String? reactionId,
    int? tileIndex,
    List<_i7bd2t4h.RevealArtist>? artists,
  }) = _RevealEventImpl;

  factory RevealEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return RevealEvent(
      type: _i9k7kthb.RevealEventType.fromJson(
        (jsonSerialization['type'] as String),
      ),
      emoji: jsonSerialization['emoji'] as String?,
      reactionId: jsonSerialization['reactionId'] as String?,
      tileIndex: jsonSerialization['tileIndex'] as int?,
      artists: jsonSerialization['artists'] == null
          ? null
          : _is3fi0ba.Protocol().deserialize<List<_i7bd2t4h.RevealArtist>>(
              jsonSerialization['artists'],
            ),
    );
  }

  _i9k7kthb.RevealEventType type;

  String? emoji;

  String? reactionId;

  int? tileIndex;

  List<_i7bd2t4h.RevealArtist>? artists;

  /// Returns a shallow copy of this [RevealEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RevealEvent copyWith({
    _i9k7kthb.RevealEventType? type,
    String? emoji,
    String? reactionId,
    int? tileIndex,
    List<_i7bd2t4h.RevealArtist>? artists =
        const _isc.$UndefinedList<_i7bd2t4h.RevealArtist>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RevealEvent',
      'type': type.toJson(),
      if (emoji != null) 'emoji': emoji,
      if (reactionId != null) 'reactionId': reactionId,
      if (tileIndex != null) 'tileIndex': tileIndex,
      if (artists != null)
        'artists': artists?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RevealEvent',
      'type': type.toJson(),
      if (emoji != null) 'emoji': emoji,
      if (reactionId != null) 'reactionId': reactionId,
      if (tileIndex != null) 'tileIndex': tileIndex,
      if (artists != null)
        'artists': artists?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RevealEventImpl extends RevealEvent {
  _RevealEventImpl({
    required _i9k7kthb.RevealEventType type,
    String? emoji,
    String? reactionId,
    int? tileIndex,
    List<_i7bd2t4h.RevealArtist>? artists,
  }) : super._(
         type: type,
         emoji: emoji,
         reactionId: reactionId,
         tileIndex: tileIndex,
         artists: artists,
       );

  /// Returns a shallow copy of this [RevealEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RevealEvent copyWith({
    _i9k7kthb.RevealEventType? type,
    Object? emoji = _Undefined,
    Object? reactionId = _Undefined,
    Object? tileIndex = _Undefined,
    List<_i7bd2t4h.RevealArtist>? artists =
        const _isc.$UndefinedList<_i7bd2t4h.RevealArtist>(),
  }) {
    return RevealEvent(
      type: type ?? this.type,
      emoji: emoji is String? ? emoji : this.emoji,
      reactionId: reactionId is String? ? reactionId : this.reactionId,
      tileIndex: tileIndex is int? ? tileIndex : this.tileIndex,
      artists: artists is _isc.UndefinedSentinel
          ? this.artists?.map((e0) => e0.copyWith()).toList()
          : artists,
    );
  }
}
