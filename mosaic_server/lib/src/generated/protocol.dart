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
import 'package:serverpod/protocol.dart' as _isp;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart'
    as _iacs;
import 'package:serverpod_auth_idp_server/serverpod_auth_idp_server.dart'
    as _iais;
import 'greetings/greeting.dart' as _izw8z7ou;
import 'room/created_room.dart' as _i7v7tb8j;
import 'room/drawing_event.dart' as _ihnq9ypz;
import 'room/drawing_event_type.dart' as _iizcvvbx;
import 'room/host_room_session.dart' as _i02rzcct;
import 'room/joined_room.dart' as _iobzbk4t;
import 'room/lobby_player.dart' as _idab5zy1;
import 'room/participant.dart' as _iqwax32o;
import 'room/player_assignment.dart' as _it3ejcfm;
import 'room/public_stroke.dart' as _i77wswjm;
import 'room/reveal_artist.dart' as _itqu0isw;
import 'room/reveal_event.dart' as _inhiv5wm;
import 'room/reveal_event_type.dart' as _icl5uum4;
import 'room/room.dart' as _iqvfhyvd;
import 'room/room_error_code.dart' as _ie698fbs;
import 'room/room_exception.dart' as _i3cltbf6;
import 'room/room_snapshot.dart' as _i67nw3n8;
import 'room/room_state.dart' as _ic3gisje;
import 'room/stroke.dart' as _ir8wjom8;
import 'room/stroke_input.dart' as _im9w90d3;
import 'room/stroke_point.dart' as _ia1epquo;
import 'room/undone_gesture.dart' as _i2qd93ap;
export 'greetings/greeting.dart';
export 'room/created_room.dart';
export 'room/drawing_event.dart';
export 'room/drawing_event_type.dart';
export 'room/host_room_session.dart';
export 'room/joined_room.dart';
export 'room/lobby_player.dart';
export 'room/participant.dart';
export 'room/player_assignment.dart';
export 'room/public_stroke.dart';
export 'room/reveal_artist.dart';
export 'room/reveal_event.dart';
export 'room/reveal_event_type.dart';
export 'room/room.dart';
export 'room/room_error_code.dart';
export 'room/room_exception.dart';
export 'room/room_snapshot.dart';
export 'room/room_state.dart';
export 'room/stroke.dart';
export 'room/stroke_input.dart';
export 'room/stroke_point.dart';
export 'room/undone_gesture.dart';

