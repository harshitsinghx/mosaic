import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/config/fill_bucket.dart';
import 'package:mosaic/screens/player_tile_screen.dart';
import 'package:mosaic/state/drawing_provider.dart';
import 'package:mosaic/state/room_providers.dart';
import 'package:mosaic/theme/mosaic_theme.dart';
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

class _RecordingEndpointRoom extends Fake implements EndpointRoom {
  final List<StrokeInput> sentInputs = [];

  @override
  Future<PublicStroke?> addStroke(
    String code,
    String playerToken,
    StrokeInput stroke,
  ) async {
    sentInputs.add(stroke);
    return PublicStroke(
      id: sentInputs.length,
      tileIndex: 0,
      gestureId: stroke.gestureId,
      clientStrokeId: stroke.clientStrokeId,
      color: stroke.color,
      width: stroke.width,
      points: stroke.points,
      fillData: stroke.fillData,
      createdAt: DateTime.now().toUtc(),
    );
  }
}

class _FakeClient extends Fake implements Client {
  _FakeClient(this.room);

  @override
  final EndpointRoom room;
}

bool _containsCell(DecodedFill fill, int x, int y) {
  for (final span in fill.spans) {
    if (span.y == y && x >= span.xStart && x <= span.xEnd) return true;
  }
  return false;
}

List<FillStrokeSnapshot> _closedBoxStrokes() => const [
  FillStrokeSnapshot(
    color: '#1A1714',
    width: 0.026,
    points: [
      (x: 0.25, y: 0.25),
      (x: 0.75, y: 0.25),
      (x: 0.75, y: 0.75),
      (x: 0.25, y: 0.75),
      (x: 0.25, y: 0.25),
    ],
  ),
];

