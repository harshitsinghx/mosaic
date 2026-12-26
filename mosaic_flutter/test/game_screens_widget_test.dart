import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/config/app_config.dart';
import 'package:mosaic/config/game_pictures.dart';
import 'package:mosaic/config/image_pixel_sampler.dart';
import 'package:mosaic/main.dart';
import 'package:mosaic/screens/host_game_screen.dart';
import 'package:mosaic/screens/host_lobby_screen.dart';
import 'package:mosaic/screens/player_tile_screen.dart';
import 'package:mosaic/screens/reveal_screen.dart';
import 'package:mosaic/widgets/picture_tile_view.dart';
import 'package:mosaic/state/drawing_provider.dart';
import 'package:mosaic/state/reveal_provider.dart';
import 'package:mosaic/state/room_providers.dart';
import 'package:mosaic/state/session_storage.dart';
import 'package:mosaic/state/session_storage_backend.dart';
import 'package:mosaic/theme/mosaic_theme.dart';
import 'package:mosaic/widgets/countdown_pill.dart';
import 'package:mosaic/widgets/mosaic_surface.dart';
import 'package:mosaic/widgets/stroke_canvas.dart';
import 'package:mosaic_client/mosaic_client.dart';

class _FakeLobbyNotifier extends LobbyNotifier {
  _FakeLobbyNotifier(super.joinCode, this._initial);
  final LobbyState _initial;

  @override
  LobbyState build() => _initial;

  @override
  void retry() {}
}

class _FakeDrawingNotifier extends DrawingNotifier {
  _FakeDrawingNotifier(super.streamKey, this._initial);
  final DrawingState _initial;

  @override
  DrawingState build() => _initial;

  @override
  void retry() {}
}

class _FakeRevealNotifier extends RevealNotifier {
  _FakeRevealNotifier(super.streamKey, this._initial);
  final RevealState _initial;

  @override
  RevealState build() => _initial;

  @override
  void retry() {}
}

class _FakeEndpointRoom extends Fake implements EndpointRoom {
  _FakeEndpointRoom({this.assignment});

  final PlayerAssignment? assignment;
  final List<String> getMyTileCalls = [];
  int addStrokeCalls = 0;

  @override
  Future<PlayerAssignment> getMyTile(String code, String playerToken) async {
    getMyTileCalls.add('$code:$playerToken');
    return assignment!;
  }

  @override
  Future<PublicStroke?> addStroke(
    String code,
    String playerToken,
    StrokeInput stroke,
  ) async {
    addStrokeCalls++;
    return null;
  }
}

class _FakeClient extends Fake implements Client {
  _FakeClient(this.room);

  @override
  final EndpointRoom room;
}

RoomSnapshot _makeSnapshot({
  required int rows,
  required int cols,
  required int playerCount,
}) {
  final now = DateTime.now().toUtc();
  final players = List.generate(
    playerCount,
    (i) => LobbyPlayer(
      id: i + 1,
      nickname: 'Player${i + 1}',
      joinedAt: now,
      tileIndex: i,
    ),
  );
  return RoomSnapshot(
    joinCode: 'ABC234',
    state: RoomState.live,
    players: players,
    playerCount: players.length,
    imageKey: 'sunset_lighthouse',
    rows: rows,
    cols: cols,
    startedAt: now,
    durationSeconds: 90,
    endsAt: now.add(const Duration(seconds: 90)),
    serverNow: now,
  );
}

PlayerAssignment _makeAssignment() {
  final now = DateTime.now().toUtc();
  return PlayerAssignment(
    joinCode: 'ABC234',
    state: RoomState.live,
    nickname: 'Alice',
    joinedAt: now,
    imageKey: 'sunset_lighthouse',
    rows: 2,
    cols: 2,
    tileIndex: 0,
    isSpectator: false,
    durationSeconds: 90,
    endsAt: now.add(const Duration(seconds: 90)),
    serverNow: now,
  );
}

