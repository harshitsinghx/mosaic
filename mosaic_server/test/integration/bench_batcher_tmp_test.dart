import 'dart:convert';

import 'package:mosaic_server/src/generated/protocol.dart';
import 'package:mosaic_server/src/room/stroke_batcher.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod(
    'Bench batcher vs direct CTE',
    (sessionBuilder, endpoints) {
      test('measure batch of 16 vs 16 parallel addStroke', () async {
        final created = await endpoints.room.createRoom(sessionBuilder);
        final tokens = <String>[];
        for (var i = 0; i < 16; i++) {
          final j = await endpoints.room.joinRoom(
            sessionBuilder,
            created.joinCode,
            'P$i',
          );
          tokens.add(j.playerToken);
        }
        await endpoints.room.startRoom(
          sessionBuilder,
          created.joinCode,
          created.hostToken,
          'sunset_lighthouse',
          120,
        );

        final sessions = List.generate(16, (_) => sessionBuilder.build());
        StrokeInput make(int p, int i) => StrokeInput(
          gestureId: 'g${p}_$i',
          clientStrokeId: 's${p}_$i',
          color: '#E85A46',
          width: 0.026,
          points: [
            for (var k = 0; k < 6; k++) StrokePoint(x: 0.1 + k * 0.1, y: 0.5),
          ],
        );

        // Warmup batch
        await Future.wait([
          for (var p = 0; p < 16; p++)
            StrokeWriteBatcher.enqueue(
              sessions[p],
              normalizedCode: created.joinCode,
              cleanedToken: tokens[p],
              stroke: make(p, 0),
            ),
        ]);

        // Measure 20 waves of 16 players with batcher.
        final swBatch = Stopwatch()..start();
        for (var i = 1; i <= 20; i++) {
          await Future.wait([
            for (var p = 0; p < 16; p++)
              StrokeWriteBatcher.enqueue(
                sessions[p],
                normalizedCode: created.joinCode,
                cleanedToken: tokens[p],
                stroke: make(p, i),
              ),
          ]);
        }
        swBatch.stop();
        // ignore: avoid_print
        print(
          'BATCHER 20x16=${swBatch.elapsedMilliseconds}ms '
          '(${(swBatch.elapsedMilliseconds / 20).toStringAsFixed(2)}ms/wave, '
          '${(320 * 1000 / swBatch.elapsedMilliseconds).toStringAsFixed(1)} strokes/s)',
        );

        // Measure 20 waves of 16 players with direct addStroke CTE.
        final swDirect = Stopwatch()..start();
        for (var i = 21; i <= 40; i++) {
          await Future.wait([
            for (var p = 0; p < 16; p++)
              endpoints.room.addStroke(
                sessionBuilder,
                created.joinCode,
                tokens[p],
                make(p, i),
              ),
          ]);
        }
        swDirect.stop();
        // ignore: avoid_print
        print(
          'DIRECT 20x16=${swDirect.elapsedMilliseconds}ms '
          '(${(swDirect.elapsedMilliseconds / 20).toStringAsFixed(2)}ms/wave, '
          '${(320 * 1000 / swDirect.elapsedMilliseconds).toStringAsFixed(1)} strokes/s)',
        );
        expect(jsonEncode({'ok': true}), contains('ok'));
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
