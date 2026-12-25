import 'package:mosaic_server/src/generated/protocol.dart';
import 'package:mosaic_server/src/room/room_images.dart';
import 'package:mosaic_server/src/room/room_utils.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Given Room endpoint', (sessionBuilder, endpoints) {
    final session = sessionBuilder.build();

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

          final staleAfter = await Room.db.findById(session, staleRoom.id!);
          final staleParticipants = await Participant.db.find(
            session,
            where: (t) => t.roomId.equals(staleRoom.id!),
          );
          final freshAfter = await Room.db.findById(session, freshRoom.id!);

          expect(staleAfter, isNull);
          expect(staleParticipants, isEmpty);
          expect(freshAfter, isNotNull);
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

      test('then rejects a wrong host token', () async {
        final created = await createWithPlayers(2);

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            'wrong-host-token',
            RoomImages.allowedKeys.first,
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

      test('then rejects starting with only one player', () async {
        final created = await createWithPlayers(1);

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            RoomImages.allowedKeys.first,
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
        );

        await expectLater(
          endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            RoomImages.allowedKeys.first,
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

      test('then assigns a 2x2 grid for 2 players in join order', () async {
        final created = await createWithPlayers(2);
        final snapshot = await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'sunset_lighthouse',
        );

        expect(snapshot.state, RoomState.live);
        expect(snapshot.imageKey, 'sunset_lighthouse');
        expect(snapshot.rows, 2);
        expect(snapshot.cols, 2);
        expect(snapshot.startedAt, isNotNull);
        expect(snapshot.players.map((p) => p.tileIndex).toList(), [0, 1]);
      });

      test('then assigns a 2x3 grid for 5 players with unique tiles', () async {
        final created = await createWithPlayers(5);
        final snapshot = await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'cozy_island',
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
          );

          expect(snapshot.rows, 3);
          expect(snapshot.cols, 4);
          final assigned = snapshot.players.map((p) => p.tileIndex).toList();
          expect(assigned, List.generate(10, (i) => i));
          expect(assigned.toSet().length, 10);
        },
      );

      test(
        'then makes players beyond 16 spectators on a 4x4 grid',
        () async {
          final created = await createWithPlayers(18);
          final snapshot = await endpoints.room.startRoom(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
            'space_rocket',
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
        },
      );

      test('then enforces unique tileIndex per room in the database', () async {
        final created = await createWithPlayers(2);
        await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'sunset_lighthouse',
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
          );

          // 2x2 grid has 4 tiles: 0,1 used -> 2,3 free -> next is spectator.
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

          expect(late1.state, RoomState.live);
          expect(late1.tileIndex, 2);
          expect(late1.imageKey, 'sunset_lighthouse');
          expect(late1.rows, 2);
          expect(late1.cols, 2);

          expect(late2.tileIndex, 3);

          expect(spectator.state, RoomState.live);
          expect(spectator.tileIndex, isNull);

          final specAssignment = await endpoints.room.getMyTile(
            sessionBuilder,
            created.joinCode,
            spectator.playerToken,
          );
          expect(specAssignment.isSpectator, isTrue);
          expect(specAssignment.tileIndex, isNull);
        },
      );

      test(
        'then getMyTile and resumeHost verify tokens strictly',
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
            'cozy_island',
          );

          final assignment = await endpoints.room.getMyTile(
            sessionBuilder,
            created.joinCode,
            p1.playerToken,
          );
          expect(assignment.nickname, 'Alice');
          expect(assignment.tileIndex, 0);
          expect(assignment.imageKey, 'cozy_island');
          expect(assignment.isSpectator, isFalse);

          await expectLater(
            endpoints.room.getMyTile(
              sessionBuilder,
              created.joinCode,
              'bad-player-token',
            ),
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.unauthorized,
              ),
            ),
          );

          final resumed = await endpoints.room.resumeHost(
            sessionBuilder,
            created.joinCode,
            created.hostToken,
          );
          expect(resumed.state, RoomState.live);
          expect(resumed.snapshot.imageKey, 'cozy_island');
          expect(resumed.snapshot.rows, 2);
          expect(resumed.snapshot.cols, 2);

          await expectLater(
            endpoints.room.resumeHost(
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
        },
      );
    });

    group('when adding strokes', () {
      StrokeInput makeStroke({
        String id = 's1_0',
        String color = '#E85A46',
        double width = 0.026,
        List<StrokePoint>? points,
      }) => StrokeInput(
        clientStrokeId: id,
        color: color,
        width: width,
        points:
            points ??
            [StrokePoint(x: 0.1, y: 0.2), StrokePoint(x: 0.6, y: 0.7)],
      );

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

          expect(first.tileIndex, 0);
          expect(second.id, first.id);

          final count = await Stroke.db.count(session);
          expect(count, 1);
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

          // Waiting room rejected.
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
          );

          // Wrong token rejected.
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

          // Out-of-range coordinates rejected.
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

          // Fill remaining 2 tiles (2x2 grid) then add spectator.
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
  });

  withServerpod(
    'Given Room endpoint streaming',
    (sessionBuilder, endpoints) {
      group('when watching a room', () {
        test(
          'then emits current players, subsequent joins, and game start with grid and imageKey',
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
            );

            final snapshots = await stream.take(3).toList();

            expect(
              snapshots.map((s) => s.players.map((p) => p.nickname).toList()),
              [
                ['Alice'],
                ['Alice', 'Bob'],
                ['Alice', 'Bob'],
              ],
            );
            expect(snapshots[0].state, RoomState.waiting);
            expect(snapshots[2].state, RoomState.live);
            expect(snapshots[2].imageKey, 'sunset_lighthouse');
            expect(snapshots[2].rows, 2);
            expect(snapshots[2].cols, 2);
            expect(
              snapshots[2].players.map((p) => p.tileIndex).toList(),
              [0, 1],
            );
          },
        );

        test('then emits roomNotFound error for unknown room', () async {
          final stream = endpoints.room.watchRoom(sessionBuilder, 'ZZZZZZ');
          await expectLater(
            stream.first,
            throwsA(
              isA<RoomException>().having(
                (e) => e.code,
                'code',
                RoomErrorCode.roomNotFound,
              ),
            ),
          );
        });

        test(
          'then watchStrokes sends saved then live strokes scoped to host vs player',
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
            );

            // Pre-save one stroke on tile 0 and one on tile 1.
            await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              StrokeInput(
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
                clientStrokeId: 'saved-1',
                color: '#2563EB',
                width: 0.026,
                points: [StrokePoint(x: 0.2, y: 0.2)],
              ),
            );

            final hostStream = endpoints.room.watchStrokes(
              sessionBuilder,
              created.joinCode,
              created.hostToken,
            );
            final p1Stream = endpoints.room.watchStrokes(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
            );
            await flushEventQueue();

            // Send live strokes from both players.
            await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p2.playerToken,
              StrokeInput(
                clientStrokeId: 'live-1',
                color: '#E85A46',
                width: 0.012,
                points: [StrokePoint(x: 0.3, y: 0.3)],
              ),
            );
            await endpoints.room.addStroke(
              sessionBuilder,
              created.joinCode,
              p1.playerToken,
              StrokeInput(
                clientStrokeId: 'live-0',
                color: '#10B981',
                width: 0.052,
                points: [StrokePoint(x: 0.4, y: 0.4)],
              ),
            );

            final hostReceived = await hostStream.take(4).toList();
            final p1Received = await p1Stream.take(2).toList();

            expect(
              hostReceived.map((s) => s.clientStrokeId).toList(),
              ['saved-0', 'saved-1', 'live-1', 'live-0'],
            );
            // Player 1 receives ONLY tile 0 strokes (saved + live).
            expect(
              p1Received.map((s) => s.clientStrokeId).toList(),
              ['saved-0', 'live-0'],
            );
            expect(p1Received.every((s) => s.tileIndex == 0), isTrue);

            // Unauthorized caller is rejected.
            final badStream = endpoints.room.watchStrokes(
              sessionBuilder,
              created.joinCode,
              'wrong-token',
            );
            await expectLater(
              badStream.first,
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
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
