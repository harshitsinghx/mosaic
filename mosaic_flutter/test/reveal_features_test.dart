// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/screens/reveal_screen.dart';
import 'package:mosaic/state/drawing_provider.dart';
import 'package:mosaic/state/reveal_provider.dart';
import 'package:mosaic/widgets/mosaic_surface.dart';
import 'package:mosaic/theme/mosaic_theme.dart';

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
  final List<String> sentEmojis = [];
  final List<int?> sentSpotlights = [];

  @override
  RevealState build() => _initial;

  @override
  void retry() {}

  @override
  Future<String?> sendReaction(String emoji) async {
    sentEmojis.add(emoji);
    enqueueReaction('local-${sentEmojis.length}', emoji);
    return null;
  }

  @override
  Future<String?> spotlightTile(int? tileIndex) async {
    sentSpotlights.add(tileIndex);
    applyHostSpotlight(tileIndex);
    return null;
  }
}

void main() {
  test('RevealNotifier caps concurrent floating reactions at 20', () {
    const key = (joinCode: 'ABC234', token: 'p1-tok');
    final fake = _FakeRevealNotifier(
      key,
      const RevealState(status: LobbyStatusKind.live),
    );
    final container = ProviderContainer(
      overrides: [revealProvider(key).overrideWith(() => fake)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(revealProvider(key).notifier);
    for (var i = 0; i < 30; i++) {
      notifier.enqueueReaction('rx-$i', '🔥');
    }
    final state = container.read(revealProvider(key));
    expect(state.reactions.length, maxConcurrentFloatingReactions);
    expect(state.reactions.first.id, 'rx-10');
    expect(state.reactions.last.id, 'rx-29');
  });

  for (final viewport in const [
    (label: 'phone', size: Size(390, 844)),
    (label: 'laptop', size: Size(1280, 720)),
  ]) {
    testWidgets(
      'Player RevealScreen: local tap shows You / Nobody, emoji bar sends, zero overflow on ${viewport.label}',
      (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const key = (joinCode: 'ABC234', token: 'p1-tok');
        final fakeReveal = _FakeRevealNotifier(
          key,
          const RevealState(
            status: LobbyStatusKind.live,
            artistsByTile: {0: 'Alice', 2: 'Cara'},
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drawingProvider(key).overrideWith(
                () => _FakeDrawingNotifier(
                  key,
                  const DrawingState(status: LobbyStatusKind.live),
                ),
              ),
              revealProvider(key).overrideWith(() => fakeReveal),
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

        // All 7 emojis present, no artist banner when nothing is selected (seamless).
        for (final emoji in revealAllowedEmojis) {
          expect(find.text(emoji), findsOneWidget);
        }
        expect(find.text('Alice'), findsNothing);
        expect(find.text('Nobody drew this one'), findsNothing);

        // Player taps own tile (0) -> local only (no spotlight RPC), shows Alice + You.
        await tester.tap(find.byKey(const ValueKey('reveal-tile-0')));
        await tester.pump();
        expect(fakeReveal.sentSpotlights, isEmpty);
        expect(find.text('Alice'), findsOneWidget);
        expect(find.text('You'), findsOneWidget);

        // Player taps empty tile (1) -> shows "Nobody drew this one".
        await tester.tap(find.byKey(const ValueKey('reveal-tile-1')));
        await tester.pump();
        expect(find.text('Nobody drew this one'), findsOneWidget);

        // Tap emoji reaction -> sent & floating overlay mounts.
        await tester.tap(find.text('🔥'));
        await tester.pump();
        expect(fakeReveal.sentEmojis, ['🔥']);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Host RevealScreen: tapping tile broadcasts spotlight and renders large banner on ${viewport.label}',
      (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const key = (joinCode: 'ABC234', token: 'host-tok');
        final fakeReveal = _FakeRevealNotifier(
          key,
          const RevealState(
            status: LobbyStatusKind.live,
            artistsByTile: {0: 'Alice', 2: 'Cara'},
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drawingProvider(key).overrideWith(
                () => _FakeDrawingNotifier(
                  key,
                  const DrawingState(status: LobbyStatusKind.live),
                ),
              ),
              revealProvider(key).overrideWith(() => fakeReveal),
            ],
            child: MaterialApp(
              theme: buildMosaicTheme(),
              home: const RevealScreen(
                joinCode: 'ABC234',
                token: 'host-tok',
                isHost: true,
                rows: 2,
                cols: 2,
                imageKey: 'sunset_lighthouse',
              ),
            ),
          ),
        );
        await tester.pump();

        // Host taps tile 2 (Cara) -> broadcasts spotlightTile(2) & shows big font.
        await tester.tap(find.byKey(const ValueKey('reveal-tile-2')));
        await tester.pump();
        expect(fakeReveal.sentSpotlights, [2]);
        final nameText = tester.widget<Text>(find.text('Cara'));
        expect(nameText.style?.fontSize, 22.0);

        // Host taps tile 2 again -> clears spotlight (null).
        await tester.tap(find.byKey(const ValueKey('reveal-tile-2')));
        await tester.pump();
        expect(fakeReveal.sentSpotlights, [2, null]);
        expect(find.text('Cara'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
