/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_auth_core_client/serverpod_auth_core_client.dart'
    as _iacc;
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    as _iaic;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'greetings/greeting.dart' as _izw8z7ou;
import 'room/created_room.dart' as _i7v7tb8j;
import 'room/drawing_event.dart' as _ihnq9ypz;
import 'room/drawing_event_type.dart' as _iizcvvbx;
import 'room/host_room_session.dart' as _i02rzcct;
import 'room/joined_room.dart' as _iobzbk4t;
import 'room/lobby_player.dart' as _idab5zy1;
import 'room/player_assignment.dart' as _it3ejcfm;
import 'room/public_stroke.dart' as _i77wswjm;
import 'room/reveal_artist.dart' as _itqu0isw;
import 'room/reveal_event.dart' as _inhiv5wm;
import 'room/reveal_event_type.dart' as _icl5uum4;
import 'room/room_error_code.dart' as _ie698fbs;
import 'room/room_exception.dart' as _i3cltbf6;
import 'room/room_snapshot.dart' as _i67nw3n8;
import 'room/room_state.dart' as _ic3gisje;
import 'room/stroke_input.dart' as _im9w90d3;
import 'room/stroke_point.dart' as _ia1epquo;
export 'greetings/greeting.dart';
export 'room/created_room.dart';
export 'room/drawing_event.dart';
export 'room/drawing_event_type.dart';
export 'room/host_room_session.dart';
export 'room/joined_room.dart';
export 'room/lobby_player.dart';
export 'room/player_assignment.dart';
export 'room/public_stroke.dart';
export 'room/reveal_artist.dart';
export 'room/reveal_event.dart';
export 'room/reveal_event_type.dart';
export 'room/room_error_code.dart';
export 'room/room_exception.dart';
export 'room/room_snapshot.dart';
export 'room/room_state.dart';
export 'room/stroke_input.dart';
export 'room/stroke_point.dart';
export 'client.dart';

