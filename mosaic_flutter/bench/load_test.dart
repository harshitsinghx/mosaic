import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:mosaic_client/mosaic_client.dart';

/// End-to-end load test against a LOCAL Mosaic Serverpod server.
///
/// Usage (from `mosaic_flutter`):
///   dart run bench/load_test.dart --players=4,9,16 --duration=60 --interval-ms=50 --log-path=<server.log>
///
/// Never point this at the live production site without explicit permission.
Future<void> main(List<String> args) async {
  var apiUrl = 'http://localhost:8080/';
  var playersList = [4, 9, 16];
  var durationSeconds = 60;
  var intervalMs = 50;
  var maxConcurrentPerPlayer = 4;
  var mode = 'rpc';
  String? serverLogPath;

  for (final arg in args) {
    if (arg.startsWith('--url=')) {
      apiUrl = arg.substring('--url='.length);
    } else if (arg.startsWith('--players=')) {
      playersList = arg
          .substring('--players='.length)
          .split(',')
          .map((s) => int.parse(s.trim()))
          .toList();
    } else if (arg.startsWith('--duration=')) {
      durationSeconds = int.parse(arg.substring('--duration='.length));
    } else if (arg.startsWith('--interval-ms=')) {
      intervalMs = int.parse(arg.substring('--interval-ms='.length));
    } else if (arg.startsWith('--max-inflight=')) {
      maxConcurrentPerPlayer = int.parse(
        arg.substring('--max-inflight='.length),
      );
    } else if (arg.startsWith('--mode=')) {
      mode = arg.substring('--mode='.length);
    } else if (arg.startsWith('--log-path=')) {
      serverLogPath = arg.substring('--log-path='.length);
    }
  }

  final parsedUri = Uri.parse(apiUrl);
  if (parsedUri.host != 'localhost' && parsedUri.host != '127.0.0.1') {
    stderr.writeln('Refusing to load test non-local host: ${parsedUri.host}');
    exit(2);
  }

  stdout.writeln(
    'Mosaic Load Test -> url=$apiUrl | mode=$mode | players=$playersList | '
    'duration=${durationSeconds}s | interval=${intervalMs}ms | '
    'maxInFlightPerPlayer=$maxConcurrentPerPlayer',
  );

  for (final playerCount in playersList) {
    final result = await _runScenario(
      apiUrl: apiUrl,
      mode: mode,
      playerCount: playerCount,
      durationSeconds: durationSeconds,
      intervalMs: intervalMs,
      maxConcurrentPerPlayer: maxConcurrentPerPlayer,
      serverLogPath: serverLogPath,
    );
    stdout.writeln(result.format());
    // Brief cooldown so server/GC settles between scenarios.
    await Future<void>.delayed(const Duration(seconds: 2));
  }
}

class _ScenarioResult {
  final int playerCount;
  final int durationSeconds;
  final int intervalMs;
  final int sent;
  final int received;
  final int errors;
  final double rps;
  final _Stats e2eMs;
  final _Stats rpcRttMs;
  final _Stats serverMs;
  final double? avgDbQueries;
  final int serverLogSamples;

  _ScenarioResult({
    required this.playerCount,
    required this.durationSeconds,
    required this.intervalMs,
    required this.sent,
    required this.received,
    required this.errors,
    required this.rps,
    required this.e2eMs,
    required this.rpcRttMs,
    required this.serverMs,
    required this.avgDbQueries,
    required this.serverLogSamples,
  });

  String format() {
    final serverLine = serverLogSamples > 0
        ? 'server_ms p50=${serverMs.p50.toStringAsFixed(1)} | '
              'p95=${serverMs.p95.toStringAsFixed(1)} | '
              'max=${serverMs.max.toStringAsFixed(1)} | '
              'avg_queries=${avgDbQueries?.toStringAsFixed(2)} (n=$serverLogSamples)'
        : 'server_ms (no log samples matched)';
    return [
      '=== PLAYERS=$playerCount | duration=${durationSeconds}s | interval=${intervalMs}ms ===',
      '  sent=$sent | received=$received | errors=$errors | rps=${rps.toStringAsFixed(1)}',
      '  e2e_ms    p50=${e2eMs.p50.toStringAsFixed(1)} | p95=${e2eMs.p95.toStringAsFixed(1)} | max=${e2eMs.max.toStringAsFixed(1)} (avg=${e2eMs.avg.toStringAsFixed(1)})',
      '  rpc_rtt   p50=${rpcRttMs.p50.toStringAsFixed(1)} | p95=${rpcRttMs.p95.toStringAsFixed(1)} | max=${rpcRttMs.max.toStringAsFixed(1)} (avg=${rpcRttMs.avg.toStringAsFixed(1)})',
      '  $serverLine',
    ].join('\n');
  }
}

class _Stats {
  final double min;
  final double p50;
  final double p95;
  final double max;
  final double avg;

  const _Stats({
    required this.min,
    required this.p50,
    required this.p95,
    required this.max,
    required this.avg,
  });

