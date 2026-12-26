import 'package:mosaic_server/src/generated/protocol.dart';
import 'package:mosaic_server/src/room/room_images.dart';
import 'package:mosaic_server/src/room/room_utils.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Given Room endpoint', (sessionBuilder, endpoints) {
    final session = sessionBuilder.build();

    StrokeInput makeStroke({
      String? gestureId,
      String id = 's1_0',
      String color = '#E85A46',
      double width = 0.026,
      List<StrokePoint>? points,
    }) => StrokeInput(
      gestureId: gestureId ?? 'g-$id',
      clientStrokeId: id,
      color: color,
      width: width,
      points:
          points ?? [StrokePoint(x: 0.1, y: 0.2), StrokePoint(x: 0.6, y: 0.7)],
    );

    Future<CreatedRoom> createWithPlayers(int count) async {
      final created = await endpoints.room.createRoom(sessionBuilder);
      for (var i = 1; i <= count; i++) {
        await endpoints.room.joinRoom(
          sessionBuilder,
          created.joinCode,
          'Player$i',
        );
      }
      return created;
    }

    group('when creating a room', () {
      test(
        'then returns a valid join code, waiting state, and host token',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);

          expect(RoomUtils.isValidJoinCode(created.joinCode), isTrue);
          expect(created.state, RoomState.waiting);
          expect(created.hostToken, isNotEmpty);
          expect(created.joinBaseUrl, isNotEmpty);

          final stored = await Room.db.findFirstRow(
            session,
            where: (t) => t.joinCode.equals(created.joinCode),
          );
          expect(stored, isNotNull);
          expect(stored!.hostToken, created.hostToken);
        },
      );

      test(
        'then deletes rooms older than 24 hours and keeps newer ones',
        () async {
          final now = DateTime.now().toUtc();
          final staleRoom = await Room.db.insertRow(
            session,
            Room(
              joinCode: 'OLD234',
              state: RoomState.waiting,
              createdAt: now.subtract(const Duration(hours: 25)),
              hostToken: 'stale-host-token',
            ),
          );
          await Participant.db.insertRow(
            session,
            Participant(
              roomId: staleRoom.id!,
              nickname: 'OldPlayer',
              token: 'stale-player-token',
              joinedAt: now.subtract(const Duration(hours: 25)),
            ),
          );
          final freshRoom = await Room.db.insertRow(
            session,
            Room(
              joinCode: 'NEW234',
              state: RoomState.waiting,
              createdAt: now.subtract(const Duration(hours: 23)),
              hostToken: 'fresh-host-token',
            ),
          );

          await endpoints.room.createRoom(sessionBuilder);

          expect(await Room.db.findById(session, staleRoom.id!), isNull);
          expect(
            await Participant.db.find(
              session,
              where: (t) => t.roomId.equals(staleRoom.id!),
            ),
            isEmpty,
          );
          expect(await Room.db.findById(session, freshRoom.id!), isNotNull);
        },
      );
    });

    group('when joining a room', () {
      test(
        'then trims inputs, normalizes code, and returns unique player token',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);
          final joined = await endpoints.room.joinRoom(
            sessionBuilder,
            '  ${created.joinCode.toLowerCase()}  ',
            '  Maya  ',
          );

          expect(joined.joinCode, created.joinCode);
          expect(joined.nickname, 'Maya');
          expect(joined.state, RoomState.waiting);
          expect(joined.playerToken, isNotEmpty);
          expect(joined.playerToken, isNot(created.hostToken));
        },
      );

      test('then rejects invalid join code format', () async {
        await expectLater(
          endpoints.room.joinRoom(sessionBuilder, 'BAD', 'Maya'),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.invalidCode,
            ),
          ),
        );
      });

      test('then rejects nonexistent room code', () async {
        await expectLater(
          endpoints.room.joinRoom(sessionBuilder, 'ZZZZZZ', 'Maya'),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.roomNotFound,
            ),
          ),
        );
      });

      test('then rejects ended rooms', () async {
        final room = await Room.db.insertRow(
          session,
          Room(
            joinCode: 'DONE22',
            state: RoomState.ended,
            createdAt: DateTime.now().toUtc(),
            hostToken: 'host-token',
          ),
        );

        await expectLater(
          endpoints.room.joinRoom(sessionBuilder, room.joinCode, 'Maya'),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.roomEnded,
            ),
          ),
        );
      });

      test('then rejects empty and overly long nicknames', () async {
        final created = await endpoints.room.createRoom(sessionBuilder);

        await expectLater(
          endpoints.room.joinRoom(sessionBuilder, created.joinCode, '   '),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.invalidNickname,
            ),
          ),
        );

        await expectLater(
          endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'A' * (RoomUtils.maxNicknameLength + 1),
          ),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.invalidNickname,
            ),
          ),
        );
      });

      test('then rejects duplicate nicknames case-insensitively', () async {
        final created = await endpoints.room.createRoom(sessionBuilder);
        await endpoints.room.joinRoom(sessionBuilder, created.joinCode, 'Alex');

        await expectLater(
          endpoints.room.joinRoom(sessionBuilder, created.joinCode, 'alex'),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.nicknameTaken,
            ),
          ),
        );
      });
    });

    group('when starting a room', () {
      test('then accepts both new easy image keys', () async {
        expect(
          RoomImages.allowedKeys,
          [
            'big_rainbow',
            'friendly_fish',
            'sunset_lighthouse',
            'cozy_island',
            'space_rocket',
          ],
        );

        for (final key in const ['big_rainbow', 'friendly_fish']) {
          final created = await createWithPlayers(2);
          final started = await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            key,
            60,
          );
          expect(started.state, RoomState.live);
          expect(started.imageKey, key);
        }
      });

      test('then rejects a wrong host token', () async {
        final created = await createWithPlayers(2);

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            'wrong-host-token',
            RoomImages.allowedKeys.first,
            90,
          ),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.unauthorized,
            ),
          ),
        );
      });

      test('then rejects an unknown imageKey', () async {
        final created = await createWithPlayers(2);

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'not-a-real-picture',
            90,
          ),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.invalidImageKey,
            ),
          ),
        );
      });

      test('then rejects an invalid timer duration', () async {
        final created = await createWithPlayers(2);

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            RoomImages.allowedKeys.first,
            45,
          ),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.invalidDuration,
            ),
          ),
        );
      });

      test('then rejects starting with only one player', () async {
        final created = await createWithPlayers(1);

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            RoomImages.allowedKeys.first,
            60,
          ),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.notEnoughPlayers,
            ),
          ),
        );
      });

      test('then rejects double start', () async {
        final created = await createWithPlayers(2);
        await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          RoomImages.allowedKeys.first,
          60,
        );

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            RoomImages.allowedKeys.first,
            60,
          ),
          throwsA(
            isA<RoomException>().having(
              (e) => e.code,
              'code',
              RoomErrorCode.roomNotWaiting,
            ),
          ),
        );
      });

      test('then assigns a 2x2 grid for 2 players and sets endsAt', () async {
        final created = await createWithPlayers(2);
        final snapshot = await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'sunset_lighthouse',
          120,
        );

        expect(snapshot.state, RoomState.live);
        expect(snapshot.imageKey, 'sunset_lighthouse');
        expect(snapshot.rows, 2);
        expect(snapshot.cols, 2);
        expect(snapshot.durationSeconds, 120);
        expect(snapshot.startedAt, isNotNull);
        expect(snapshot.endsAt, isNotNull);
        expect(
          snapshot.endsAt!.difference(snapshot.startedAt!),
          const Duration(seconds: 120),
        );
        expect(snapshot.players.map((p) => p.tileIndex).toList(), [0, 1]);
      });

      test('then assigns a 2x3 grid for 5 players with unique tiles', () async {
        final created = await createWithPlayers(5);
        final snapshot = await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'cozy_island',
          90,
        );

        expect(snapshot.rows, 2);
        expect(snapshot.cols, 3);
        expect(
          snapshot.players.map((p) => p.tileIndex).toList(),
          [0, 1, 2, 3, 4],
        );
      });

      test(
        'then assigns a 3x4 grid for 10 players with unique tiles',
        () async {
          final created = await createWithPlayers(10);
          final snapshot = await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'space_rocket',
            60,
          );

          expect(snapshot.rows, 3);
          expect(snapshot.cols, 4);
          final assigned = snapshot.players.map((p) => p.tileIndex).toList();
          expect(assigned, List.generate(10, (i) => i));
          expect(assigned.toSet().length, 10);
        },
      );

      test('then makes players beyond 16 spectators on a 4x4 grid', () async {
        final created = await createWithPlayers(18);
        final snapshot = await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'space_rocket',
          60,
        );

        expect(snapshot.rows, 4);
        expect(snapshot.cols, 4);
        expect(
          snapshot.players.take(16).map((p) => p.tileIndex).toList(),
          List.generate(16, (i) => i),
        );
        expect(
          snapshot.players.skip(16).map((p) => p.tileIndex).toList(),
          [null, null],
        );
      });

      test('then enforces unique tileIndex per room in the database', () async {
        final created = await createWithPlayers(2);
        await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'sunset_lighthouse',
          60,
        );

        final room = await Room.db.findFirstRow(
          session,
          where: (t) => t.joinCode.equals(created.joinCode),
        );

        await expectLater(
          Participant.db.insertRow(
            session,
            Participant(
              roomId: room!.id!,
              nickname: 'DuplicateTile',
              token: 'unique-dup-token',
              joinedAt: DateTime.now().toUtc(),
              tileIndex: 0,
            ),
          ),
          throwsA(isA<DatabaseQueryException>()),
        );
      });

      test(
        'then gives late joiners free tiles and makes overflow spectators',
        () async {
          final created = await createWithPlayers(2);
          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'sunset_lighthouse',
            60,
          );

          final late1 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Late1',
          );
          final late2 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Late2',
          );
          final spectator = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Spectator',
          );

          expect(late1.tileIndex, 2);
          expect(late2.tileIndex, 3);
          expect(spectator.tileIndex, isNull);
        },
      );
    });

    group('when enforcing timer and finishRoom', () {
      test(
        'then finishRoom is idempotent and rejects wrong host token',
        () async {
          final created = await createWithPlayers(2);
          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'sunset_lighthouse',
            60,
          );

          await expectLater(
            endpoints.room.finishRoom(
              sessionBuilder,
              created.joinCode,
              'bad-host-token',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          final first = await endpoints.room.finishRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
          );
          final second = await endpoints.room.finishRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
          );

          expect(first.state, RoomState.ended);
          expect(second.state, RoomState.ended);
          expect(second.endedAt, first.endedAt);
        },
      );

      test(
        'then allows stroke within 1s grace window and rejects after',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);
          final p1 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Alice',
          );
          await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Bob',
          );
          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'sunset_lighthouse',
            60,
          );

          final room = (await Room.db.findFirstRow(
            session,
            where: (t) => t.joinCode.equals(created.joinCode),
          ))!;

          // 400ms past endsAt -> still within 1s grace window -> allowed!
          await Room.db.updateRow(
            session,
            room.copyWith(
              endsAt: DateTime.now().toUtc().subtract(
                const Duration(milliseconds: 400),
              ),
            ),
          );
          final graceStroke = await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(id: 'grace-ok'),
          );
          expect(graceStroke, isNotNull);
          expect(graceStroke!.clientStrokeId, 'grace-ok');

          // 2s past endsAt -> rejected with timeUp and auto-finished to ended!
          await Room.db.updateRow(
            session,
            room.copyWith(
              endsAt: DateTime.now().toUtc().subtract(
                const Duration(seconds: 2),
              ),
            ),
          );
          await expectLater(
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              makeStroke(id: 'too-late'),
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.timeUp,
              ),
            ),
          );

          final after = await endpoints.room.resumeHost(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
          );
          expect(after.state, RoomState.ended);
        },
      );
    });

    group('when moderating tiles and players', () {
      test(
        'then clearTile verifies hostToken and deletes tile strokes',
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
            'cozy_island',
            90,
          );

          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(id: 'p1-s1'),
          );
          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p2.playerToken,
            makeStroke(id: 'p2-s1'),
          );

          await expectLater(
            endpoints.room.clearTile(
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

          await endpoints.room.clearTile(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            0,
          );

          final remaining = await Stroke.db.find(session);
          expect(remaining.map((s) => s.clientStrokeId).toList(), ['p2-s1']);
        },
      );

      test(
        'then removePlayer deletes strokes, invalidates token, and frees tile',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);
          final p1 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Alice',
          );
          await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Bob',
          );
          final started = await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'space_rocket',
            90,
          );
          final aliceId = started.players.first.id;

          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(id: 'alice-s1'),
          );

          // Wrong token cannot remove player.
          await expectLater(
            endpoints.room.removePlayer(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              aliceId,
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          final afterRemove = await endpoints.room.removePlayer(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            aliceId,
          );
          expect(afterRemove.playerCount, 1);
          expect(await Stroke.db.count(session), 0);

          // Removed player's token stops working immediately.
          await expectLater(
            endpoints.room.getMyTile(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          // Freed tile 0 is given to the next late joiner!
          final replacement = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Cara',
          );
          expect(replacement.tileIndex, 0);
        },
      );
    });

    group('when adding strokes', () {
      test(
        'then derives tileIndex from token and ignores duplicate IDs',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);
          final p1 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Alice',
          );
          await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Bob',
          );
          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'sunset_lighthouse',
            60,
          );

          final first = await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(id: 'dup-1'),
          );
          final second = await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(id: 'dup-1'),
          );

          expect(first, isNotNull);
          expect(second, isNotNull);
          expect(first!.tileIndex, 0);
          expect(second!.id, first.id);
          expect(await Stroke.db.count(session), 1);

          // Eyedropper arbitrary opaque #RRGGBB colour is normalized & accepted.
          final picked = await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(id: 'picked-1', color: '#3a7f9b'),
          );
          expect(picked?.color, '#3A7F9B');

          // Alpha hex and shorthand hex remain strictly rejected.
          await expectLater(
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              makeStroke(id: 'bad-alpha', color: '#3A7F9B80'),
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.invalidStroke,
              ),
            ),
          );
          await expectLater(
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              makeStroke(id: 'bad-short', color: '#379'),
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.invalidStroke,
              ),
            ),
          );
        },
      );

      test(
        'then rejects waiting rooms, wrong tokens, spectators, and bad data',
        () async {
          final created = await endpoints.room.createRoom(sessionBuilder);
          final p1 = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Alice',
          );
          await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Bob',
          );

          await expectLater(
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              makeStroke(),
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomNotWaiting,
              ),
            ),
          );

          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'cozy_island',
            90,
          );

          await expectLater(
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              'bad-token',
              makeStroke(),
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
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              makeStroke(points: [StrokePoint(x: 1.5, y: 0.2)]),
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.invalidStroke,
              ),
            ),
          );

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
          final spectator = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'Spec',
          );

          await expectLater(
            endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              spectator.playerToken,
              makeStroke(),
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.spectatorCannotDraw,
              ),
            ),
          );
        },
      );
    });

    group('when undoing gestures', () {
      test(
        'then removes whole multi-segment gesture (and eraser), ignores retries, and blocks late segments',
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

          // Gesture 1 (kept).
          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(gestureId: 'g1', id: 'g1_0'),
          );
          // Gesture 2 (2 segments + eraser gesture 3).
          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(gestureId: 'g2', id: 'g2_0'),
          );
          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(gestureId: 'g2', id: 'g2_1'),
          );
          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(gestureId: 'g3', id: 'g3_0', color: 'eraser'),
          );
          // Bob's gesture on tile 1 must remain untouched.
          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p2.playerToken,
            makeStroke(gestureId: 'b1', id: 'b1_0'),
          );

          // Undo eraser gesture 3.
          expect(
            await endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'g3',
            ),
            isTrue,
          );

          // Undo multi-segment gesture 2.
          expect(
            await endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'g2',
            ),
            isTrue,
          );

          // Retrying undo of g2 is idempotent and does NOT remove g1!
          expect(
            await endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'g2',
            ),
            isFalse,
          );

          // Late in-flight segment for g2 arriving after undo is ignored!
          final lateSeg = await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(gestureId: 'g2', id: 'g2_2'),
          );
          expect(lateSeg, isNull);

          final remaining = await Stroke.db.find(
            session,
            orderBy: (t) => t.id.asc(),
          );
          expect(
            remaining.map((s) => s.clientStrokeId).toList(),
            ['g1_0', 'b1_0'],
          );
        },
      );

      test(
        'then enforces token ownership, spectator block, and live-only state',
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

          // Waiting room rejected.
          await expectLater(
            endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'g1',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomNotWaiting,
              ),
            ),
          );

          await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'cozy_island',
            90,
          );

          await endpoints.room.addStroke(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
            makeStroke(gestureId: 'alice-g1', id: 'alice-g1_0'),
          );

          // Wrong token rejected.
          await expectLater(
            endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              'bad-token',
              'alice-g1',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          // Another player cannot undo Alice's gesture.
          await endpoints.room.undoGesture(
            sessionBuilder,
            created.joinCode,
            p2.playerToken,
            'alice-g1',
          );
          expect(await Stroke.db.count(session), 1);

          // Spectator rejected.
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
          await expectLater(
            endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              spec.playerToken,
              'alice-g1',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.spectatorCannotDraw,
              ),
            ),
          );

          // Ended room rejected.
          await endpoints.room.finishRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
          );
          await expectLater(
            endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'alice-g1',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomEnded,
              ),
            ),
          );
        },
      );
    });
  });

  withServerpod(
    'Given Room endpoint streaming',
    (sessionBuilder, endpoints) {
      group('when watching rooms and drawings', () {
        test(
          'then watchRoom emits players, start with timer/grid, and finish',
          () async {
            final created = await endpoints.room.createRoom(sessionBuilder);
            await endpoints.room.joinRoom(
              sessionBuilder,
              created.joinCode,
              'Alice',
            );

            final stream = endpoints.room.watchRoom(
              sessionBuilder,
              created.joinCode,
            );
            await flushEventQueue();

            await endpoints.room.joinRoom(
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
            await endpoints.room.finishRoom(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
            );

            final snapshots = await stream.take(4).toList();
            expect(snapshots[0].state, RoomState.waiting);
            expect(snapshots[2].state, RoomState.live);
            expect(snapshots[2].durationSeconds, 90);
            expect(snapshots[2].endsAt, isNotNull);
            expect(snapshots[3].state, RoomState.ended);
            expect(snapshots[3].endedAt, isNotNull);
          },
        );

        test(
          'then watchDrawing scopes strokes while live, broadcasts clears, and opens all strokes after end',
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
              'space_rocket',
              90,
            );

            // Fill remaining tiles so Spec is a spectator.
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

            // Pre-save strokes.
            await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              StrokeInput(
                gestureId: 'g-saved-0',
                clientStrokeId: 'saved-0',
                color: '#1A1714',
                width: 0.026,
                points: [StrokePoint(x: 0.1, y: 0.1)],
              ),
            );
            await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p2.playerToken,
              StrokeInput(
                gestureId: 'g-saved-1',
                clientStrokeId: 'saved-1',
                color: '#2563EB',
                width: 0.026,
                points: [StrokePoint(x: 0.2, y: 0.2)],
              ),
            );

            // Live stream scoping: host gets all, p1 gets only tile 0.
            final hostStream = endpoints.room.watchDrawing(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
            );
            final p1Stream = endpoints.room.watchDrawing(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
            );
            await flushEventQueue();

            await endpoints.room.clearTile(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
              0,
            );

            final hostEvents = await hostStream.take(3).toList();
            final p1Events = await p1Stream.take(2).toList();

            expect(hostEvents[0].stroke?.clientStrokeId, 'saved-0');
            expect(hostEvents[1].stroke?.clientStrokeId, 'saved-1');
            expect(hostEvents[2].type, DrawingEventType.tileCleared);
            expect(hostEvents[2].clearedTileIndex, 0);

            expect(p1Events[0].stroke?.clientStrokeId, 'saved-0');
            expect(p1Events[1].type, DrawingEventType.tileCleared);
            expect(p1Events[1].clearedTileIndex, 0);

            // Spectator denied while live.
            await expectLater(
              endpoints.room
                  .watchDrawing(
                    sessionBuilder,
                    created.joinCode,
                    spec.playerToken,
                  )
                  .first,
              throwsA(
                isA<RoomException>().having(
                  (e) => e.code,
                  'code',
                  RoomErrorCode.spectatorCannotDraw,
                ),
              ),
            );

            // Add another stroke on tile 0, test live gestureUndone, then finish room -> reveal!
            await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              StrokeInput(
                gestureId: 'g-after-clear',
                clientStrokeId: 'after-clear-0',
                color: '#E85A46',
                width: 0.026,
                points: [StrokePoint(x: 0.5, y: 0.5)],
              ),
            );
            await endpoints.room.finishRoom(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
            );

            // Once ended, player AND spectator read ALL tiles!
            final p1Reveal = await endpoints.room
                .watchDrawing(sessionBuilder, created.joinCode, p1.playerToken)
                .take(2)
                .toList();
            final specReveal = await endpoints.room
                .watchDrawing(
                  sessionBuilder,
                  created.joinCode,
                  spec.playerToken,
                )
                .take(2)
                .toList();

            expect(
              p1Reveal.map((e) => e.stroke?.clientStrokeId).toList(),
              ['saved-1', 'after-clear-0'],
            );
            expect(
              specReveal.map((e) => e.stroke?.clientStrokeId).toList(),
              ['saved-1', 'after-clear-0'],
            );

            // Outsider still rejected even after room ended.
            await expectLater(
              endpoints.room
                  .watchDrawing(sessionBuilder, created.joinCode, 'outsider')
                  .first,
              throwsA(
                isA<RoomException>().having(
                  (e) => e.code,
                  'code',
                  RoomErrorCode.unauthorized,
                ),
              ),
            );
          },
        );

        test(
          'then handles concurrent addStroke calls from 2 players and reports DB latency',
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

            // Parallel addStroke calls (verifies FOR SHARE allows concurrent draws).
            StrokeInput makeParallelStroke(String gid, String id) =>
                StrokeInput(
                  gestureId: gid,
                  clientStrokeId: id,
                  color: '#E85A46',
                  width: 0.026,
                  points: [
                    StrokePoint(x: 0.1, y: 0.2),
                    StrokePoint(x: 0.6, y: 0.7),
                  ],
                );

            final parallelResults = await Future.wait([
              for (var i = 0; i < 4; i++)
                endpoints.room.addStroke(
                  sessionBuilder,
                  created.joinCode,
                  p1.playerToken,
                  makeParallelStroke('par-a', 'par-a_$i'),
                ),
              for (var i = 0; i < 4; i++)
                endpoints.room.addStroke(
                  sessionBuilder,
                  created.joinCode,
                  p2.playerToken,
                  makeParallelStroke('par-b', 'par-b_$i'),
                ),
            ]);

            expect(parallelResults.whereType<PublicStroke>().length, 8);
            expect(
              parallelResults.take(4).every((s) => s?.tileIndex == 0),
              isTrue,
            );
            expect(
              parallelResults.skip(4).every((s) => s?.tileIndex == 1),
              isTrue,
            );

            // Verify JSON points round-trip from PostgreSQL via ORM read.
            final stored = await Stroke.db.find(
              sessionBuilder.build(),
              where: (t) => t.clientStrokeId.equals('par-a_0'),
            );
            expect(stored, hasLength(1));
            expect(stored.first.points, hasLength(2));
            expect(stored.first.points.first.x, 0.1);
            expect(stored.first.points.first.y, 0.2);

            // Warmup + 50 sequential addStroke calls for PostgreSQL latency measurement.
            for (var i = 0; i < 5; i++) {
              await endpoints.room.addStroke(
                sessionBuilder,
                created.joinCode,
                p1.playerToken,
                makeParallelStroke('warm', 'warm_$i'),
              );
            }
            final samplesMs = <double>[];
            for (var i = 0; i < 50; i++) {
              final sw = Stopwatch()..start();
              await endpoints.room.addStroke(
                sessionBuilder,
                created.joinCode,
                p1.playerToken,
                makeParallelStroke('bench', 'bench_$i'),
              );
              sw.stop();
              samplesMs.add(sw.elapsedMicroseconds / 1000.0);
            }
            samplesMs.sort();
            final avg = samplesMs.reduce((a, b) => a + b) / samplesMs.length;
            final p50 = samplesMs[samplesMs.length ~/ 2];
            final p95 = samplesMs[((samplesMs.length - 1) * 0.95).round()];
            // ignore: avoid_print
            print(
              'BENCH_AFTER_ADDSTROKE (n=${samplesMs.length}): '
              'min=${samplesMs.first.toStringAsFixed(2)}ms | '
              'p50=${p50.toStringAsFixed(2)}ms | '
              'avg=${avg.toStringAsFixed(2)}ms | '
              'p95=${p95.toStringAsFixed(2)}ms | '
              'max=${samplesMs.last.toStringAsFixed(2)}ms',
            );

            // Verify persistent submitStrokes stream (acks + undone tombstone + unauthorized).
            await endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'warm',
            );
            final acks = await endpoints.room
                .submitStrokes(
                  sessionBuilder,
                  created.joinCode,
                  p1.playerToken,
                  Stream.fromIterable([
                    makeParallelStroke('stream-g1', 'stream-g1_0'),
                    makeParallelStroke('warm', 'warm_late_1'),
                  ]),
                )
                .toList();
            expect(acks, ['stream-g1_0', 'undone:warm_late_1']);

            await expectLater(
              endpoints.room
                  .submitStrokes(
                    sessionBuilder,
                    created.joinCode,
                    'bad-token',
                    Stream.value(makeParallelStroke('bad-g', 'bad-g_0')),
                  )
                  .toList(),
              throwsA(
                isA<RoomException>().having(
                  (e) => e.code,
                  'code',
                  RoomErrorCode.unauthorized,
                ),
              ),
            );

            // Verify fill bucket payload persists in order behind strokes and undoes cleanly.
            final fillInput = StrokeInput(
              gestureId: 'fill-g1',
              clientStrokeId: 'fill-g1_0',
              color: '#2563EB',
              width: 0.026,
              points: [StrokePoint(x: 0.5, y: 0.5)],
              fillData: '128:10,20,40;11,18,42',
            );
            final savedFill = await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              fillInput,
            );
            expect(savedFill, isNotNull);
            expect(savedFill!.fillData, '128:10,20,40;11,18,42');

            final persistedFill = await Stroke.db.findFirstRow(
              sessionBuilder.build(),
              where: (t) => t.clientStrokeId.equals('fill-g1_0'),
            );
            expect(persistedFill?.fillData, '128:10,20,40;11,18,42');

            final undone = await endpoints.room.undoGesture(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              'fill-g1',
            );
            expect(undone, isTrue);
            expect(
              await Stroke.db.findFirstRow(
                sessionBuilder.build(),
                where: (t) => t.clientStrokeId.equals('fill-g1_0'),
              ),
              isNull,
            );

            // Reject invalid fillData through the real endpoint.
            await expectLater(
              endpoints.room.addStroke(
                sessionBuilder,
                created.joinCode,
                p1.playerToken,
                StrokeInput(
                  gestureId: 'bad-fill',
                  clientStrokeId: 'bad-fill_0',
                  color: '#2563EB',
                  width: 0.026,
                  points: [StrokePoint(x: 0.5, y: 0.5)],
                  fillData: '64:1,2,3',
                ),
              ),
              throwsA(
                isA<RoomException>().having(
                  (e) => e.code,
                  'code',
                  RoomErrorCode.invalidStroke,
                ),
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