PublicStroke _makePublicStroke({
  required int id,
  required int tileIndex,
  required String gestureId,
  required String clientStrokeId,
  String color = '#E85A46',
}) => PublicStroke(
  id: id,
  tileIndex: tileIndex,
  gestureId: gestureId,
  clientStrokeId: clientStrokeId,
  color: color,
  width: 0.052,
  points: [StrokePoint(x: 0.2, y: 0.5), StrokePoint(x: 0.8, y: 0.5)],
  createdAt: DateTime.now().toUtc(),
);

void main() {
  testWidgets('CountdownPill mounts without LateInitializationError', (
    tester,
  ) async {
    final endsAt = DateTime.now().toUtc().add(const Duration(seconds: 60));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMosaicTheme(),
        home: Scaffold(
          body: CountdownPill(endsAt: endsAt, serverOffset: Duration.zero),
        ),
      ),
    );
    expect(find.textContaining(':'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'TileStrokePainter erases with transparent alpha so guide stays visible',
    () async {
      const size = ui.Size(100, 100);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      // Draw horizontal coral line across y=50, then erase right half at (70, 50).
      final painter = TileStrokePainter(
        strokes: [
          RenderStroke(
            key: '0:brush',
            gestureId: 'g1',
            color: '#E85A46',
            width: 0.2,
            points: [StrokePoint(x: 0.1, y: 0.5), StrokePoint(x: 0.9, y: 0.5)],
          ),
          RenderStroke(
            key: '0:eraser',
            gestureId: 'g2',
            color: 'eraser',
            width: 0.25,
            points: [StrokePoint(x: 0.7, y: 0.5)],
          ),
        ],
      );
      painter.paint(canvas, size);

      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 100);
      final byteData = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;

      int alphaAt(int x, int y) => byteData.getUint8((y * 100 + x) * 4 + 3);

      // Un-erased brush pixel is opaque; erased pixel is transparent (alpha 0).
      expect(alphaAt(30, 50), 255);
      expect(alphaAt(70, 50), 0);
      image.dispose();
    },
  );

  test(
    'DrawingNotifier undoGesture removes whole gesture and ignores late segments',
    () {
      const key = (joinCode: 'ABC234', token: 'p1-tok');
      final container = ProviderContainer(
        overrides: [
          drawingProvider(key).overrideWith(
            () => _FakeDrawingNotifier(
              key,
              const DrawingState(status: LobbyStatusKind.live),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(drawingProvider(key).notifier);
      notifier.recordStroke(
        _makePublicStroke(
          id: 1,
          tileIndex: 0,
          gestureId: 'g1',
          clientStrokeId: 'g1_0',
        ),
      );
      notifier.recordStroke(
        _makePublicStroke(
          id: 2,
          tileIndex: 0,
          gestureId: 'g2',
          clientStrokeId: 'g2_0',
        ),
      );
      notifier.recordStroke(
        _makePublicStroke(
          id: 3,
          tileIndex: 0,
          gestureId: 'g2',
          clientStrokeId: 'g2_1',
        ),
      );

      expect(
        container.read(drawingProvider(key)).lastGestureIdForTile(0),
        'g2',
      );
      notifier.undoGesture(0, 'g2');
      expect(
        container.read(drawingProvider(key)).lastGestureIdForTile(0),
        'g1',
      );
      expect(
        container
            .read(drawingProvider(key))
            .strokesForTile(0)
            .map((s) => s.clientStrokeId)
            .toList(),
        ['g1_0'],
      );

      // Late segment for g2 arriving after undo is ignored.
      notifier.recordStroke(
        _makePublicStroke(
          id: 4,
          tileIndex: 0,
          gestureId: 'g2',
          clientStrokeId: 'g2_2',
        ),
      );
      expect(
        container
            .read(drawingProvider(key))
            .strokesForTile(0)
            .map((s) => s.clientStrokeId)
            .toList(),
        ['g1_0'],
      );
    },
  );

  test(
    'DrawingNotifier orders out-of-order pipelined segments and caches unchanged tiles',
    () {
      const key = (joinCode: 'ABC234', token: 'host-tok');
      final container = ProviderContainer(
        overrides: [
          drawingProvider(key).overrideWith(
            () => _FakeDrawingNotifier(
              key,
              const DrawingState(status: LobbyStatusKind.live),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(drawingProvider(key).notifier);

      // Record baseline stroke on tile 1 and capture its cached RenderStroke list.
      notifier.recordStroke(
        _makePublicStroke(
          id: 1,
          tileIndex: 1,
          gestureId: 't1g1',
          clientStrokeId: 't1g1_0',
        ),
      );
      final tile1Before = container
          .read(drawingProvider(key))
          .renderStrokesForTile(1);

      // Record pipelined segments on tile 0 out of order, plus another gesture.
      notifier.recordStroke(
        _makePublicStroke(
          id: 2,
          tileIndex: 0,
          gestureId: 'g1',
          clientStrokeId: 'g1_2',
        ),
      );
      notifier.recordStroke(
        _makePublicStroke(
          id: 3,
          tileIndex: 0,
          gestureId: 'g2',
          clientStrokeId: 'g2_0',
        ),
      );
      notifier.recordStroke(
        _makePublicStroke(
          id: 4,
          tileIndex: 0,
          gestureId: 'g1',
          clientStrokeId: 'g1_10',
        ),
      );
      notifier.recordStroke(
        _makePublicStroke(
          id: 5,
          tileIndex: 0,
          gestureId: 'g1',
          clientStrokeId: 'g1_1',
        ),
      );
      notifier.recordStroke(
        _makePublicStroke(
          id: 6,
          tileIndex: 0,
          gestureId: 'g1',
          clientStrokeId: 'g1_0',
        ),
      );

      final state = container.read(drawingProvider(key));
      expect(
        state.strokesForTile(0).map((s) => s.clientStrokeId).toList(),
        ['g1_0', 'g1_1', 'g1_2', 'g1_10', 'g2_0'],
      );
      expect(
        state.renderStrokesForTile(0).map((s) => s.key).toList(),
        ['0:g1_0', '0:g1_1', '0:g1_2', '0:g1_10', '0:g2_0'],
      );

      // Updating tile 0 MUST leave tile 1's cached list reference identical.
      final tile1After = state.renderStrokesForTile(1);
      expect(identical(tile1Before, tile1After), isTrue);
      // Out-of-order insert bumped tile 0's cacheEpoch; tile 1 stays at 0.
      expect(state.cacheEpochForTile(0), greaterThan(0));
      expect(state.cacheEpochForTile(1), 0);
    },
  );

  test(
    'TileStrokeLayerCache paints incrementally, preserves eraser transparency, and rebuilds on epoch change',
    () async {
      final cache = TileStrokeLayerCache();
      addTearDown(cache.dispose);

      // 1) Initial brush line across y=50.
      final brush = RenderStroke(
        key: '0:g1_0',
        gestureId: 'g1',
        color: '#E85A46',
        width: 0.2,
        points: [StrokePoint(x: 0.1, y: 0.5), StrokePoint(x: 0.9, y: 0.5)],
      );
      cache.update(strokes: [brush], width: 100, height: 100, cacheEpoch: 0);
      expect(cache.bakedCount, 1);

      // 2) Incrementally append eraser at (70, 50) without bumping epoch.
      final eraser = RenderStroke(
        key: '0:g2_0',
        gestureId: 'g2',
        color: 'eraser',
        width: 0.25,
        points: [StrokePoint(x: 0.7, y: 0.5)],
      );
      cache.update(
        strokes: [brush, eraser],
        width: 100,
        height: 100,
        cacheEpoch: 0,
      );
      expect(cache.bakedCount, 2);

      var bytes = (await cache.image!.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      expect(
        bytes.getUint8((50 * 100 + 30) * 4 + 3),
        255,
      ); // brush stays opaque
      expect(
        bytes.getUint8((50 * 100 + 70) * 4 + 3),
        0,
      ); // erased -> transparent

      // 3) Undo eraser (epoch bumped) -> pixel at (70, 50) is opaque again!
      cache.update(strokes: [brush], width: 100, height: 100, cacheEpoch: 1);
      bytes = (await cache.image!.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      expect(bytes.getUint8((50 * 100 + 70) * 4 + 3), 255);
    },
  );

  testWidgets(
    'MosaicApp started with matching ?code= and saved player session resumes tile',
    (tester) async {
      final backend = InMemorySessionStorageBackend();
      SessionStorage.setBackendForTest(backend);
      await SessionStorage.savePlayer(
        joinCode: 'ABC234',
        playerToken: 'p1-tok',
        nickname: 'Alice',
      );

      final fakeRoom = _FakeEndpointRoom(assignment: _makeAssignment());
      final fakeClient = _FakeClient(fakeRoom);
      final snapshot = _makeSnapshot(rows: 2, cols: 2, playerCount: 2);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('resume-matching-code'),
          overrides: [
            serverClientProvider.overrideWithValue(fakeClient),
            lobbyProvider('ABC234').overrideWith(
              () => _FakeLobbyNotifier(
                'ABC234',
                LobbyState(
                  joinCode: 'ABC234',
                  status: LobbyStatusKind.live,
                  snapshot: snapshot,
                ),
              ),
            ),
            drawingProvider(
              (joinCode: 'ABC234', token: 'p1-tok'),
            ).overrideWith(
              () => _FakeDrawingNotifier(
                (joinCode: 'ABC234', token: 'p1-tok'),
                const DrawingState(status: LobbyStatusKind.live),
              ),
            ),
          ],
          child: const MosaicApp(initialJoinCode: 'ABC234'),
        ),
      );
      // Let async SessionStorage.load() + getMyTile() resolve and rebuild.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(fakeRoom.getMyTileCalls, ['ABC234:p1-tok']);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('ROW 1 • COL 1'), findsOneWidget);
      expect(find.text('Join a Room'), findsNothing);
      expect(find.text('Pick'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MosaicApp started with different ?code= and saved session opens Join form',
    (tester) async {
      final backend = InMemorySessionStorageBackend();
      SessionStorage.setBackendForTest(backend);
      await SessionStorage.savePlayer(
        joinCode: 'ABC234',
        playerToken: 'p1-tok',
        nickname: 'Alice',
      );

      final fakeRoom = _FakeEndpointRoom(assignment: _makeAssignment());
      final fakeClient = _FakeClient(fakeRoom);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('open-join-different-code'),
          overrides: [
            serverClientProvider.overrideWithValue(fakeClient),
          ],
          child: const MosaicApp(initialJoinCode: 'XYZ789'),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeRoom.getMyTileCalls, isEmpty);
      expect(find.text('XYZ789'), findsOneWidget);
      expect(find.text('Alice'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PlayerTileScreen eyedropper tap enables pick mode and does not send a stroke',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final fakeRoom = _FakeEndpointRoom(assignment: _makeAssignment());
      final fakeClient = _FakeClient(fakeRoom);
      final snapshot = _makeSnapshot(rows: 2, cols: 2, playerCount: 2);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('eyedropper-no-draw'),
          overrides: [
            serverClientProvider.overrideWithValue(fakeClient),
            lobbyProvider('ABC234').overrideWith(
              () => _FakeLobbyNotifier(
                'ABC234',
                LobbyState(
                  joinCode: 'ABC234',
                  status: LobbyStatusKind.live,
                  snapshot: snapshot,
                ),
              ),
            ),
            drawingProvider(
              (joinCode: 'ABC234', token: 'p1-tok'),
            ).overrideWith(
              () => _FakeDrawingNotifier(
                (joinCode: 'ABC234', token: 'p1-tok'),
                const DrawingState(status: LobbyStatusKind.live),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildMosaicTheme(),
            home: PlayerTileScreen(
              joinCode: 'ABC234',
              playerToken: 'p1-tok',
              nickname: 'Alice',
              initialAssignment: _makeAssignment(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Pick'));
      await tester.pump();
      expect(
        find.text(
          'Tap any spot on your tile to pick its exact colour from the original picture.',
        ),
        findsOneWidget,
      );

      // Tap right in the center of the StrokeCanvas while eyedropper is active.
      await tester.tap(find.byType(StrokeCanvas));
      await tester.pump();
      expect(fakeRoom.addStrokeCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in const [
    (label: 'phone', size: Size(390, 844)),
    (label: 'laptop', size: Size(1280, 720)),
  ]) {
    testWidgets('HostGameScreen renders on ${size.label} without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = size.size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final snapshot = _makeSnapshot(rows: 2, cols: 2, playerCount: 2);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lobbyProvider('ABC234').overrideWith(
              () => _FakeLobbyNotifier(
                'ABC234',
                LobbyState(
                  joinCode: 'ABC234',
                  status: LobbyStatusKind.live,
                  snapshot: snapshot,
                ),
              ),
            ),
            drawingProvider(
              (joinCode: 'ABC234', token: 'host-tok'),
            ).overrideWith(
              () => _FakeDrawingNotifier(
                (joinCode: 'ABC234', token: 'host-tok'),
                const DrawingState(status: LobbyStatusKind.live),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildMosaicTheme(),
            home: HostGameScreen(
              joinCode: 'ABC234',
              hostToken: 'host-tok',
              joinBaseUrl: 'http://localhost:8082',
              initialSnapshot: snapshot,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Player1'), findsOneWidget);
      expect(find.text('Player2'), findsOneWidget);
      expect(find.text('End now'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'PlayerTileScreen renders Undo button on ${size.label} without errors',
      (tester) async {
        tester.view.physicalSize = size.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final snapshot = _makeSnapshot(rows: 2, cols: 2, playerCount: 2);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appConfigProvider.overrideWithValue(
                const AppConfig(
                  apiUrl: 'http://localhost:8080',
                  joinBaseUrl: 'http://localhost:8082',
                ),
              ),
              lobbyProvider('ABC234').overrideWith(
                () => _FakeLobbyNotifier(
                  'ABC234',
                  LobbyState(
                    joinCode: 'ABC234',
                    status: LobbyStatusKind.live,
                    snapshot: snapshot,
                  ),
                ),
              ),
              drawingProvider(
                (joinCode: 'ABC234', token: 'p1-tok'),
              ).overrideWith(
                () => _FakeDrawingNotifier(
                  (joinCode: 'ABC234', token: 'p1-tok'),
                  const DrawingState(status: LobbyStatusKind.live),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildMosaicTheme(),
              home: PlayerTileScreen(
                joinCode: 'ABC234',
                playerToken: 'p1-tok',
                nickname: 'Alice',
                initialAssignment: _makeAssignment(),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Alice'), findsOneWidget);
        expect(find.text('ROW 1 • COL 1'), findsOneWidget);
        expect(find.text('Hide Guide'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);
        expect(find.text('Pick'), findsOneWidget);
        expect(find.text('#1A1714'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RevealScreen renders compare and Your tile cleanly on ${size.label}',
      (tester) async {
        tester.view.physicalSize = size.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Player with tileIndex 0 sees Full Mosaic, Compare, and Your tile.
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drawingProvider(
                (joinCode: 'ABC234', token: 'p1-tok'),
              ).overrideWith(
                () => _FakeDrawingNotifier(
                  (joinCode: 'ABC234', token: 'p1-tok'),
                  const DrawingState(status: LobbyStatusKind.live),
                ),
              ),
              revealProvider(
                (joinCode: 'ABC234', token: 'p1-tok'),
              ).overrideWith(
                () => _FakeRevealNotifier(
                  (joinCode: 'ABC234', token: 'p1-tok'),
                  const RevealState(status: LobbyStatusKind.live),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildMosaicTheme(),
              home: const RevealScreen(
                joinCode: 'ABC234',
                token: 'p1-tok',
                isHost: false,
                rows: 2,
                cols: 2,
                imageKey: 'sunset_lighthouse',
                playerTileIndex: 0,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Full Mosaic'), findsOneWidget);
        expect(find.text('Compare'), findsOneWidget);
        expect(find.text('Your tile'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Tap Your tile -> zero overflow.
        await tester.tap(find.text('Your tile'));
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Spectator (null tileIndex) sees Compare, NOT Your tile.
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('spectator-reveal'),
            overrides: [
              drawingProvider(
                (joinCode: 'ABC234', token: 'spec-tok'),
              ).overrideWith(
                () => _FakeDrawingNotifier(
                  (joinCode: 'ABC234', token: 'spec-tok'),
                  const DrawingState(status: LobbyStatusKind.live),
                ),
              ),
              revealProvider(
                (joinCode: 'ABC234', token: 'spec-tok'),
              ).overrideWith(
                () => _FakeRevealNotifier(
                  (joinCode: 'ABC234', token: 'spec-tok'),
                  const RevealState(status: LobbyStatusKind.live),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildMosaicTheme(),
              home: const RevealScreen(
                joinCode: 'ABC234',
                token: 'spec-tok',
                isHost: false,
                rows: 2,
                cols: 2,
                imageKey: 'sunset_lighthouse',
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Compare'), findsOneWidget);
        expect(find.text('Your tile'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HostLobbyScreen picture picker shows 5 Easy/Detailed pictures cleanly on ${size.label}',
      (tester) async {
        tester.view.physicalSize = size.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime.now().toUtc();
        final waitingSnap = RoomSnapshot(
          joinCode: 'ABC234',
          state: RoomState.waiting,
          players: [
            LobbyPlayer(id: 1, nickname: 'Alice', joinedAt: now),
            LobbyPlayer(id: 2, nickname: 'Bob', joinedAt: now),
          ],
          playerCount: 2,
          serverNow: now,
        );
        final resumed = HostRoomSession(
          joinCode: 'ABC234',
          state: RoomState.waiting,
          createdAt: now,
          joinBaseUrl: 'http://localhost:8082',
          snapshot: waitingSnap,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('lobby-picker-${size.label}'),
            overrides: [
              appConfigProvider.overrideWithValue(
                const AppConfig(
                  apiUrl: 'http://localhost:8080',
                  joinBaseUrl: 'http://localhost:8082',
                ),
              ),
              lobbyProvider('ABC234').overrideWith(
                () => _FakeLobbyNotifier(
                  'ABC234',
                  LobbyState(
                    joinCode: 'ABC234',
                    status: LobbyStatusKind.live,
                    snapshot: waitingSnap,
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildMosaicTheme(),
              home: HostLobbyScreen(
                resumedSession: resumed,
                resumedHostToken: 'host-tok',
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Easy'), findsNWidgets(2));
        expect(find.text('Detailed'), findsNWidgets(3));
        expect(find.text('Big Rainbow'), findsOneWidget);
        expect(find.text('Friendly Fish'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Big Rainbow and Friendly Fish assets are 512x512, <=6 colours, and crop cleanly',
    (tester) async {
      for (final key in const ['big_rainbow', 'friendly_fish']) {
        final pic = GamePictures.byKey(key)!;
        final decoded = (await tester.runAsync(
          () => ImagePixelSampler.loadAsset(pic.assetPath),
        ))!;
        expect(decoded.width, 512);
        expect(decoded.height, 512);

        final colors = <int>{};
        for (var i = 0; i < decoded.rgba.length; i += 4) {
          colors.add(
            (decoded.rgba[i] << 16) |
                (decoded.rgba[i + 1] << 8) |
                decoded.rgba[i + 2],
          );
        }
        expect(colors.length, lessThanOrEqualTo(6));

        // Sample center of tile (1,1) in a 3x3 grid -> valid opaque #RRGGBB.
        final hex = decoded.sampleTileHex(
          rows: 3,
          cols: 3,
          row: 1,
          col: 1,
          localX: 0.5,
          localY: 0.5,
        );
        expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(hex), isTrue);

        // Render cropped tile in PictureTileView cleanly for 2x2 and 3x3.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: PictureTileView(
                  assetPath: pic.assetPath,
                  rows: 3,
                  cols: 3,
                  row: 0,
                  col: 2,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
