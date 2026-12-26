import 'package:mosaic_server/src/generated/protocol.dart';
import 'package:mosaic_server/src/room/reveal_hub.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  setUp(() {
    RevealHub.resetForTest();
  });

  group('RevealHub unit rules', () {
    test('allows exact 7 emojis and enforces ~2/sec per sender', () {
      expect(
        RevealHub.allowedEmojis,
        ['👏', '😂', '😍', '🔥', '🎉', '👍', '👎'],
      );
      expect(RevealHub.isAllowedEmoji('🔥'), isTrue);
      expect(RevealHub.isAllowedEmoji('💩'), isFalse);
      expect(RevealHub.isAllowedEmoji(''), isFalse);

      final t0 = DateTime.utc(2026, 1, 1, 12, 0, 0);
      expect(RevealHub.allowReaction('ROOM:p1', now: t0), isTrue);
      expect(
        RevealHub.allowReaction(
          'ROOM:p1',
          now: t0.add(const Duration(milliseconds: 200)),
        ),
        isTrue,
      );
      // 3rd reaction within 1 second is rate-limited for p1...
      expect(
        RevealHub.allowReaction(
          'ROOM:p1',
          now: t0.add(const Duration(milliseconds: 400)),
        ),
        isFalse,
      );
      // ...but p2 is unaffected!
      expect(
        RevealHub.allowReaction(
          'ROOM:p2',
          now: t0.add(const Duration(milliseconds: 400)),
        ),
        isTrue,
      );
      // After 1 second passes, p1 can react again.
      expect(
        RevealHub.allowReaction(
          'ROOM:p1',
          now: t0.add(const Duration(milliseconds: 1100)),
        ),
        isTrue,
      );
    });
  });

  withServerpod(
    'Given Reveal endpoints',
    (sessionBuilder, endpoints) {
      test(
        'enforces permissions, ended-only access, emoji allowlist, rate limit, and live reload snapshot',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);
          final p1 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Alice',
          );
          final p2 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Bob',
          );
          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'sunset_lighthouse',
            90,
          );
          // Fill remaining tiles so Spec is a spectator (2x2 grid => 4 tiles).
          await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Cara',
          );
          await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Dan',
          );
          final spec = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Spec',
          );

          // While room is still live, reactions, spotlight, and watchReveal MUST fail.
          await expectLater(
            endpoints.room.sendReaction(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              '🔥',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomNotEnded,
              ),
            ),
          );
          await expectLater(
            endpoints.room.spotlightTile(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
              0,
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomNotEnded,
              ),
            ),
          );
          await expectLater(
            endpoints.room
                .watchReveal(sessionBuilder, created.joinCode, p1.playerToken)
                .first,
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomNotEnded,
              ),
            ),
          );

          // End room and remove Bob so tile 1 is empty ("Nobody drew this one").
          final ended = await endpoints.room.finishRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
          );
          final bobId = ended.players.firstWhere((p) => p.nickname == 'Bob').id;
          await endpoints.room.removePlayer(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            bobId,
          );

          // Outsider is rejected on every reveal method.
          await expectLater(
            endpoints.room.sendReaction(
              sessionBuilder,
              created.joinCode,
              'outsider-token',
              '👏',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );
          await expectLater(
            endpoints.room
                .watchReveal(sessionBuilder, created.joinCode, 'outsider-token')
                .first,
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          // Removed player's token is invalid.
          await expectLater(
            endpoints.room.sendReaction(
              sessionBuilder,
              created.joinCode,
              p2.playerToken,
              '😂',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          // Non-allowlisted emoji rejected.
          await expectLater(
            endpoints.room.sendReaction(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              '🚀',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.invalidReaction,
              ),
            ),
          );

          // Player & spectator cannot spotlight a tile.
          await expectLater(
            endpoints.room.spotlightTile(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              0,
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );
          await expectLater(
            endpoints.room.spotlightTile(
              sessionBuilder,
              created.joinCode,
              spec.playerToken,
              0,
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          // Invalid tile index rejected.
          await expectLater(
            endpoints.room.spotlightTile(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
              4,
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.invalidTile,
              ),
            ),
          );

          // Host spotlights empty tile 1 first, then watchReveal connects (simulating reload).
          await endpoints.room.spotlightTile(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            1,
          );

          final stream = endpoints.room.watchReveal(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
          );
          final eventsFuture = stream.take(4).toList();
          await flushEventQueue();

          // Sender reacts twice (allowed), 3rd in <1s is rate-limited.
          await endpoints.room.sendReaction(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            '🔥',
          );
          await endpoints.room.sendReaction(
            sessionBuilder,
            created.joinCode,
            spec.playerToken,
            '👏',
          );
          await endpoints.room.spotlightTile(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            null,
          );
          await endpoints.room.sendReaction(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            '🎉',
          );
          await expectLater(
            endpoints.room.sendReaction(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              '👍',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.rateLimited,
              ),
            ),
          );

          final events = await eventsFuture;
          // Event 0: snapshot with token-free artists (tile 1 empty!) and active spotlight 1.
          expect(events[0].type, RevealEventType.snapshot);
          expect(events[0].tileIndex, 1);
          final artistMap = {
            for (final a in events[0].artists!) a.tileIndex: a.nickname,
          };
          expect(artistMap[0], 'Alice');
          expect(artistMap.containsKey(1), isFalse); // empty tile!
          expect(artistMap[2], 'Cara');
          expect(artistMap[3], 'Dan');

          // Subsequent events: reaction from Alice (echoed to sender!), reaction from Spec, host clear.
          expect(events[1].type, RevealEventType.reaction);
          expect(events[1].emoji, '🔥');
          expect(events[2].type, RevealEventType.reaction);
          expect(events[2].emoji, '👏');
          expect(events[3].type, RevealEventType.spotlight);
          expect(events[3].tileIndex, isNull);

          // Reactions never write to the stroke table.
          expect(await Stroke.db.count(sessionBuilder.build()), 0);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