void main() {
  group('FillBucket flood fill algorithm', () {
    test(
      'closed area stays inside drawn lines and leaves no edge gaps',
      () async {
        final box = _closedBoxStrokes();
        final encoded = FillBucket.computeFill(
          strokes: box,
          seedX: 0.5,
          seedY: 0.5,
          fillHexColor: '#2563EB',
        );
        expect(encoded, isNotNull);
        expect(encoded, startsWith('128:'));

        final decoded = FillBucket.decodeSpans(encoded!)!;
        expect(_containsCell(decoded, 64, 64), isTrue); // center inside
        expect(_containsCell(decoded, 10, 10), isFalse); // corner outside

        // Render box + fill on TileStrokeLayerCache at 300×300 and verify:
        // - center pixel is solid blue (alpha 255)
        // - every pixel between center and the left border line is opaque (no white gap!)
        // - pixel far outside the box remains transparent (alpha 0).
        final cache = TileStrokeLayerCache();
        addTearDown(cache.dispose);

        final boxStroke = RenderStroke(
          key: '0:g1_0',
          gestureId: 'g1',
          color: '#1A1714',
          width: 0.026,
          points: [
            for (final p in box.first.points) StrokePoint(x: p.x, y: p.y),
          ],
        );
        final fillStroke = RenderStroke(
          key: '0:f1_0',
          gestureId: 'f1',
          color: '#2563EB',
          width: 0.026,
          points: [StrokePoint(x: 0.5, y: 0.5)],
          fillData: encoded,
        );

        cache.update(
          strokes: [boxStroke, fillStroke],
          width: 300,
          height: 300,
          cacheEpoch: 0,
        );
        final rgba = (await cache.image!.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;

        int alphaAt(int x, int y) => rgba.getUint8((y * 300 + x) * 4 + 3);
        int redAt(int x, int y) => rgba.getUint8((y * 300 + x) * 4);
        int blueAt(int x, int y) => rgba.getUint8((y * 300 + x) * 4 + 2);

        // Center is blue.
        expect(alphaAt(150, 150), 255);
        expect(blueAt(150, 150), greaterThan(redAt(150, 150)));

        // Every pixel from center (x=150) straight to the left border (x=75)
        // must be fully opaque — ZERO white gap along line edge.
        for (var x = 75; x <= 150; x++) {
          expect(
            alphaAt(x, 150),
            255,
            reason: 'Expected no transparent gap at x=$x, y=150',
          );
        }

        // Far outside remains transparent so faint guide stays visible.
        expect(alphaAt(20, 20), 0);
      },
    );

    test('open area fills the entire connected blank tile', () {
      final encoded = FillBucket.computeFill(
        strokes: const [
          FillStrokeSnapshot(
            color: '#1A1714',
            width: 0.026,
            points: [(x: 0.5, y: 0.1), (x: 0.5, y: 0.6)],
          ),
        ],
        seedX: 0.2,
        seedY: 0.2,
        fillHexColor: '#E85A46',
      );
      expect(encoded, isNotNull);
      final decoded = FillBucket.decodeSpans(encoded!)!;
      // Both sides of the unclosed line connect around the bottom/top!
      expect(_containsCell(decoded, 15, 15), isTrue);
      expect(_containsCell(decoded, 110, 15), isTrue);
      expect(_containsCell(decoded, 64, 110), isTrue);
    });

    test(
      'output is identical regardless of screen size (phone vs laptop)',
      () {
        final box = _closedBoxStrokes();
        // Same normalized tap point derived from a 300px phone vs 800px laptop.
        final phoneNormX = 150 / 300;
        final phoneNormY = 150 / 300;
        final laptopNormX = 400 / 800;
        final laptopNormY = 400 / 800;

        final phoneFill = FillBucket.computeFill(
          strokes: box,
          seedX: phoneNormX,
          seedY: phoneNormY,
          fillHexColor: '#10B981',
        );
        final laptopFill = FillBucket.computeFill(
          strokes: box,
          seedX: laptopNormX,
          seedY: laptopNormY,
          fillHexColor: '#10B981',
        );

        expect(phoneFill, isNotNull);
        expect(phoneFill, laptopFill);
      },
    );

    test(
      'eraser punches transparent hole through a fill (guide stays visible)',
      () async {
        final fullFill = FillBucket.computeFill(
          strokes: const [],
          seedX: 0.5,
          seedY: 0.5,
          fillHexColor: '#F59E0B',
        )!;

        final cache = TileStrokeLayerCache();
        addTearDown(cache.dispose);

        final fillStroke = RenderStroke(
          key: '0:f1_0',
          gestureId: 'f1',
          color: '#F59E0B',
          width: 0.026,
          points: [StrokePoint(x: 0.5, y: 0.5)],
          fillData: fullFill,
        );
        final eraserStroke = RenderStroke(
          key: '0:e1_0',
          gestureId: 'e1',
          color: 'eraser',
          width: 0.25,
          points: [StrokePoint(x: 0.5, y: 0.5)],
        );

        cache.update(
          strokes: [fillStroke, eraserStroke],
          width: 100,
          height: 100,
          cacheEpoch: 0,
        );
        final rgba = (await cache.image!.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        expect(rgba.getUint8((50 * 100 + 50) * 4 + 3), 0); // erased hole
        expect(rgba.getUint8((10 * 100 + 10) * 4 + 3), 255); // fill intact
      },
    );

    test('one undo removes one fill and preserves earlier pencil stroke', () {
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
      final now = DateTime.now().toUtc();

      notifier.recordStroke(
        PublicStroke(
          id: 1,
          tileIndex: 0,
          gestureId: 'g1',
          clientStrokeId: 'g1_0',
          color: '#1A1714',
          width: 0.026,
          points: [StrokePoint(x: 0.1, y: 0.1), StrokePoint(x: 0.9, y: 0.1)],
          createdAt: now,
        ),
      );
      notifier.recordStroke(
        PublicStroke(
          id: 2,
          tileIndex: 0,
          gestureId: 'f1',
          clientStrokeId: 'f1_0',
          color: '#2563EB',
          width: 0.026,
          points: [StrokePoint(x: 0.5, y: 0.5)],
          fillData: '128:64,60,68',
          createdAt: now,
        ),
      );

      expect(
        container.read(drawingProvider(key)).lastGestureIdForTile(0),
        'f1',
      );
      notifier.undoGesture(0, 'f1');
      final after = container.read(drawingProvider(key));
      expect(after.lastGestureIdForTile(0), 'g1');
      expect(
        after.strokesForTile(0).map((s) => s.clientStrokeId).toList(),
        ['g1_0'],
      );
    });
  });

  for (final size in const [
    (label: 'phone', size: Size(390, 844)),
    (label: 'laptop', size: Size(1280, 720)),
  ]) {
    testWidgets(
      'PlayerTileScreen Fill tool renders cleanly and creates a fill (not a pencil stroke) on ${size.label}',
      (tester) async {
        tester.view.physicalSize = size.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fakeRoom = _RecordingEndpointRoom();
        final fakeClient = _FakeClient(fakeRoom);
        final now = DateTime.now().toUtc();
        final snapshot = RoomSnapshot(
          joinCode: 'ABC234',
          state: RoomState.live,
          players: [
            LobbyPlayer(id: 1, nickname: 'Alice', joinedAt: now, tileIndex: 0),
            LobbyPlayer(id: 2, nickname: 'Bob', joinedAt: now, tileIndex: 1),
          ],
          playerCount: 2,
          imageKey: 'sunset_lighthouse',
          rows: 2,
          cols: 2,
          startedAt: now,
          durationSeconds: 90,
          endsAt: now.add(const Duration(seconds: 90)),
          serverNow: now,
        );
        final assignment = PlayerAssignment(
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

        await tester.pumpWidget(
          ProviderScope(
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
                initialAssignment: assignment,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Pencil'), findsOneWidget);
        expect(find.text('Fill'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Fill'));
        await tester.tap(find.text('Fill'));
        await tester.pump();
        expect(
          find.text('Tap inside any area to fill it with the selected colour.'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byType(StrokeCanvas));
        await tester.tap(find.byType(StrokeCanvas));
        // Allow Isolate.run flood fill to complete on a real worker thread.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(fakeRoom.sentInputs, hasLength(1));
        final sent = fakeRoom.sentInputs.single;
        expect(sent.fillData, startsWith('128:'));
        expect(sent.points, hasLength(1));
        expect(sent.gestureId, startsWith('f-'));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
