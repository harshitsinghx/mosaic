import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/widgets/stroke_canvas.dart';
import 'package:mosaic_client/mosaic_client.dart';

/// Measures host-side incremental `TileStrokeLayerCache` frame cost as strokes
/// accumulate across 4, 9, and 16 tiles over a simulated 60-second round
/// (1,200 segments/tile at 50 ms batches).
///
/// Run explicitly with:
///   flutter test bench/host_frame_bench_test.dart
void main() {
  test(
    'Host frame-time benchmark (cached incremental) for 4, 9, and 16 players',
    () async {
      final rng = math.Random(42);
      final now = DateTime.now().toUtc();

      List<RenderStroke> buildTileStrokes(int count, int tileIndex) {
        var x = 0.2;
        var y = 0.2;
        final colors = ['#1A1714', '#E85A46', '#2563EB', '#10B981'];
        return List.generate(count, (i) {
          final pts = <StrokePoint>[];
          for (var p = 0; p < 6; p++) {
            x = (x + (rng.nextDouble() - 0.5) * 0.05).clamp(0.02, 0.98);
            y = (y + (rng.nextDouble() - 0.5) * 0.05).clamp(0.02, 0.98);
            pts.add(StrokePoint(x: x, y: y));
          }
          return RenderStroke(
            key: '$tileIndex:g_${i ~/ 20}_$i',
            gestureId: 'g_${i ~/ 20}',
            color: colors[(tileIndex + i ~/ 40) % colors.length],
            width: 0.026,
            points: pts,
          );
        });
      }

      final checkpoints = [50, 200, 600, 1200];
      final maxTileStrokes = List.generate(
        16,
        (t) => buildTileStrokes(1200, t),
      );

      for (final playerCount in const [4, 9, 16]) {
        final tilePx = playerCount <= 4
            ? 300
            : playerCount <= 9
            ? 200
            : 150;
        final frameSize = ui.Size(tilePx.toDouble(), tilePx.toDouble());
        final tilesUpdatedPerFrame = ((playerCount * 20) / 60).ceil();
        final caches = List.generate(
          playerCount,
          (_) => TileStrokeLayerCache(),
        );
        final frameTimesMs = <double>[];
        final checkpointSummaries = <String>[];

        try {
          for (final segCount in checkpoints) {
            // Warm caches up to (segCount - 1) strokes (simulating prior frames).
            for (var t = 0; t < playerCount; t++) {
              caches[t].update(
                strokes: maxTileStrokes[t].sublist(0, segCount - 1),
                width: tilePx,
                height: tilePx,
                cacheEpoch: 0,
              );
            }

            final localMs = <double>[];
            for (var sample = 0; sample < 6; sample++) {
              // Alternate 1-new-segment incremental update + screen composite.
              final endLen = segCount + sample;
              if (endLen > 1200) break;
              final sw = Stopwatch()..start();
              for (var t = 0; t < tilesUpdatedPerFrame; t++) {
                caches[t].update(
                  strokes: maxTileStrokes[t].sublist(0, endLen),
                  width: tilePx,
                  height: tilePx,
                  cacheEpoch: 0,
                );
                final recorder = ui.PictureRecorder();
                final canvas = ui.Canvas(recorder);
                final img = caches[t].image;
                if (img != null) {
                  canvas.drawImageRect(
                    img,
                    ui.Rect.fromLTWH(
                      0,
                      0,
                      img.width.toDouble(),
                      img.height.toDouble(),
                    ),
                    ui.Offset.zero & frameSize,
                    ui.Paint(),
                  );
                }
                final pic = recorder.endRecording();
                pic.dispose();
              }
              sw.stop();
              final ms = sw.elapsedMicroseconds / 1000.0;
              localMs.add(ms);
              frameTimesMs.add(ms);
            }
            localMs.sort();
            checkpointSummaries.add(
              '${segCount}seg=${localMs[localMs.length ~/ 2].toStringAsFixed(2)}ms',
            );
          }

          // Simulate one frame where ALL tiles get 1 new segment at ~1200 strokes.
          for (var t = 0; t < playerCount; t++) {
            caches[t].update(
              strokes: maxTileStrokes[t].sublist(0, 1199),
              width: tilePx,
              height: tilePx,
              cacheEpoch: 0,
            );
          }
          final allTilesSw = Stopwatch()..start();
          for (var t = 0; t < playerCount; t++) {
            caches[t].update(
              strokes: maxTileStrokes[t],
              width: tilePx,
              height: tilePx,
              cacheEpoch: 0,
            );
            final recorder = ui.PictureRecorder();
            final canvas = ui.Canvas(recorder);
            final img = caches[t].image;
            if (img != null) {
              canvas.drawImageRect(
                img,
                ui.Rect.fromLTWH(
                  0,
                  0,
                  img.width.toDouble(),
                  img.height.toDouble(),
                ),
                ui.Offset.zero & frameSize,
                ui.Paint(),
              );
            }
            final pic = recorder.endRecording();
            pic.dispose();
          }
          allTilesSw.stop();

          frameTimesMs.sort();
          final p50 = frameTimesMs[((frameTimesMs.length - 1) * 0.50).round()];
          final p95 = frameTimesMs[((frameTimesMs.length - 1) * 0.95).round()];
          // ignore: avoid_print
          print(
            'HOST_FRAME_AFTER players=$playerCount tilePx=${tilePx}x$tilePx '
            'tiles/frame=$tilesUpdatedPerFrame | '
            'p50=${p50.toStringAsFixed(2)}ms | p95=${p95.toStringAsFixed(2)}ms | '
            'max=${frameTimesMs.last.toStringAsFixed(2)}ms | '
            'allTiles@1200seg=${(allTilesSw.elapsedMicroseconds / 1000.0).toStringAsFixed(2)}ms | '
            '${checkpointSummaries.join(", ")} '
            '(generated@${now.toIso8601String()})',
          );
        } finally {
          for (final c in caches) {
            c.dispose();
          }
        }
      }
    },
  );
}
