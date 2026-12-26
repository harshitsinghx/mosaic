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
import '../room/stroke_point.dart' as _im9ueh85;

abstract class StrokeInput
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StrokeInput._({
    required this.gestureId,
    required this.clientStrokeId,
    required this.color,
    required this.width,
    required this.points,
    this.fillData,
  });

  factory StrokeInput({
    required String gestureId,
    required String clientStrokeId,
    required String color,
    required double width,
    required List<_im9ueh85.StrokePoint> points,
    String? fillData,
  }) = _StrokeInputImpl;

  factory StrokeInput.fromJson(Map<String, dynamic> jsonSerialization) {
    return StrokeInput(
      gestureId: jsonSerialization['gestureId'] as String,
      clientStrokeId: jsonSerialization['clientStrokeId'] as String,
      color: jsonSerialization['color'] as String,
      width: (jsonSerialization['width'] as num).toDouble(),
      points: _is3fi0ba.Protocol().deserialize<List<_im9ueh85.StrokePoint>>(
        jsonSerialization['points'],
      ),
      fillData: jsonSerialization['fillData'] as String?,
    );
  }

  String gestureId;

  String clientStrokeId;

  String color;

  double width;

  List<_im9ueh85.StrokePoint> points;

  String? fillData;

  /// Returns a shallow copy of this [StrokeInput]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StrokeInput copyWith({
    String? gestureId,
    String? clientStrokeId,
    String? color,
    double? width,
    List<_im9ueh85.StrokePoint>? points,
    String? fillData,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StrokeInput',
      'gestureId': gestureId,
      'clientStrokeId': clientStrokeId,
      'color': color,
      'width': width,
      'points': points.toJson(valueToJson: (v) => v.toJson()),
      if (fillData != null) 'fillData': fillData,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StrokeInput',
      'gestureId': gestureId,
      'clientStrokeId': clientStrokeId,
      'color': color,
      'width': width,
      'points': points.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (fillData != null) 'fillData': fillData,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StrokeInputImpl extends StrokeInput {
  _StrokeInputImpl({
    required String gestureId,
    required String clientStrokeId,
    required String color,
    required double width,
    required List<_im9ueh85.StrokePoint> points,
    String? fillData,
  }) : super._(
         gestureId: gestureId,
         clientStrokeId: clientStrokeId,
         color: color,
         width: width,
         points: points,
         fillData: fillData,
       );

  /// Returns a shallow copy of this [StrokeInput]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StrokeInput copyWith({
    String? gestureId,
    String? clientStrokeId,
    String? color,
    double? width,
    List<_im9ueh85.StrokePoint>? points,
    Object? fillData = _Undefined,
  }) {
    return StrokeInput(
      gestureId: gestureId ?? this.gestureId,
      clientStrokeId: clientStrokeId ?? this.clientStrokeId,
      color: color ?? this.color,
      width: width ?? this.width,
      points: points ?? this.points.map((e0) => e0.copyWith()).toList(),
      fillData: fillData is String? ? fillData : this.fillData,
    );
  }
}
