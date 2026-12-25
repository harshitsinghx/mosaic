import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/config/app_config.dart';
import 'package:mosaic/config/drawing_palette.dart';
import 'package:mosaic/config/game_pictures.dart';
import 'package:mosaic/config/round_timer.dart';
import 'package:mosaic/state/session_storage.dart';
import 'package:mosaic/state/session_storage_backend.dart';

void main() {
  group('AppConfig URL helpers', () {
    test('buildJoinUri appends uppercase join code query parameter', () {
      const config = AppConfig(
        apiUrl: 'http://localhost:8080',
        joinBaseUrl: 'https://mosaic.example.com/',
      );

      final uri = config.buildJoinUri('k7m9pq');
      expect(uri.toString(), 'https://mosaic.example.com/?code=K7M9PQ');
    });

    test('readInitialJoinCode supports query, fragment, and /join path', () {
      expect(
        AppConfig.readInitialJoinCode(
          Uri.parse('http://localhost:8082/?code=ab23cd'),
        ),
        'AB23CD',
      );
      expect(
        AppConfig.readInitialJoinCode(
          Uri.parse('http://localhost:8082/#/join?code=xy78zz'),
        ),
        'XY78ZZ',
      );
      expect(
        AppConfig.readInitialJoinCode(
          Uri.parse('http://localhost:8082/join/mn45pq'),
        ),
        'MN45PQ',
      );
      expect(
        AppConfig.readInitialJoinCode(Uri.parse('http://localhost:8082/')),
        isNull,
      );
    });
  });

  group('GamePictures helpers', () {
    test('defines 3 pictures matching server keys', () {
      expect(
        GamePictures.all.map((p) => p.key).toList(),
        ['sunset_lighthouse', 'cozy_island', 'space_rocket'],
      );
      expect(
        GamePictures.byKey('cozy_island')?.assetPath,
        contains('cozy_island.png'),
      );
      expect(GamePictures.byKey('missing'), isNull);
    });

    test('tileCoords maps left-to-right, top-to-bottom', () {
      expect(GamePictures.tileCoords(tileIndex: 0, cols: 3), (row: 0, col: 0));
      expect(GamePictures.tileCoords(tileIndex: 2, cols: 3), (row: 0, col: 2));
      expect(GamePictures.tileCoords(tileIndex: 3, cols: 3), (row: 1, col: 0));
      expect(GamePictures.tileCoords(tileIndex: 5, cols: 3), (row: 1, col: 2));
    });
  });

  group('SessionStore tab isolation & validation', () {
    test(
      'keeps separate tab stores isolated and clears corrupt entries',
      () async {
        final tabA = SessionStore(InMemorySessionStorageBackend());
        final tabB = SessionStore(InMemorySessionStorageBackend());

        await tabA.saveHost(joinCode: 'abc234', hostToken: 'host-token-a');
        await tabB.savePlayer(
          joinCode: 'abc234',
          playerToken: 'player-token-b',
          nickname: 'Maya',
        );

        final loadedA = await tabA.load();
        final loadedB = await tabB.load();

        expect(loadedA?.role, SavedSessionRole.host);
        expect(loadedA?.token, 'host-token-a');
        expect(loadedB?.role, SavedSessionRole.player);
        expect(loadedB?.token, 'player-token-b');
        expect(loadedB?.nickname, 'Maya');

        // Corrupt JSON is cleared cleanly.
        final badBackend = InMemorySessionStorageBackend();
        await badBackend.write(SessionStore.storageKey, '{not valid json');
        final badStore = SessionStore(badBackend);
        expect(await badStore.load(), isNull);
        expect(await badBackend.read(SessionStore.storageKey), isNull);
      },
    );

    test('round-trips valid host and player sessions and rejects invalid', () {
      const host = SavedMosaicSession(
        role: SavedSessionRole.host,
        joinCode: 'ABC234',
        token: 'host-tok',
      );
      final parsedHost = SavedMosaicSession.fromJson(host.toJson());
      expect(parsedHost?.role, SavedSessionRole.host);
      expect(parsedHost?.joinCode, 'ABC234');
      expect(parsedHost?.token, 'host-tok');

      const player = SavedMosaicSession(
        role: SavedSessionRole.player,
        joinCode: 'XYZ789',
        token: 'player-tok',
        nickname: 'Maya',
      );
      final parsedPlayer = SavedMosaicSession.fromJson(player.toJson());
      expect(parsedPlayer?.role, SavedSessionRole.player);
      expect(parsedPlayer?.nickname, 'Maya');

      expect(SavedMosaicSession.fromJson({'role': 'bogus'}), isNull);
      expect(
        SavedMosaicSession.fromJson({
          'role': 'host',
          'joinCode': '',
          'token': 'x',
        }),
        isNull,
      );
    });
  });

  group('DrawingPalette helpers', () {
    test('has 8 colours and 3 brush sizes, and clamps points to 0..1', () {
      expect(DrawingPalette.colors, hasLength(8));
      expect(DrawingPalette.brushSizes, hasLength(3));

      expect(
        DrawingPalette.normalizePoint(
          localPosition: const Offset(-20, 50),
          size: const Size(100, 100),
        ),
        (x: 0.0, y: 0.5),
      );
      expect(
        DrawingPalette.normalizePoint(
          localPosition: const Offset(150, 200),
          size: const Size(100, 100),
        ),
        (x: 1.0, y: 1.0),
      );
    });
  });

  group('RoundTimer helpers', () {
    test('corrects local clock skew using serverOffset', () {
      final serverNow = DateTime.utc(2026, 1, 1, 12, 0, 0);
      // Local device clock is 5 minutes FAST.
      final localNow = DateTime.utc(2026, 1, 1, 12, 5, 0);
      final offset = RoundTimer.computeServerOffset(
        serverNow: serverNow,
        localNow: localNow,
      );
      final endsAt = DateTime.utc(2026, 1, 1, 12, 1, 30);
      expect(
        RoundTimer.remaining(
          endsAt: endsAt,
          serverOffset: offset,
          localNow: localNow,
        ),
        const Duration(seconds: 90),
      );
      expect(RoundTimer.format(const Duration(seconds: 90)), '1:30');
      expect(RoundTimer.format(const Duration(seconds: 7)), '0:07');
      expect(RoundTimer.format(const Duration(seconds: -5)), '0:00');
    });
  });
}