  static _Stats from(List<double> values) {
    if (values.isEmpty) {
      return const _Stats(min: 0, p50: 0, p95: 0, max: 0, avg: 0);
    }
    final sorted = List<double>.from(values)..sort();
    final sum = sorted.reduce((a, b) => a + b);
    final p50 = sorted[((sorted.length - 1) * 0.50).round()];
    final p95 = sorted[((sorted.length - 1) * 0.95).round()];
    return _Stats(
      min: sorted.first,
      p50: p50,
      p95: p95,
      max: sorted.last,
      avg: sum / sorted.length,
    );
  }
}

Future<_ScenarioResult> _runScenario({
  required String apiUrl,
  required String mode,
  required int playerCount,
  required int durationSeconds,
  required int intervalMs,
  required int maxConcurrentPerPlayer,
  required String? serverLogPath,
}) async {
  final hostClient = Client(apiUrl);
  final playerClients = List.generate(playerCount, (_) => Client(apiUrl));

  var logOffset = 0;
  if (serverLogPath != null) {
    final logFile = File(serverLogPath);
    if (await logFile.exists()) {
      logOffset = await logFile.length();
    }
  }

  final e2eSamplesMs = <double>[];
  final rpcSamplesMs = <double>[];
  final bucketSamples = <int, List<double>>{};
  var runStartMs = DateTime.now().millisecondsSinceEpoch;
  var sentCount = 0;
  var receivedCount = 0;
  var errorCount = 0;

  try {
    final created = await hostClient.room.createRoom();
    final code = created.joinCode;
    final hostToken = created.hostToken;

    final joinedPlayers = <JoinedRoom>[];
    for (var i = 0; i < playerCount; i++) {
      final joined = await playerClients[i].room.joinRoom(code, 'Bot${i + 1}');
      joinedPlayers.add(joined);
    }

    await hostClient.room.startRoom(
      code,
      hostToken,
      'sunset_lighthouse',
      120,
    );

    // Subscribe host live drawing stream and wait briefly for initial subscribe.
    final sub = hostClient.room.watchDrawing(code, hostToken).listen(
      (event) {
        if (event.type == DrawingEventType.stroke && event.stroke != null) {
          final receiveUs = DateTime.now().microsecondsSinceEpoch;
          final strokeId = event.stroke!.clientStrokeId;
          // Format: p<idx>_t<sendUs>_<seq>
          final parts = strokeId.split('_');
          if (parts.length >= 3 && parts[1].startsWith('t')) {
            final sendUs = int.tryParse(parts[1].substring(1));
            if (sendUs != null) {
              final ms = (receiveUs - sendUs) / 1000.0;
              e2eSamplesMs.add(ms);
              final sec =
                  ((DateTime.now().millisecondsSinceEpoch - runStartMs) ~/
                      10000) *
                  10;
              bucketSamples.putIfAbsent(sec, () => []).add(ms);
            }
          }
          receivedCount++;
        }
      },
      onError: (_) {},
    );

    await Future<void>.delayed(const Duration(milliseconds: 300));

    runStartMs = DateTime.now().millisecondsSinceEpoch;
    final benchStart = Stopwatch()..start();
    final deadlineMs = durationSeconds * 1000;
    final colors = [
      '#1A1714',
      '#E85A46',
      '#F59E0B',
      '#10B981',
      '#2563EB',
      '#9333EA',
    ];

    // Simulate all players drawing concurrently with realistic 6-point batches.
    await Future.wait(
      List.generate(playerCount, (idx) async {
        final client = playerClients[idx];
        final token = joinedPlayers[idx].playerToken;
        final rng = math.Random(1000 + idx);
        var gestureNum = 0;
        var seq = 0;
        var x = 0.1 + rng.nextDouble() * 0.8;
        var y = 0.1 + rng.nextDouble() * 0.8;
        var inFlight = 0;
        final completers = <Future<void>>[];

        StreamController<StrokeInput>? inCtrl;
        StreamSubscription<String>? ackSub;
        final pendingAckTimes = <String, int>{};
        if (mode == 'stream') {
          inCtrl = StreamController<StrokeInput>();
          ackSub = client.room
              .submitStrokes(code, token, inCtrl.stream)
              .listen(
                (ack) {
                  final nowUs = DateTime.now().microsecondsSinceEpoch;
                  final cleanAck = ack.startsWith('undone:')
                      ? ack.substring(7)
                      : ack;
                  final sentAt = pendingAckTimes.remove(cleanAck);
                  if (sentAt != null) {
                    rpcSamplesMs.add((nowUs - sentAt) / 1000.0);
                  }
                },
                onError: (_) {
                  errorCount++;
                },
              );
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }

        while (benchStart.elapsedMilliseconds < deadlineMs) {
          final tickStart = benchStart.elapsedMilliseconds;
          if (seq % 20 == 0) {
            gestureNum++;
            x = 0.1 + rng.nextDouble() * 0.8;
            y = 0.1 + rng.nextDouble() * 0.8;
          }

          final points = <StrokePoint>[];
          for (var p = 0; p < 6; p++) {
            x = (x + (rng.nextDouble() - 0.5) * 0.04).clamp(0.02, 0.98);
            y = (y + (rng.nextDouble() - 0.5) * 0.04).clamp(0.02, 0.98);
            points.add(StrokePoint(x: x, y: y));
          }

          if (mode == 'stream' && inCtrl != null) {
            final sendUs = DateTime.now().microsecondsSinceEpoch;
            final strokeId = 'p${idx}_t${sendUs}_$seq';
            final input = StrokeInput(
              gestureId: 'g${idx}_$gestureNum',
              clientStrokeId: strokeId,
              color: colors[idx % colors.length],
              width: 0.026,
              points: points,
            );
            pendingAckTimes[strokeId] = sendUs;
            seq++;
            sentCount++;
            inCtrl.add(input);
          } else if (inFlight < maxConcurrentPerPlayer) {
            final sendUs = DateTime.now().microsecondsSinceEpoch;
            final strokeId = 'p${idx}_t${sendUs}_$seq';
            final input = StrokeInput(
              gestureId: 'g${idx}_$gestureNum',
              clientStrokeId: strokeId,
              color: colors[idx % colors.length],
              width: 0.026,
              points: points,
            );
            seq++;
            sentCount++;
            inFlight++;
            final rpcSw = Stopwatch()..start();
            late final Future<void> fut;
            fut = client.room
                .addStroke(code, token, input)
                .then((_) {
                  rpcSw.stop();
                  rpcSamplesMs.add(rpcSw.elapsedMicroseconds / 1000.0);
                })
                .catchError((_) {
                  rpcSw.stop();
                  errorCount++;
                })
                .whenComplete(() {
                  inFlight--;
                });
            completers.add(fut);
          }

          final elapsedThisTick = benchStart.elapsedMilliseconds - tickStart;
          final sleepMs = intervalMs - elapsedThisTick;
          if (sleepMs > 0) {
            await Future<void>.delayed(Duration(milliseconds: sleepMs));
          }
        }

        if (inCtrl != null) {
          await inCtrl.close();
          final drain = DateTime.now().add(const Duration(seconds: 3));
          while (pendingAckTimes.isNotEmpty && DateTime.now().isBefore(drain)) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
          await ackSub?.cancel();
        } else {
          await Future.wait(completers);
        }
      }),
    );

    benchStart.stop();
    // Wait up to 3s for trailing WebSocket events to arrive.
    final drainEnd = DateTime.now().add(const Duration(seconds: 3));
    while (receivedCount < sentCount - errorCount &&
        DateTime.now().isBefore(drainEnd)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    await sub.cancel();
    await hostClient.room.finishRoom(code, hostToken);

    final actualSeconds = benchStart.elapsedMilliseconds / 1000.0;
    final bucketKeys = bucketSamples.keys.toList()..sort();
    final timeline = bucketKeys
        .map((k) {
          final st = _Stats.from(bucketSamples[k]!);
          return '${k}s:p50=${st.p50.toStringAsFixed(0)}ms(n=${bucketSamples[k]!.length})';
        })
        .join(' | ');
    stdout.writeln('  timeline: $timeline');
    final serverStats = await _readServerLogDelta(serverLogPath, logOffset);

    return _ScenarioResult(
      playerCount: playerCount,
      durationSeconds: durationSeconds,
      intervalMs: intervalMs,
      sent: sentCount,
      received: receivedCount,
      errors: errorCount,
      rps: sentCount / actualSeconds,
      e2eMs: _Stats.from(e2eSamplesMs),
      rpcRttMs: _Stats.from(rpcSamplesMs),
      serverMs: _Stats.from(serverStats.durationsMs),
      avgDbQueries: serverStats.queries.isEmpty
          ? null
          : serverStats.queries.reduce((a, b) => a + b) /
                serverStats.queries.length,
      serverLogSamples: serverStats.durationsMs.length,
    );
  } finally {
    hostClient.close();
    for (final c in playerClients) {
      c.close();
    }
  }
}

Future<({List<double> durationsMs, List<int> queries})> _readServerLogDelta(
  String? path,
  int startOffset,
) async {
  final durations = <double>[];
  final queries = <int>[];
  if (path == null) return (durationsMs: durations, queries: queries);

  final file = File(path);
  if (!await file.exists()) return (durationsMs: durations, queries: queries);

  final raf = await file.open();
  try {
    final len = await raf.length();
    if (len <= startOffset) return (durationsMs: durations, queries: queries);
    await raf.setPosition(startOffset);
    final bytes = await raf.read(len - startOffset);
    final text = String.fromCharCodes(bytes);
    final pattern = RegExp(
      r'room\.addStroke\s+queries=(\d+),\s+duration=([\d.]+)(ms|s)',
    );
    for (final m in pattern.allMatches(text)) {
      final q = int.parse(m.group(1)!);
      final rawDur = double.parse(m.group(2)!);
      final unit = m.group(3)!;
      durations.add(unit == 's' ? rawDur * 1000.0 : rawDur);
      queries.add(q);
    }
  } finally {
    await raf.close();
  }
  return (durationsMs: durations, queries: queries);
}
