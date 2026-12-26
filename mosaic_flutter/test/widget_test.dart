import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/config/app_config.dart';
import 'package:mosaic/config/drawing_palette.dart';
import 'package:mosaic/config/game_pictures.dart';
import 'package:mosaic/config/image_pixel_sampler.dart';
import 'package:mosaic/config/round_timer.dart';
import 'package:mosaic/config/startup_routing.dart';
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
    test('defines 5 pictures ordered Easy first, matching server keys', () {
      expect(
        GamePictures.all.map((p) => p.key).toList(),
        [
          'big_rainbow',
          'friendly_fish',
          'sunset_lighthouse',
          'cozy_island',
          'space_rocket',
        ],
      );
      expect(
        GamePictures.all.map((p) => p.difficulty).toList(),
        [
          PictureDifficulty.easy,
          PictureDifficulty.easy,
          PictureDifficulty.detailed,
          PictureDifficulty.detailed,
          PictureDifficulty.detailed,
        ],
      );
      expect(
        GamePictures.byKey('big_rainbow')?.assetPath,
        contains('big_rainbow.png'),
      );
      expect(
        GamePictures.byKey('friendly_fish')?.assetPath,
        contains('friendly_fish.png'),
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

    test(
      'recordRecentColor deduplicates, orders newest-first, and caps at 5',
      () {
        var list = <String>[];
        for (final c in [
          '#111111',
          '#222222',
          '#333333',
          '#444444',
          '#555555',
          '#666666',
        ]) {
          list = DrawingPalette.recordRecentColor(list, c);
        }
        expect(list, ['#666666', '#555555', '#444444', '#333333', '#222222']);

        // Re-picking an existing colour moves it to front without duplicating.
        list = DrawingPalette.recordRecentColor(list, '#333333');
        expect(list, ['#333333', '#666666', '#555555', '#444444', '#222222']);
      },
    );
  });

  group('ImagePixelSampler', () {
    test('maps tile coordinates accurately for 2x2, 2x3, 3x4, and 4x4 grids', () {
      // Build a 12x12 synthetic RGBA image where every pixel encodes (x, y) in R,G.
      const w = 12;
      const h = 12;
      final rgba = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          rgba[i] = x * 10; // R
          rgba[i + 1] = y * 10; // G
          rgba[i + 2] = 0xAB; // B
          rgba[i + 3] = 0xFF; // A
        }
      }

      String hexForPixel(int px, int py) {
        String h2(int v) => v.toRadixString(16).padLeft(2, '0');
        return '#${h2(px * 10)}${h2(py * 10)}AB'.toUpperCase();
      }

      // 2x2: bottom-right tile (1,1) center -> (9, 9)
      expect(
        ImagePixelSampler.sampleNormalizedHex(
          rgba: rgba,
          width: w,
          height: h,
          rows: 2,
          cols: 2,
          row: 1,
          col: 1,
          localX: 0.5,
          localY: 0.5,
        ),
        hexForPixel(9, 9),
      );

      // 2x3: tile (0,2) center -> col 2 of 3 is [8..12), row 0 of 2 is [0..6) -> (10, 3)
      expect(
        ImagePixelSampler.sampleNormalizedHex(
          rgba: rgba,
          width: w,
          height: h,
          rows: 2,
          cols: 3,
          row: 0,
          col: 2,
          localX: 0.5,
          localY: 0.5,
        ),
        hexForPixel(10, 3),
      );

      // 3x4: tile (2,1) center -> col 1 of 4 is [3..6), row 2 of 3 is [8..12) -> (4, 10)
      expect(
        ImagePixelSampler.sampleNormalizedHex(
          rgba: rgba,
          width: w,
          height: h,
          rows: 3,
          cols: 4,
          row: 2,
          col: 1,
          localX: 0.5,
          localY: 0.5,
        ),
        hexForPixel(4, 10),
      );

      // 4x4: top-left tile (0,0) edge (0,0) and bottom-right corner (1,1) clamp cleanly.
      expect(
        ImagePixelSampler.sampleNormalizedHex(
          rgba: rgba,
          width: w,
          height: h,
          rows: 4,
          cols: 4,
          row: 0,
          col: 0,
          localX: 0.0,
          localY: 0.0,
        ),
        hexForPixel(0, 0),
      );
      expect(
        ImagePixelSampler.sampleNormalizedHex(
          rgba: rgba,
          width: w,
          height: h,
          rows: 4,
          cols: 4,
          row: 3,
          col: 3,
          localX: 1.0,
          localY: 1.0,
        ),
        hexForPixel(11, 11),
      );
    });
  });

  group('RoundTimer helpers', () {
    test('corrects local clock skew using serverOffset', () {
      final serverNow = DateTime.utc(2026, 1, 1, 12, 0, 0);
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

  group('StartupAction.resolve', () {
    const savedPlayer = SavedMosaicSession(
      role: SavedSessionRole.player,
      joinCode: 'ABC234',
      token: 'player-tok',
      nickname: 'Alice',
    );

    test('saved session wins when URL ?code= matches (case-insensitive)', () {
      final action = StartupAction.resolve(
        saved: savedPlayer,
        urlJoinCode: ' abc234 ',
      );
      expect(action.kind, StartupActionKind.resumeSaved);
      expect(action.savedSession, savedPlayer);
    });

    test('saved session resumes when URL has no ?code=', () {
      final action = StartupAction.resolve(
        saved: savedPlayer,
        urlJoinCode: null,
      );
      expect(action.kind, StartupActionKind.resumeSaved);
      expect(action.savedSession, savedPlayer);
    });

    test('URL ?code= for a DIFFERENT room opens Join form', () {
      final action = StartupAction.resolve(
        saved: savedPlayer,
        urlJoinCode: 'xyz789',
      );
      expect(action.kind, StartupActionKind.openJoin);
      expect(action.joinCode, 'XYZ789');
      expect(action.savedSession, isNull);
    });

    test('no saved session with ?code= opens Join form', () {
      final action = StartupAction.resolve(
        saved: null,
        urlJoinCode: 'k7m9pq',
      );
      expect(action.kind, StartupActionKind.openJoin);
      expect(action.joinCode, 'K7M9PQ');
    });

    test('no saved session without ?code= opens Home', () {
      final action = StartupAction.resolve(
        saved: null,
        urlJoinCode: '',
      );
      expect(action.kind, StartupActionKind.openHome);
    });
  });
}