class Protocol extends _isc.SerializationManager
    implements _isc.ProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._().._registerHostProtocols();

  @override
  _isc.ProtocolDeserialization get deserializationMetadata =>
      _isc.ProtocolDeserialization.cached(
        this,
        types: const [
          _isc.getType<_izw8z7ou.Greeting>,
          _isc.getType<_i7v7tb8j.CreatedRoom>,
          _isc.getType<_ihnq9ypz.DrawingEvent>,
          _isc.getType<_iizcvvbx.DrawingEventType>,
          _isc.getType<_i02rzcct.HostRoomSession>,
          _isc.getType<_iobzbk4t.JoinedRoom>,
          _isc.getType<_idab5zy1.LobbyPlayer>,
          _isc.getType<_it3ejcfm.PlayerAssignment>,
          _isc.getType<_i77wswjm.PublicStroke>,
          _isc.getType<_itqu0isw.RevealArtist>,
          _isc.getType<_inhiv5wm.RevealEvent>,
          _isc.getType<_icl5uum4.RevealEventType>,
          _isc.getType<_ie698fbs.RoomErrorCode>,
          _isc.getType<_i3cltbf6.RoomException>,
          _isc.getType<_i67nw3n8.RoomSnapshot>,
          _isc.getType<_ic3gisje.RoomState>,
          _isc.getType<_im9w90d3.StrokeInput>,
          _isc.getType<_ia1epquo.StrokePoint>,
          _isc.getType<_izw8z7ou.Greeting?>,
          _isc.getType<_i7v7tb8j.CreatedRoom?>,
          _isc.getType<_ihnq9ypz.DrawingEvent?>,
          _isc.getType<_iizcvvbx.DrawingEventType?>,
          _isc.getType<_i02rzcct.HostRoomSession?>,
          _isc.getType<_iobzbk4t.JoinedRoom?>,
          _isc.getType<_idab5zy1.LobbyPlayer?>,
          _isc.getType<_it3ejcfm.PlayerAssignment?>,
          _isc.getType<_i77wswjm.PublicStroke?>,
          _isc.getType<_itqu0isw.RevealArtist?>,
          _isc.getType<_inhiv5wm.RevealEvent?>,
          _isc.getType<_icl5uum4.RevealEventType?>,
          _isc.getType<_ie698fbs.RoomErrorCode?>,
          _isc.getType<_i3cltbf6.RoomException?>,
          _isc.getType<_i67nw3n8.RoomSnapshot?>,
          _isc.getType<_ic3gisje.RoomState?>,
          _isc.getType<_im9w90d3.StrokeInput?>,
          _isc.getType<_ia1epquo.StrokePoint?>,
          _isc.getType<List<_ia1epquo.StrokePoint>>,
          _isc.getType<List<_itqu0isw.RevealArtist>>,
          _isc.getType<List<_itqu0isw.RevealArtist>?>,
          _isc.getType<List<_idab5zy1.LobbyPlayer>>,
        ],
        modules: const [
          _iaic.Protocol.new,
          _iacc.Protocol.new,
        ],
        classNames: const [
          'Greeting',
          'CreatedRoom',
          'DrawingEvent',
          'DrawingEventType',
          'HostRoomSession',
          'JoinedRoom',
          'LobbyPlayer',
          'PlayerAssignment',
          'PublicStroke',
          'RevealArtist',
          'RevealEvent',
          'RevealEventType',
          'RoomErrorCode',
          'RoomException',
          'RoomSnapshot',
          'RoomState',
          'StrokeInput',
          'StrokePoint',
        ],
      );

  static String? getClassNameFromObjectJson(dynamic data) =>
      _isc.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _isc.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _izw8z7ou.Greeting) {
      return _izw8z7ou.Greeting.fromJson(data) as T;
    }
    if (t == _i7v7tb8j.CreatedRoom) {
      return _i7v7tb8j.CreatedRoom.fromJson(data) as T;
    }
    if (t == _ihnq9ypz.DrawingEvent) {
      return _ihnq9ypz.DrawingEvent.fromJson(data) as T;
    }
    if (t == _iizcvvbx.DrawingEventType) {
      return _iizcvvbx.DrawingEventType.fromJson(data) as T;
    }
    if (t == _i02rzcct.HostRoomSession) {
      return _i02rzcct.HostRoomSession.fromJson(data) as T;
    }
    if (t == _iobzbk4t.JoinedRoom) {
      return _iobzbk4t.JoinedRoom.fromJson(data) as T;
    }
    if (t == _idab5zy1.LobbyPlayer) {
      return _idab5zy1.LobbyPlayer.fromJson(data) as T;
    }
    if (t == _it3ejcfm.PlayerAssignment) {
      return _it3ejcfm.PlayerAssignment.fromJson(data) as T;
    }
    if (t == _i77wswjm.PublicStroke) {
      return _i77wswjm.PublicStroke.fromJson(data) as T;
    }
    if (t == _itqu0isw.RevealArtist) {
      return _itqu0isw.RevealArtist.fromJson(data) as T;
    }
    if (t == _inhiv5wm.RevealEvent) {
      return _inhiv5wm.RevealEvent.fromJson(data) as T;
    }
    if (t == _icl5uum4.RevealEventType) {
      return _icl5uum4.RevealEventType.fromJson(data) as T;
    }
    if (t == _ie698fbs.RoomErrorCode) {
      return _ie698fbs.RoomErrorCode.fromJson(data) as T;
    }
    if (t == _i3cltbf6.RoomException) {
      return _i3cltbf6.RoomException.fromJson(data) as T;
    }
    if (t == _i67nw3n8.RoomSnapshot) {
      return _i67nw3n8.RoomSnapshot.fromJson(data) as T;
    }
    if (t == _ic3gisje.RoomState) {
      return _ic3gisje.RoomState.fromJson(data) as T;
    }
    if (t == _im9w90d3.StrokeInput) {
      return _im9w90d3.StrokeInput.fromJson(data) as T;
    }
    if (t == _ia1epquo.StrokePoint) {
      return _ia1epquo.StrokePoint.fromJson(data) as T;
    }
    if (t == _isc.getType<_izw8z7ou.Greeting?>()) {
      return (data != null ? _izw8z7ou.Greeting.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i7v7tb8j.CreatedRoom?>()) {
      return (data != null ? _i7v7tb8j.CreatedRoom.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ihnq9ypz.DrawingEvent?>()) {
      return (data != null ? _ihnq9ypz.DrawingEvent.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iizcvvbx.DrawingEventType?>()) {
      return (data != null ? _iizcvvbx.DrawingEventType.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i02rzcct.HostRoomSession?>()) {
      return (data != null ? _i02rzcct.HostRoomSession.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iobzbk4t.JoinedRoom?>()) {
      return (data != null ? _iobzbk4t.JoinedRoom.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_idab5zy1.LobbyPlayer?>()) {
      return (data != null ? _idab5zy1.LobbyPlayer.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_it3ejcfm.PlayerAssignment?>()) {
      return (data != null ? _it3ejcfm.PlayerAssignment.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i77wswjm.PublicStroke?>()) {
      return (data != null ? _i77wswjm.PublicStroke.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_itqu0isw.RevealArtist?>()) {
      return (data != null ? _itqu0isw.RevealArtist.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_inhiv5wm.RevealEvent?>()) {
      return (data != null ? _inhiv5wm.RevealEvent.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_icl5uum4.RevealEventType?>()) {
      return (data != null ? _icl5uum4.RevealEventType.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ie698fbs.RoomErrorCode?>()) {
      return (data != null ? _ie698fbs.RoomErrorCode.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i3cltbf6.RoomException?>()) {
      return (data != null ? _i3cltbf6.RoomException.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i67nw3n8.RoomSnapshot?>()) {
      return (data != null ? _i67nw3n8.RoomSnapshot.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ic3gisje.RoomState?>()) {
      return (data != null ? _ic3gisje.RoomState.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_im9w90d3.StrokeInput?>()) {
      return (data != null ? _im9w90d3.StrokeInput.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ia1epquo.StrokePoint?>()) {
      return (data != null ? _ia1epquo.StrokePoint.fromJson(data) : null) as T;
    }
    if (t == List<_ia1epquo.StrokePoint>) {
      return (data as List)
              .map((e) => deserialize<_ia1epquo.StrokePoint>(e))
              .toList()
          as T;
    }
    if (t == List<_itqu0isw.RevealArtist>) {
      return (data as List)
              .map((e) => deserialize<_itqu0isw.RevealArtist>(e))
              .toList()
          as T;
    }
    if (t == _isc.getType<List<_itqu0isw.RevealArtist>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_itqu0isw.RevealArtist>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_idab5zy1.LobbyPlayer>) {
      return (data as List)
              .map((e) => deserialize<_idab5zy1.LobbyPlayer>(e))
              .toList()
          as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _isc.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _izw8z7ou.Greeting => 'Greeting',
      _i7v7tb8j.CreatedRoom => 'CreatedRoom',
      _ihnq9ypz.DrawingEvent => 'DrawingEvent',
      _iizcvvbx.DrawingEventType => 'DrawingEventType',
      _i02rzcct.HostRoomSession => 'HostRoomSession',
      _iobzbk4t.JoinedRoom => 'JoinedRoom',
      _idab5zy1.LobbyPlayer => 'LobbyPlayer',
      _it3ejcfm.PlayerAssignment => 'PlayerAssignment',
      _i77wswjm.PublicStroke => 'PublicStroke',
      _itqu0isw.RevealArtist => 'RevealArtist',
      _inhiv5wm.RevealEvent => 'RevealEvent',
      _icl5uum4.RevealEventType => 'RevealEventType',
      _ie698fbs.RoomErrorCode => 'RoomErrorCode',
      _i3cltbf6.RoomException => 'RoomException',
      _i67nw3n8.RoomSnapshot => 'RoomSnapshot',
      _ic3gisje.RoomState => 'RoomState',
      _im9w90d3.StrokeInput => 'StrokeInput',
      _ia1epquo.StrokePoint => 'StrokePoint',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst('mosaic.', '');
    }

    switch (data) {
      case _izw8z7ou.Greeting():
        return 'Greeting';
      case _i7v7tb8j.CreatedRoom():
        return 'CreatedRoom';
      case _ihnq9ypz.DrawingEvent():
        return 'DrawingEvent';
      case _iizcvvbx.DrawingEventType():
        return 'DrawingEventType';
      case _i02rzcct.HostRoomSession():
        return 'HostRoomSession';
      case _iobzbk4t.JoinedRoom():
        return 'JoinedRoom';
      case _idab5zy1.LobbyPlayer():
        return 'LobbyPlayer';
      case _it3ejcfm.PlayerAssignment():
        return 'PlayerAssignment';
      case _i77wswjm.PublicStroke():
        return 'PublicStroke';
      case _itqu0isw.RevealArtist():
        return 'RevealArtist';
      case _inhiv5wm.RevealEvent():
        return 'RevealEvent';
      case _icl5uum4.RevealEventType():
        return 'RevealEventType';
      case _ie698fbs.RoomErrorCode():
        return 'RoomErrorCode';
      case _i3cltbf6.RoomException():
        return 'RoomException';
      case _i67nw3n8.RoomSnapshot():
        return 'RoomSnapshot';
      case _ic3gisje.RoomState():
        return 'RoomState';
      case _im9w90d3.StrokeInput():
        return 'StrokeInput';
      case _ia1epquo.StrokePoint():
        return 'StrokePoint';
    }
    className = _iaic.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_idp.$className';
    }
    className = _iacc.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_core.$className';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'Greeting') {
      return deserialize<_izw8z7ou.Greeting>(data['data']);
    }
    if (dataClassName == 'CreatedRoom') {
      return deserialize<_i7v7tb8j.CreatedRoom>(data['data']);
    }
    if (dataClassName == 'DrawingEvent') {
      return deserialize<_ihnq9ypz.DrawingEvent>(data['data']);
    }
    if (dataClassName == 'DrawingEventType') {
      return deserialize<_iizcvvbx.DrawingEventType>(data['data']);
    }
    if (dataClassName == 'HostRoomSession') {
      return deserialize<_i02rzcct.HostRoomSession>(data['data']);
    }
    if (dataClassName == 'JoinedRoom') {
      return deserialize<_iobzbk4t.JoinedRoom>(data['data']);
    }
    if (dataClassName == 'LobbyPlayer') {
      return deserialize<_idab5zy1.LobbyPlayer>(data['data']);
    }
    if (dataClassName == 'PlayerAssignment') {
      return deserialize<_it3ejcfm.PlayerAssignment>(data['data']);
    }
    if (dataClassName == 'PublicStroke') {
      return deserialize<_i77wswjm.PublicStroke>(data['data']);
    }
    if (dataClassName == 'RevealArtist') {
      return deserialize<_itqu0isw.RevealArtist>(data['data']);
    }
    if (dataClassName == 'RevealEvent') {
      return deserialize<_inhiv5wm.RevealEvent>(data['data']);
    }
    if (dataClassName == 'RevealEventType') {
      return deserialize<_icl5uum4.RevealEventType>(data['data']);
    }
    if (dataClassName == 'RoomErrorCode') {
      return deserialize<_ie698fbs.RoomErrorCode>(data['data']);
    }
    if (dataClassName == 'RoomException') {
      return deserialize<_i3cltbf6.RoomException>(data['data']);
    }
    if (dataClassName == 'RoomSnapshot') {
      return deserialize<_i67nw3n8.RoomSnapshot>(data['data']);
    }
    if (dataClassName == 'RoomState') {
      return deserialize<_ic3gisje.RoomState>(data['data']);
    }
    if (dataClassName == 'StrokeInput') {
      return deserialize<_im9w90d3.StrokeInput>(data['data']);
    }
    if (dataClassName == 'StrokePoint') {
      return deserialize<_ia1epquo.StrokePoint>(data['data']);
    }
    if (dataClassName.startsWith('serverpod_auth_idp.')) {
      return _iaic.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(19),
      });
    }
    if (dataClassName.startsWith('serverpod_auth_core.')) {
      return _iacc.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(20),
      });
    }
    return super.deserializeByClassName(data);
  }

  void _registerHostProtocols() {
    _iaic.Protocol().registerHostProtocol('mosaic', this);
    _iacc.Protocol().registerHostProtocol('mosaic', this);
  }

  @override
  String getModuleName() => 'mosaic';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _iaic.Protocol().mapRecordToJson(record);
    } catch (_) {}
    try {
      return _iacc.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