class Protocol extends _is.DatabaseSerializationManager
    implements _is.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._().._registerHostProtocols();

  @override
  _is.ProtocolDeserialization get deserializationMetadata =>
      _is.ProtocolDeserialization.cached(
        this,
        types: const [
          _is.getType<_izw8z7ou.Greeting>,
          _is.getType<_i7v7tb8j.CreatedRoom>,
          _is.getType<_ihnq9ypz.DrawingEvent>,
          _is.getType<_iizcvvbx.DrawingEventType>,
          _is.getType<_i02rzcct.HostRoomSession>,
          _is.getType<_iobzbk4t.JoinedRoom>,
          _is.getType<_idab5zy1.LobbyPlayer>,
          _is.getType<_iqwax32o.Participant>,
          _is.getType<_it3ejcfm.PlayerAssignment>,
          _is.getType<_i77wswjm.PublicStroke>,
          _is.getType<_itqu0isw.RevealArtist>,
          _is.getType<_inhiv5wm.RevealEvent>,
          _is.getType<_icl5uum4.RevealEventType>,
          _is.getType<_iqvfhyvd.Room>,
          _is.getType<_ie698fbs.RoomErrorCode>,
          _is.getType<_i3cltbf6.RoomException>,
          _is.getType<_i67nw3n8.RoomSnapshot>,
          _is.getType<_ic3gisje.RoomState>,
          _is.getType<_ir8wjom8.Stroke>,
          _is.getType<_im9w90d3.StrokeInput>,
          _is.getType<_ia1epquo.StrokePoint>,
          _is.getType<_i2qd93ap.UndoneGesture>,
          _is.getType<_izw8z7ou.Greeting?>,
          _is.getType<_i7v7tb8j.CreatedRoom?>,
          _is.getType<_ihnq9ypz.DrawingEvent?>,
          _is.getType<_iizcvvbx.DrawingEventType?>,
          _is.getType<_i02rzcct.HostRoomSession?>,
          _is.getType<_iobzbk4t.JoinedRoom?>,
          _is.getType<_idab5zy1.LobbyPlayer?>,
          _is.getType<_iqwax32o.Participant?>,
          _is.getType<_it3ejcfm.PlayerAssignment?>,
          _is.getType<_i77wswjm.PublicStroke?>,
          _is.getType<_itqu0isw.RevealArtist?>,
          _is.getType<_inhiv5wm.RevealEvent?>,
          _is.getType<_icl5uum4.RevealEventType?>,
          _is.getType<_iqvfhyvd.Room?>,
          _is.getType<_ie698fbs.RoomErrorCode?>,
          _is.getType<_i3cltbf6.RoomException?>,
          _is.getType<_i67nw3n8.RoomSnapshot?>,
          _is.getType<_ic3gisje.RoomState?>,
          _is.getType<_ir8wjom8.Stroke?>,
          _is.getType<_im9w90d3.StrokeInput?>,
          _is.getType<_ia1epquo.StrokePoint?>,
          _is.getType<_i2qd93ap.UndoneGesture?>,
          _is.getType<List<_ia1epquo.StrokePoint>>,
          _is.getType<List<_itqu0isw.RevealArtist>>,
          _is.getType<List<_itqu0isw.RevealArtist>?>,
          _is.getType<List<_idab5zy1.LobbyPlayer>>,
        ],
        modules: const [
          _iais.Protocol.new,
          _iacs.Protocol.new,
          _isp.Protocol.new,
        ],
        classNames: const [
          'Greeting',
          'CreatedRoom',
          'DrawingEvent',
          'DrawingEventType',
          'HostRoomSession',
          'JoinedRoom',
          'LobbyPlayer',
          'Participant',
          'PlayerAssignment',
          'PublicStroke',
          'RevealArtist',
          'RevealEvent',
          'RevealEventType',
          'Room',
          'RoomErrorCode',
          'RoomException',
          'RoomSnapshot',
          'RoomState',
          'Stroke',
          'StrokeInput',
          'StrokePoint',
          'UndoneGesture',
        ],
      );

  static List<_isp.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._iais.Protocol().getOwnTableDefinitions(),
    ..._iacs.Protocol().getOwnTableDefinitions(),
    ..._isp.Protocol.targetTableDefinitions,
  ];

  static List<_isp.TableDefinition> get _ownTableDefinitions => [
    _isp.TableDefinition(
      name: 'participant',
      dartName: 'Participant',
      schema: 'public',
      module: 'mosaic',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'roomId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'nickname',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'token',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'joinedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
        _isp.ColumnDefinition(
          name: 'tileIndex',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'participant_fk_0',
          columns: ['roomId'],
          referenceTable: 'room',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'participant_room_id_joined_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'joinedAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'participant_token_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'token',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'participant_room_tile_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'tileIndex',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'room',
      dartName: 'Room',
      schema: 'public',
      module: 'mosaic',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'joinCode',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'state',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:RoomState',
          columnDefault: '\'waiting\'',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
        _isp.ColumnDefinition(
          name: 'hostToken',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'imageKey',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'rows',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'cols',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'startedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'durationSeconds',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'endsAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'room__joinCode__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'joinCode',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'room_created_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'createdAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'stroke',
      dartName: 'Stroke',
      schema: 'public',
      module: 'mosaic',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'roomId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'participantId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'tileIndex',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'gestureId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
          columnDefault: '\'legacy\'',
        ),
        _isp.ColumnDefinition(
          name: 'clientStrokeId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'color',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'width',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: false,
          dartType: 'double',
        ),
        _isp.ColumnDefinition(
          name: 'points',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:StrokePoint>',
        ),
        _isp.ColumnDefinition(
          name: 'fillData',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'stroke_fk_0',
          columns: ['roomId'],
          referenceTable: 'room',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'stroke_fk_1',
          columns: ['participantId'],
          referenceTable: 'participant',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'stroke_room_tile_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'tileIndex',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'id',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'stroke_room_participant_gesture_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'participantId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'gestureId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'stroke_room_participant_client_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'participantId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'clientStrokeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'undone_gesture',
      dartName: 'UndoneGesture',
      schema: 'public',
      module: 'mosaic',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'roomId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'participantId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'gestureId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'undoneAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'undone_gesture_fk_0',
          columns: ['roomId'],
          referenceTable: 'room',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'undone_gesture_fk_1',
          columns: ['participantId'],
          referenceTable: 'participant',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'undone_gesture_unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'participantId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'gestureId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
  ];

  static String? getClassNameFromObjectJson(dynamic data) =>
      _is.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _is.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _is.DeserializationClassNameNotFoundException catch (_) {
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
    if (t == _iqwax32o.Participant) {
      return _iqwax32o.Participant.fromJson(data) as T;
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
    if (t == _iqvfhyvd.Room) {
      return _iqvfhyvd.Room.fromJson(data) as T;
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
    if (t == _ir8wjom8.Stroke) {
      return _ir8wjom8.Stroke.fromJson(data) as T;
    }
    if (t == _im9w90d3.StrokeInput) {
      return _im9w90d3.StrokeInput.fromJson(data) as T;
    }
    if (t == _ia1epquo.StrokePoint) {
      return _ia1epquo.StrokePoint.fromJson(data) as T;
    }
    if (t == _i2qd93ap.UndoneGesture) {
      return _i2qd93ap.UndoneGesture.fromJson(data) as T;
    }
    if (t == _is.getType<_izw8z7ou.Greeting?>()) {
      return (data != null ? _izw8z7ou.Greeting.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7v7tb8j.CreatedRoom?>()) {
      return (data != null ? _i7v7tb8j.CreatedRoom.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihnq9ypz.DrawingEvent?>()) {
      return (data != null ? _ihnq9ypz.DrawingEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iizcvvbx.DrawingEventType?>()) {
      return (data != null ? _iizcvvbx.DrawingEventType.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i02rzcct.HostRoomSession?>()) {
      return (data != null ? _i02rzcct.HostRoomSession.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iobzbk4t.JoinedRoom?>()) {
      return (data != null ? _iobzbk4t.JoinedRoom.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idab5zy1.LobbyPlayer?>()) {
      return (data != null ? _idab5zy1.LobbyPlayer.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqwax32o.Participant?>()) {
      return (data != null ? _iqwax32o.Participant.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_it3ejcfm.PlayerAssignment?>()) {
      return (data != null ? _it3ejcfm.PlayerAssignment.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i77wswjm.PublicStroke?>()) {
      return (data != null ? _i77wswjm.PublicStroke.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_itqu0isw.RevealArtist?>()) {
      return (data != null ? _itqu0isw.RevealArtist.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_inhiv5wm.RevealEvent?>()) {
      return (data != null ? _inhiv5wm.RevealEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_icl5uum4.RevealEventType?>()) {
      return (data != null ? _icl5uum4.RevealEventType.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqvfhyvd.Room?>()) {
      return (data != null ? _iqvfhyvd.Room.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie698fbs.RoomErrorCode?>()) {
      return (data != null ? _ie698fbs.RoomErrorCode.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3cltbf6.RoomException?>()) {
      return (data != null ? _i3cltbf6.RoomException.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i67nw3n8.RoomSnapshot?>()) {
      return (data != null ? _i67nw3n8.RoomSnapshot.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ic3gisje.RoomState?>()) {
      return (data != null ? _ic3gisje.RoomState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ir8wjom8.Stroke?>()) {
      return (data != null ? _ir8wjom8.Stroke.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_im9w90d3.StrokeInput?>()) {
      return (data != null ? _im9w90d3.StrokeInput.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ia1epquo.StrokePoint?>()) {
      return (data != null ? _ia1epquo.StrokePoint.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2qd93ap.UndoneGesture?>()) {
      return (data != null ? _i2qd93ap.UndoneGesture.fromJson(data) : null)
          as T;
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
    if (t == _is.getType<List<_itqu0isw.RevealArtist>?>()) {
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
      } on _is.DeserializationTypeNotFoundException catch (_) {}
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
      _iqwax32o.Participant => 'Participant',
      _it3ejcfm.PlayerAssignment => 'PlayerAssignment',
      _i77wswjm.PublicStroke => 'PublicStroke',
      _itqu0isw.RevealArtist => 'RevealArtist',
      _inhiv5wm.RevealEvent => 'RevealEvent',
      _icl5uum4.RevealEventType => 'RevealEventType',
      _iqvfhyvd.Room => 'Room',
      _ie698fbs.RoomErrorCode => 'RoomErrorCode',
      _i3cltbf6.RoomException => 'RoomException',
      _i67nw3n8.RoomSnapshot => 'RoomSnapshot',
      _ic3gisje.RoomState => 'RoomState',
      _ir8wjom8.Stroke => 'Stroke',
      _im9w90d3.StrokeInput => 'StrokeInput',
      _ia1epquo.StrokePoint => 'StrokePoint',
      _i2qd93ap.UndoneGesture => 'UndoneGesture',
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
      case _iqwax32o.Participant():
        return 'Participant';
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
      case _iqvfhyvd.Room():
        return 'Room';
      case _ie698fbs.RoomErrorCode():
        return 'RoomErrorCode';
      case _i3cltbf6.RoomException():
        return 'RoomException';
      case _i67nw3n8.RoomSnapshot():
        return 'RoomSnapshot';
      case _ic3gisje.RoomState():
        return 'RoomState';
      case _ir8wjom8.Stroke():
        return 'Stroke';
      case _im9w90d3.StrokeInput():
        return 'StrokeInput';
      case _ia1epquo.StrokePoint():
        return 'StrokePoint';
      case _i2qd93ap.UndoneGesture():
        return 'UndoneGesture';
    }
    className = _iais.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_idp.$className';
    }
    className = _iacs.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_core.$className';
    }
    className = _isp.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.') ? className : 'serverpod.$className';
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
    if (dataClassName == 'Participant') {
      return deserialize<_iqwax32o.Participant>(data['data']);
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
    if (dataClassName == 'Room') {
      return deserialize<_iqvfhyvd.Room>(data['data']);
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
    if (dataClassName == 'Stroke') {
      return deserialize<_ir8wjom8.Stroke>(data['data']);
    }
    if (dataClassName == 'StrokeInput') {
      return deserialize<_im9w90d3.StrokeInput>(data['data']);
    }
    if (dataClassName == 'StrokePoint') {
      return deserialize<_ia1epquo.StrokePoint>(data['data']);
    }
    if (dataClassName == 'UndoneGesture') {
      return deserialize<_i2qd93ap.UndoneGesture>(data['data']);
    }
    if (dataClassName.startsWith('serverpod_auth_idp.')) {
      return _iais.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(19),
      });
    }
    if (dataClassName.startsWith('serverpod_auth_core.')) {
      return _iacs.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(20),
      });
    }
    if (dataClassName.startsWith('serverpod.')) {
      return _isp.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(10),
      });
    }
    return super.deserializeByClassName(data);
  }

  void _registerHostProtocols() {
    _iais.Protocol().registerHostProtocol('mosaic', this);
    _iacs.Protocol().registerHostProtocol('mosaic', this);
  }

  @override
  _is.Table? getTableForType(Type t) {
    {
      var table = _iais.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    {
      var table = _iacs.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    {
      var table = _isp.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    switch (t) {
      case _iqwax32o.Participant:
        return _iqwax32o.Participant.t;
      case _iqvfhyvd.Room:
        return _iqvfhyvd.Room.t;
      case _ir8wjom8.Stroke:
        return _ir8wjom8.Stroke.t;
      case _i2qd93ap.UndoneGesture:
        return _i2qd93ap.UndoneGesture.t;
    }
    return null;
  }

  @override
  List<_isp.TableDefinition> getTargetTableDefinitions() =>
      targetTableDefinitions;

  @override
  List<_isp.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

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
      return _iais.Protocol().mapRecordToJson(record);
    } catch (_) {}
    try {
      return _iacs.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
