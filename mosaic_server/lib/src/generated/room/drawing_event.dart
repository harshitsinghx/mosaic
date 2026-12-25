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
import 'package:mosaic_server/src/generated/protocol.dart' as _ixi75cy0;
import 'package:serverpod/serverpod.dart' as _is;
import '../room/drawing_event_type.dart' as _icmyyw6m;
import '../room/public_stroke.dart' as _ibmqf51t;

abstract class DrawingEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  DrawingEvent._({
    required this.type,
    this.stroke,
    this.clearedTileIndex,
  });

  factory DrawingEvent({
    required _icmyyw6m.DrawingEventType type,
    _ibmqf51t.PublicStroke? stroke,
    int? clearedTileIndex,
  }) = _DrawingEventImpl;

  factory DrawingEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return DrawingEvent(
      type: _icmyyw6m.DrawingEventType.fromJson(
        (jsonSerialization['type'] as String),
      ),
      stroke: jsonSerialization['stroke'] == null
          ? null
          : _ixi75cy0.Protocol().deserialize<_ibmqf51t.PublicStroke>(
              jsonSerialization['stroke'],
            ),
      clearedTileIndex: jsonSerialization['clearedTileIndex'] as int?,
    );
  }

  _icmyyw6m.DrawingEventType type;

  _ibmqf51t.PublicStroke? stroke;

  int? clearedTileIndex;

  /// Returns a shallow copy of this [DrawingEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  DrawingEvent copyWith({
    _icmyyw6m.DrawingEventType? type,
    _ibmqf51t.PublicStroke? stroke = const _UndefinedDrawingEvent$stroke(),
    int? clearedTileIndex,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DrawingEvent',
      'type': type.toJson(),
      if (stroke != null) 'stroke': stroke?.toJson(),
      if (clearedTileIndex != null) 'clearedTileIndex': clearedTileIndex,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DrawingEvent',
      'type': type.toJson(),
      if (stroke != null) 'stroke': stroke?.toJsonForProtocol(),
      if (clearedTileIndex != null) 'clearedTileIndex': clearedTileIndex,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDrawingEvent$stroke extends _is.UndefinedSentinel
    implements _ibmqf51t.PublicStroke {
  const _UndefinedDrawingEvent$stroke();
}

class _DrawingEventImpl extends DrawingEvent {
  _DrawingEventImpl({
    required _icmyyw6m.DrawingEventType type,
    _ibmqf51t.PublicStroke? stroke,
    int? clearedTileIndex,
  }) : super._(
         type: type,
         stroke: stroke,
         clearedTileIndex: clearedTileIndex,
       );

  /// Returns a shallow copy of this [DrawingEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  DrawingEvent copyWith({
    _icmyyw6m.DrawingEventType? type,
    _ibmqf51t.PublicStroke? stroke = const _UndefinedDrawingEvent$stroke(),
    Object? clearedTileIndex = _Undefined,
  }) {
    return DrawingEvent(
      type: type ?? this.type,
      stroke: stroke is _is.UndefinedSentinel
          ? this.stroke?.copyWith()
          : stroke,
      clearedTileIndex: clearedTileIndex is int?
          ? clearedTileIndex
          : this.clearedTileIndex,
    );
  }
}
