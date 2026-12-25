// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/screens/host_game_screen.dart';
import 'package:mosaic/screens/player_tile_screen.dart';
import 'package:mosaic/state/drawing_provider.dart';
import 'package:mosaic/state/room_providers.dart';
import 'package:mosaic/theme/mosaic_theme.dart';
import 'package:mosaic/widgets/countdown_pill.dart';
import 'package:mosaic/widgets/mosaic_surface.dart';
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
    expect(find.text('1:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
            drawingProvider((
              joinCode: 'ABC234',
              token: 'host-tok',
            )).overrideWith(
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

    testWidgets('PlayerTileScreen renders on ${size.label} without errors', (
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
            drawingProvider((joinCode: 'ABC234', token: 'p1-tok')).overrideWith(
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
      expect(tester.takeException(), isNull);
    });
  }
}
