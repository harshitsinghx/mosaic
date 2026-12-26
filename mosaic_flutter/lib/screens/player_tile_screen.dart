import 'dart:async';
import 'dart:collection';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../config/drawing_palette.dart';
import '../config/fill_bucket.dart';
import '../config/game_pictures.dart';
import '../config/image_pixel_sampler.dart';
import '../config/round_timer.dart';
import '../state/drawing_provider.dart';
import '../state/room_providers.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/countdown_pill.dart';
import '../widgets/mosaic_surface.dart';
import '../widgets/stroke_canvas.dart';
import 'home_screen.dart';
import 'reveal_screen.dart';

/// Displays either a player's interactive live drawing canvas (with faint tile
/// guide toggle, Undo, 8 colours, 3 brush sizes, eraser, and server-synced
/// timer) or a friendly spectator message. Transitions automatically to
/// [RevealScreen] when the game ends.
class PlayerTileScreen extends ConsumerStatefulWidget {
  final String joinCode;
  final String playerToken;
  final String nickname;
  final PlayerAssignment? initialAssignment;

  const PlayerTileScreen({
    super.key,
    required this.joinCode,
    required this.playerToken,
    required this.nickname,
    this.initialAssignment,
  });

  @override
  ConsumerState<PlayerTileScreen> createState() => _PlayerTileScreenState();
}

class _PlayerTileScreenState extends ConsumerState<PlayerTileScreen> {
  static const Duration _segmentFlushInterval = Duration(milliseconds: 80);
  static const int _maxConcurrentSends = 4;
  static const double _minPointDistance = 0.002;
  static const int _maxSegmentPoints = 200;

  PlayerAssignment? _assignment;
  Duration? _initialServerOffset;
  String? _errorMessage;
  bool _isLoading = false;
  bool _navigatedToReveal = false;
  bool _timeLocked = false;

  String _selectedColor = DrawingPalette.colors.first.hex;
  List<String> _recentPickedColors = const [];
  bool _isEraser = false;
  bool _isEyedropper = false;
  bool _isBucket = false;
  bool _isFilling = false;
  bool _isPickingColor = false;
  double _selectedWidth = DrawingPalette.brushSizes[1].width;
  bool _showGuide = true;

  bool _isDrawing = false;
  bool _isUndoing = false;
  String _activeGestureId = '';
  int _strokeCounter = 0;
  int _segmentIndex = 0;
  List<StrokePoint> _activePoints = [];
  Timer? _flushTimer;

  int _lastClearVersion = 0;
  final List<RenderStroke> _pendingStrokes = [];
  final Set<String> _localUndoneGestures = {};
  final Queue<({StrokeInput input, String pendingKey})> _sendQueue = Queue();
  final Map<String, String> _pendingStreamAcks = {};
  StreamController<StrokeInput>? _strokeOutCtrl;
  StreamSubscription<String>? _strokeAckSub;
  Timer? _strokeReconnectTimer;
  bool _strokeStreamReady = false;
  int _inFlightSends = 0;
  String? _sendError;

  DrawingStreamKey get _drawingKey =>
      (joinCode: widget.joinCode, token: widget.playerToken);

  String get _activeColorToken =>
      _isEraser ? DrawingPalette.eraserToken : _selectedColor;

  @override
  void initState() {
    super.initState();
    _assignment = widget.initialAssignment;
    final initial = widget.initialAssignment;
    if (initial != null) {
      _initialServerOffset = RoundTimer.computeServerOffset(
        serverNow: initial.serverNow,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _openStrokeStream());
    } else {
      unawaited(_fetchMyTile());
    }
  }

  @override
  void dispose() {
    _flushTimer?.cancel();
    _closeStrokeStream();
    super.dispose();
  }

  void _openStrokeStream() {
    if (!mounted || _timeLocked || _strokeStreamReady) return;
    final assignment = _assignment;
    if (assignment == null ||
        assignment.isSpectator ||
        assignment.tileIndex == null) {
      return;
    }

    _strokeReconnectTimer?.cancel();
    _strokeReconnectTimer = null;

    final ctrl = StreamController<StrokeInput>();
    try {
      final ackStream = ref
          .read(serverClientProvider)
          .room
          .submitStrokes(widget.joinCode, widget.playerToken, ctrl.stream);
      _strokeOutCtrl = ctrl;
      _strokeStreamReady = true;
      _strokeAckSub = ackStream.listen(
        (ack) {
          if (!mounted) return;
          final isUndone = ack.startsWith('undone:');
          final cleanId = isUndone ? ack.substring(7) : ack;
          final pendingKey = _pendingStreamAcks.remove(cleanId);
          if (pendingKey == null) return;
          if (isUndone) {
            setState(() {
              _pendingStrokes.removeWhere((s) => s.key == pendingKey);
            });
          } else {
            // Keep pending overlay briefly if watchDrawing hasn't flushed this
            // frame yet so the player never sees a 1-frame stroke blink.
            Timer(const Duration(milliseconds: 60), () {
              if (!mounted) return;
              setState(() {
                _pendingStrokes.removeWhere((s) => s.key == pendingKey);
              });
            });
          }
        },
        onError: (Object error) {
          if (!mounted) return;
          _handleStrokeStreamError(error);
        },
        onDone: () {
          if (!mounted) return;
          _closeStrokeStream();
          if (!_timeLocked && !_navigatedToReveal) {
            _scheduleStrokeStreamReconnect();
          }
        },
        cancelOnError: true,
      );
    } catch (_) {
      unawaited(ctrl.close());
      _strokeOutCtrl = null;
      _strokeStreamReady = false;
    }
  }

  void _handleStrokeStreamError(Object error) {
    _closeStrokeStream();
    if (error is RoomException) {
      if (error.code == RoomErrorCode.unauthorized) {
        unawaited(_handleRemovedOrInvalid(error.message));
        return;
      }
      if (error.code == RoomErrorCode.timeUp ||
          error.code == RoomErrorCode.roomEnded) {
        setState(() {
          _timeLocked = true;
          _pendingStrokes.clear();
          _pendingStreamAcks.clear();
        });
        return;
      }
    }
    _scheduleStrokeStreamReconnect();
  }

  void _scheduleStrokeStreamReconnect() {
    if (!mounted || _timeLocked || _navigatedToReveal) return;
    _strokeReconnectTimer?.cancel();
    _strokeReconnectTimer = Timer(
      const Duration(seconds: 1),
      _openStrokeStream,
    );
  }

  void _closeStrokeStream() {
    _strokeStreamReady = false;
    _strokeReconnectTimer?.cancel();
    _strokeReconnectTimer = null;
    final sub = _strokeAckSub;
    _strokeAckSub = null;
    if (sub != null) unawaited(sub.cancel());
    final ctrl = _strokeOutCtrl;
    _strokeOutCtrl = null;
    if (ctrl != null && !ctrl.isClosed) unawaited(ctrl.close());
  }

  Future<void> _fetchMyTile() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(serverClientProvider)
          .room
          .getMyTile(widget.joinCode, widget.playerToken);
      if (!mounted) return;
      if (result.state == RoomState.ended) {
        _openReveal(
          rows: result.rows ?? 2,
          cols: result.cols ?? 2,
          imageKey: result.imageKey,
        );
        return;
      }
      setState(() {
        _assignment = result;
        _initialServerOffset = RoundTimer.computeServerOffset(
          serverNow: result.serverNow,
        );
        _isLoading = false;
      });
      _openStrokeStream();
    } on RoomException catch (error) {
      if (!mounted) return;
      if (error.code == RoomErrorCode.unauthorized ||
          error.code == RoomErrorCode.roomNotFound ||
          error.code == RoomErrorCode.invalidCode) {
        await _handleRemovedOrInvalid(error.message);
        return;
      }
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyRoomError(error);
        _isLoading = false;
      });
    }
  }

  Future<void> _handleRemovedOrInvalid(String message) async {
    await SessionStorage.clear();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message.contains('invalid')
              ? 'You were removed from the room.'
              : message,
        ),
      ),
    );
  }

  void _openReveal({
    required int rows,
    required int cols,
    required String? imageKey,
  }) {
    if (_navigatedToReveal || !mounted) return;
    _flushTimer?.cancel();
    _flushTimer = null;
    _navigatedToReveal = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RevealScreen(
          joinCode: widget.joinCode,
          token: widget.playerToken,
          isHost: false,
          rows: rows,
          cols: cols,
          imageKey: imageKey,
          playerTileIndex: _assignment?.tileIndex,
        ),
      ),
    );
  }

  Future<void> _pickColorAt({
    required Offset localPosition,
    required Size size,
    required String assetPath,
    required int rows,
    required int cols,
    required int row,
    required int col,
  }) async {
    if (_isPickingColor) return;
    setState(() => _isPickingColor = true);
    try {
      final pixels = await ImagePixelSampler.loadAsset(assetPath);
      final normalized = DrawingPalette.normalizePoint(
        localPosition: localPosition,
        size: size,
      );
      final hex = pixels.sampleTileHex(
        rows: rows,
        cols: cols,
        row: row,
        col: col,
        localX: normalized.x,
        localY: normalized.y,
      );
      if (!mounted) return;
      setState(() {
        _selectedColor = hex;
        _recentPickedColors = DrawingPalette.recordRecentColor(
          _recentPickedColors,
          hex,
        );
        _isEraser = false;
        _isBucket = false;
        _isEyedropper = false;
        _isPickingColor = false;
        _sendError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isEyedropper = false;
        _isPickingColor = false;
        _sendError = 'Could not read colour from the picture.';
      });
    }
  }

  Future<void> _applyFillAt({
    required Offset localPosition,
    required Size size,
    required int tileIndex,
    required List<RenderStroke> currentStrokes,
  }) async {
    if (_isFilling || _timeLocked) return;
    final fillColor = _selectedColor.trim().toUpperCase();
    final normalized = DrawingPalette.normalizePoint(
      localPosition: localPosition,
      size: size,
    );

    setState(() {
      _isFilling = true;
      _sendError = null;
    });

    try {
      // Snapshot ONLY drawn strokes/erasers/fills (never the faint guide).
      final snapshots = [
        for (final s in currentStrokes)
          FillStrokeSnapshot(
            color: s.color,
            width: s.width,
            points: [for (final p in s.points) (x: p.x, y: p.y)],
            fillData: s.fillData,
          ),
      ];

      final fillData = await FillBucket.computeFillAsync(
        strokes: snapshots,
        seedX: normalized.x,
        seedY: normalized.y,
        fillHexColor: fillColor,
      );
      if (!mounted || fillData == null || _timeLocked) return;

      _strokeCounter++;
      final gestureId =
          'f-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$_strokeCounter';
      final clientStrokeId = '${gestureId}_0';
      final pendingKey = '$tileIndex:$clientStrokeId';
      final seedPoint = StrokePoint(x: normalized.x, y: normalized.y);

      final renderFill = RenderStroke(
        key: pendingKey,
        gestureId: gestureId,
        color: fillColor,
        width: _selectedWidth,
        points: [seedPoint],
        fillData: fillData,
      );

      setState(() {
        _pendingStrokes.add(renderFill);
      });

      final input = StrokeInput(
        gestureId: gestureId,
        clientStrokeId: clientStrokeId,
        color: fillColor,
        width: _selectedWidth,
        points: [seedPoint],
        fillData: fillData,
      );

      // Enqueue strictly behind any pending strokes on the same FIFO stream.
      final streamCtrl = _strokeOutCtrl;
      if (_strokeStreamReady && streamCtrl != null && !streamCtrl.isClosed) {
        _pendingStreamAcks[clientStrokeId] = pendingKey;
        streamCtrl.add(input);
      } else {
        // RPC fallback: wait briefly for any in-flight strokes so pending
        // strokes are always ordered before the fill in PostgreSQL.
        while (_inFlightSends > 0 || _sendQueue.isNotEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          if (!mounted) return;
        }
        if (_localUndoneGestures.contains(gestureId)) return;
        await _sendSegment(input, pendingKey);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _sendError = 'Could not fill that area.');
    } finally {
      if (mounted) {
        setState(() => _isFilling = false);
      }
    }
  }

  void _startStroke(Offset localPosition, Size size) {
    if (_timeLocked) return;
    final normalized = DrawingPalette.normalizePoint(
      localPosition: localPosition,
      size: size,
    );
    _strokeCounter++;
    // One gestureId shared by every ~100ms segment until finger/mouse lifts.
    _activeGestureId =
        'g-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$_strokeCounter';
    _segmentIndex = 0;

    setState(() {
      _isDrawing = true;
      _sendError = null;
      _activePoints = [StrokePoint(x: normalized.x, y: normalized.y)];
    });

    _flushTimer?.cancel();
    _flushTimer = Timer.periodic(_segmentFlushInterval, (_) {
      _flushActiveSegment(isFinal: false);
    });
  }

  void _extendStroke(Offset localPosition, Size size) {
    if (!_isDrawing || _timeLocked) return;
    final normalized = DrawingPalette.normalizePoint(
      localPosition: localPosition,
      size: size,
    );
    final last = _activePoints.isNotEmpty ? _activePoints.last : null;
    if (last != null) {
      final dx = normalized.x - last.x;
      final dy = normalized.y - last.y;
      if ((dx * dx + dy * dy) < (_minPointDistance * _minPointDistance)) {
        return;
      }
    }

    setState(() {
      _activePoints = [
        ..._activePoints,
        StrokePoint(x: normalized.x, y: normalized.y),
      ];
    });

    if (_activePoints.length >= _maxSegmentPoints) {
      _flushActiveSegment(isFinal: false);
    }
  }

  void _endStroke() {
    if (!_isDrawing) return;
    _flushTimer?.cancel();
    _flushTimer = null;
    _flushActiveSegment(isFinal: true);
    setState(() {
      _isDrawing = false;
      _activePoints = [];
      _activeGestureId = '';
    });
  }

  void _flushActiveSegment({required bool isFinal}) {
    if (_activePoints.isEmpty || _activeGestureId.isEmpty) return;
    if (!isFinal && _activePoints.length < 2) return;

    final batchPoints = List<StrokePoint>.from(_activePoints);
    final gestureId = _activeGestureId;
    final clientStrokeId = '${gestureId}_${_segmentIndex++}';
    final color = _activeColorToken;
    final width = _selectedWidth;
    final tileIndex = _assignment?.tileIndex;
    if (tileIndex == null) return;

    final pendingKey = '$tileIndex:$clientStrokeId';
    final renderStroke = RenderStroke(
      key: pendingKey,
      gestureId: gestureId,
      color: color,
      width: width,
      points: batchPoints,
    );

    setState(() {
      _pendingStrokes.add(renderStroke);
      _activePoints = isFinal ? [] : [batchPoints.last];
    });

    final input = StrokeInput(
      gestureId: gestureId,
      clientStrokeId: clientStrokeId,
      color: color,
      width: width,
      points: batchPoints,
    );

    // Prefer persistent WebSocket submitStrokes stream (1 session log +
    // server-side micro-batching). Fall back to RPC addStroke only if the
    // stream is temporarily reconnecting.
    final streamCtrl = _strokeOutCtrl;
    if (_strokeStreamReady && streamCtrl != null && !streamCtrl.isClosed) {
      _pendingStreamAcks[clientStrokeId] = pendingKey;
      streamCtrl.add(input);
      return;
    }

    _sendQueue.add((input: input, pendingKey: pendingKey));
    _pumpSendQueue();
  }

  void _pumpSendQueue() {
    while (_inFlightSends < _maxConcurrentSends && _sendQueue.isNotEmpty) {
      final job = _sendQueue.removeFirst();
      _inFlightSends++;
      unawaited(
        _sendSegment(job.input, job.pendingKey).whenComplete(() {
          _inFlightSends--;
          _pumpSendQueue();
        }),
      );
    }
  }

  Future<void> _sendSegment(StrokeInput input, String pendingKey) async {
    if (_localUndoneGestures.contains(input.gestureId)) {
      if (!mounted) return;
      setState(() {
        _pendingStrokes.removeWhere((s) => s.key == pendingKey);
      });
      return;
    }

    try {
      final saved = await ref
          .read(serverClientProvider)
          .room
          .addStroke(widget.joinCode, widget.playerToken, input);
      if (!mounted) return;
      if (saved != null && !_localUndoneGestures.contains(saved.gestureId)) {
        ref.read(drawingProvider(_drawingKey).notifier).recordStroke(saved);
      }
      setState(() {
        _pendingStrokes.removeWhere((s) => s.key == pendingKey);
      });
    } on RoomException catch (error) {
      if (!mounted) return;
      if (error.code == RoomErrorCode.unauthorized) {
        await _handleRemovedOrInvalid(error.message);
        return;
      }
      if (error.code == RoomErrorCode.timeUp ||
          error.code == RoomErrorCode.roomEnded) {
        setState(() {
          _timeLocked = true;
          _pendingStrokes.removeWhere((s) => s.key == pendingKey);
        });
        return;
      }
      setState(() {
        _sendError = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sendError = friendlyRoomError(error);
      });
    }
  }

  String? _latestGestureId(int tileIndex, DrawingState? drawing) {
    for (var i = _pendingStrokes.length - 1; i >= 0; i--) {
      final gid = _pendingStrokes[i].gestureId;
      if (!_localUndoneGestures.contains(gid)) {
        return gid;
      }
    }
    return drawing?.lastGestureIdForTile(tileIndex);
  }

  Future<void> _undoLastGesture() async {
    final tileIndex = _assignment?.tileIndex;
    if (tileIndex == null || _timeLocked || _isUndoing) return;

    final drawing = ref.read(drawingProvider(_drawingKey));
    final targetGestureId = _latestGestureId(tileIndex, drawing);
    if (targetGestureId == null) return;

    // Immediately hide all segments of this gesture locally and suppress any
    // in-flight segments so they can never reappear.
    setState(() {
      _isUndoing = true;
      _sendError = null;
      _localUndoneGestures.add(targetGestureId);
      _pendingStrokes.removeWhere((s) => s.gestureId == targetGestureId);
    });
    ref
        .read(drawingProvider(_drawingKey).notifier)
        .undoGesture(tileIndex, targetGestureId);

    try {
      await ref
          .read(serverClientProvider)
          .room
          .undoGesture(widget.joinCode, widget.playerToken, targetGestureId);
    } on RoomException catch (error) {
      if (!mounted) return;
      if (error.code == RoomErrorCode.unauthorized) {
        await _handleRemovedOrInvalid(error.message);
        return;
      }
      if (error.code == RoomErrorCode.timeUp ||
          error.code == RoomErrorCode.roomEnded) {
        setState(() => _timeLocked = true);
        return;
      }
      setState(() => _sendError = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _sendError = friendlyRoomError(error));
    } finally {
      if (mounted) {
        setState(() => _isUndoing = false);
      }
    }
  }

  Future<void> _leaveRoom() async {
    await SessionStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lobby = ref.watch(lobbyProvider(widget.joinCode));
    final assignment = _assignment;
    final canDraw =
        assignment != null &&
        !assignment.isSpectator &&
        assignment.tileIndex != null;

    final drawing = canDraw ? ref.watch(drawingProvider(_drawingKey)) : null;

    ref.listen<LobbyState>(lobbyProvider(widget.joinCode), (prev, next) {
      final snap = next.snapshot;
      if (snap == null) return;
      if (snap.state == RoomState.ended) {
        _openReveal(
          rows: snap.rows ?? assignment?.rows ?? 2,
          cols: snap.cols ?? assignment?.cols ?? 2,
          imageKey: snap.imageKey ?? assignment?.imageKey,
        );
        return;
      }
      final stillPresent = snap.players.any(
        (p) => p.nickname.toLowerCase() == widget.nickname.toLowerCase(),
      );
      if (next.status == LobbyStatusKind.live && !stillPresent) {
        unawaited(_handleRemovedOrInvalid('You were removed from the room.'));
      }
    });

    if (canDraw) {
      ref.listen<DrawingState>(drawingProvider(_drawingKey), (prev, next) {
        if (next.isFatalError) {
          unawaited(
            _handleRemovedOrInvalid(
              next.errorMessage ?? 'You were removed from the room.',
            ),
          );
          return;
        }
        final tileIdx = assignment.tileIndex!;
        final ver = next.clearVersionForTile(tileIdx);
        if (ver != _lastClearVersion) {
          _lastClearVersion = ver;
          setState(() {
            _pendingStrokes.clear();
            _activePoints = [];
          });
        }
      });
    }

    final endsAt = lobby.snapshot?.endsAt ?? assignment?.endsAt;
    final isReconnecting =
        lobby.status == LobbyStatusKind.reconnecting ||
        (drawing?.status == LobbyStatusKind.reconnecting);
    final hasError =
        lobby.status == LobbyStatusKind.error ||
        (drawing?.status == LobbyStatusKind.error);

    final effectiveServerOffset = lobby.snapshot != null
        ? lobby.serverOffset
        : (_initialServerOffset ?? Duration.zero);

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MosaicBackButton(onPressed: _leaveRoom),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: MosaicColors.marigoldSoft,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: MosaicColors.ink,
                                width: 1.8,
                              ),
                            ),
                            child: Text(
                              widget.joinCode,
                              style: monoCodeStyle(
                                fontSize: 13,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (endsAt != null) ...[
                            CountdownPill(
                              endsAt: endsAt,
                              serverOffset: effectiveServerOffset,
                              onExpired: () {
                                _endStroke();
                                setState(() => _timeLocked = true);
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                          ConnectionPill(
                            status: hasError
                                ? LobbyStatusKind.error
                                : isReconnecting
                                ? LobbyStatusKind.reconnecting
                                : lobby.status,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: _isDrawing
                      ? const NeverScrollableScrollPhysics()
                      : const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        children: [
                          if (isReconnecting) ...[
                            StatusBanner(
                              icon: Icons.sync_rounded,
                              backgroundColor: MosaicColors.marigoldSoft,
                              textColor: MosaicColors.ink,
                              message:
                                  drawing?.errorMessage ??
                                  lobby.errorMessage ??
                                  'Reconnecting…',
                              actionLabel: 'Retry',
                              onAction: () {
                                ref
                                    .read(
                                      lobbyProvider(widget.joinCode).notifier,
                                    )
                                    .retry();
                                if (canDraw) {
                                  ref
                                      .read(
                                        drawingProvider(_drawingKey).notifier,
                                      )
                                      .retry();
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_timeLocked) ...[
                            const StatusBanner(
                              icon: Icons.lock_clock_rounded,
                              backgroundColor: MosaicColors.marigoldSoft,
                              textColor: MosaicColors.ink,
                              message: "Time's up! Waiting for the reveal…",
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_sendError != null) ...[
                            StatusBanner(
                              message: _sendError!,
                              actionLabel: 'Dismiss',
                              onAction: () => setState(() => _sendError = null),
                            ),
                            const SizedBox(height: 12),
                          ],
                          _buildBody(context, drawing),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DrawingState? drawing) {
    if (_isLoading && _assignment == null) {
      return TileCard(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              strokeWidth: 3.5,
              color: MosaicColors.cobalt,
            ),
            const SizedBox(height: 18),
            Text(
              'Loading your tile…',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null && _assignment == null) {
      return TileCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Could not load your tile',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            MosaicButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              backgroundColor: MosaicColors.cobalt,
              expand: true,
              onPressed: _fetchMyTile,
            ),
          ],
        ),
      );
    }

    final assignment = _assignment;
    if (assignment == null ||
        assignment.isSpectator ||
        assignment.tileIndex == null) {
      return _SpectatorCard(nickname: widget.nickname);
    }

    final rows = assignment.rows ?? 2;
    final cols = assignment.cols ?? 2;
    final tileIndex = assignment.tileIndex!;
    final coords = GamePictures.tileCoords(tileIndex: tileIndex, cols: cols);
    final picture = GamePictures.byKey(assignment.imageKey);

    final confirmed = (drawing?.strokesForTile(tileIndex) ?? const [])
        .where((s) => !_localUndoneGestures.contains(s.gestureId))
        .map(RenderStroke.fromPublic)
        .toList();
    final confirmedKeys = confirmed.map((s) => s.key).toSet();
    final combinedStrokes = <RenderStroke>[
      ...confirmed,
      for (final pending in _pendingStrokes)
        if (!confirmedKeys.contains(pending.key) &&
            !_localUndoneGestures.contains(pending.gestureId))
          pending,
    ];

    final activeStroke = _isDrawing && _activePoints.isNotEmpty
        ? RenderStroke(
            key: 'active',
            gestureId: _activeGestureId,
            color: _activeColorToken,
            width: _selectedWidth,
            points: _activePoints,
          )
        : null;

    final canUndo =
        !_timeLocked &&
        !_isUndoing &&
        _latestGestureId(tileIndex, drawing) != null;

    return TileCard(
      shadowOffset: const Offset(6, 6),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MosaicAvatar(seed: assignment.nickname, size: 34),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment.nickname,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Tile ${tileIndex + 1} of ${rows * cols} ($rows×$cols)',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: MosaicColors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: MosaicColors.coral,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: MosaicColors.ink, width: 1.6),
                ),
                child: Text(
                  'ROW ${coords.row + 1} • COL ${coords.col + 1}',
                  style: const TextStyle(
                    color: MosaicColors.surface,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MosaicColors.ink, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: MosaicColors.ink,
                  offset: Offset(3, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: AspectRatio(
                aspectRatio: rows / cols,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final canvasSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return MouseRegion(
                      cursor: _isEyedropper || _isBucket
                          ? SystemMouseCursors.precise
                          : SystemMouseCursors.basic,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: _isEyedropper && picture != null
                            ? (details) => unawaited(
                                _pickColorAt(
                                  localPosition: details.localPosition,
                                  size: canvasSize,
                                  assetPath: picture.assetPath,
                                  rows: rows,
                                  cols: cols,
                                  row: coords.row,
                                  col: coords.col,
                                ),
                              )
                            : _isBucket && !_timeLocked
                            ? (details) => unawaited(
                                _applyFillAt(
                                  localPosition: details.localPosition,
                                  size: canvasSize,
                                  tileIndex: tileIndex,
                                  currentStrokes: combinedStrokes,
                                ),
                              )
                            : null,
                        onPanDown: _timeLocked || _isEyedropper || _isBucket
                            ? null
                            : (details) => _startStroke(
                                details.localPosition,
                                canvasSize,
                              ),
                        onPanUpdate: _timeLocked || _isEyedropper || _isBucket
                            ? null
                            : (details) => _extendStroke(
                                details.localPosition,
                                canvasSize,
                              ),
                        onPanEnd: _timeLocked || _isEyedropper || _isBucket
                            ? null
                            : (_) => _endStroke(),
                        onPanCancel: _timeLocked || _isEyedropper || _isBucket
                            ? null
                            : _endStroke,
                        child: StrokeCanvas(
                          strokes: combinedStrokes,
                          activeStroke: activeStroke,
                          cacheEpoch:
                              drawing?.cacheEpochForTile(tileIndex) ?? 0,
                          guideAssetPath: picture?.assetPath,
                          rows: rows,
                          cols: cols,
                          row: coords.row,
                          col: coords.col,
                          showGuide: _showGuide,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (_isEyedropper) ...[
            const SizedBox(height: 12),
            const StatusBanner(
              icon: Icons.colorize_rounded,
              backgroundColor: MosaicColors.marigoldSoft,
              textColor: MosaicColors.ink,
              message:
                  'Tap any spot on your tile to pick its exact colour from the original picture.',
            ),
          ] else if (_isBucket) ...[
            const SizedBox(height: 12),
            const StatusBanner(
              icon: Icons.format_color_fill_rounded,
              backgroundColor: MosaicColors.marigoldSoft,
              textColor: MosaicColors.ink,
              message:
                  'Tap inside any area to fill it with the selected colour.',
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ToolbarPill(
                    icon: _showGuide
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    label: _showGuide ? 'Hide Guide' : 'Show Guide',
                    selected: _showGuide,
                    selectedColor: MosaicColors.marigoldSoft,
                    onTap: () => setState(() => _showGuide = !_showGuide),
                  ),
                  _ToolbarPill(
                    icon: Icons.undo_rounded,
                    label: 'Undo',
                    selected: false,
                    selectedColor: MosaicColors.surface,
                    enabled: canUndo,
                    onTap: _undoLastGesture,
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final brush in DrawingPalette.brushSizes)
                    _BrushSizeButton(
                      widthFraction: brush.width,
                      label: brush.label,
                      selected: (_selectedWidth - brush.width).abs() < 0.001,
                      onTap: () => setState(() => _selectedWidth = brush.width),
                    ),
                  _ToolbarPill(
                    icon: Icons.edit_rounded,
                    label: 'Pencil',
                    selected: !_isBucket && !_isEyedropper && !_isEraser,
                    selectedColor: MosaicColors.marigoldSoft,
                    enabled: !_timeLocked,
                    onTap: () => setState(() {
                      _isBucket = false;
                      _isEyedropper = false;
                      _isEraser = false;
                    }),
                  ),
                  _ToolbarPill(
                    icon: Icons.format_color_fill_rounded,
                    label: 'Fill',
                    selected: _isBucket,
                    selectedColor: MosaicColors.cobalt,
                    enabled: !_timeLocked,
                    onTap: () => setState(() {
                      _isBucket = !_isBucket;
                      if (_isBucket) {
                        _isEyedropper = false;
                        _isEraser = false;
                      }
                    }),
                  ),
                  _ToolbarPill(
                    icon: Icons.colorize_rounded,
                    label: 'Pick',
                    selected: _isEyedropper,
                    selectedColor: MosaicColors.marigoldSoft,
                    enabled: !_timeLocked && picture != null,
                    onTap: () => setState(() {
                      _isEyedropper = !_isEyedropper;
                      if (_isEyedropper) {
                        _isEraser = false;
                        _isBucket = false;
                      }
                    }),
                  ),
                  _ToolbarPill(
                    icon: Icons.auto_fix_high_rounded,
                    label: 'Eraser',
                    selected: _isEraser,
                    selectedColor: MosaicColors.mintSoft,
                    onTap: () => setState(() {
                      _isEraser = !_isEraser;
                      if (_isEraser) {
                        _isEyedropper = false;
                        _isBucket = false;
                      }
                    }),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Active selected colour readout + last 5 picked colours.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: MosaicColors.surfaceTint,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: MosaicColors.ink, width: 1.6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: _isEraser
                            ? Colors.white
                            : DrawingPalette.colorForToken(_selectedColor),
                        shape: BoxShape.circle,
                        border: Border.all(color: MosaicColors.ink, width: 1.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isEraser ? 'ERASER' : _selectedColor,
                      style: monoCodeStyle(
                        fontSize: 11,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (_recentPickedColors.isNotEmpty) ...[
                Text(
                  'PICKED:',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: MosaicColors.inkMuted,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                for (final pickedHex in _recentPickedColors)
                  _ColorSwatchButton(
                    color: DrawingPalette.colorForToken(pickedHex),
                    tooltip: 'Picked $pickedHex',
                    selected:
                        !_isEraser &&
                        !_isEyedropper &&
                        _selectedColor == pickedHex,
                    onTap: () => setState(() {
                      _selectedColor = pickedHex;
                      _isEraser = false;
                      _isEyedropper = false;
                    }),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // 8 preset colour swatches.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              for (final swatch in DrawingPalette.colors)
                _ColorSwatchButton(
                  color: swatch.color,
                  tooltip: swatch.label,
                  selected:
                      !_isEraser &&
                      !_isEyedropper &&
                      _selectedColor == swatch.hex,
                  onTap: () => setState(() {
                    _selectedColor = swatch.hex;
                    _isEraser = false;
                    _isEyedropper = false;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToolbarPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color selectedColor;
  final bool enabled;
  final VoidCallback onTap;

  const _ToolbarPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.selectedColor,
    this.enabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = !enabled
        ? MosaicColors.canvasDeep
        : selected
        ? selectedColor
        : MosaicColors.surface;
    final fg = !enabled
        ? MosaicColors.inkMuted
        : ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
        ? MosaicColors.surface
        : MosaicColors.ink;
    final borderColor = enabled ? MosaicColors.ink : MosaicColors.inkMuted;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: borderColor,
              width: selected && enabled ? 2.2 : 1.6,
            ),
            boxShadow: selected && enabled
                ? const [
                    BoxShadow(
                      color: MosaicColors.ink,
                      offset: Offset(2, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrushSizeButton extends StatelessWidget {
  final double widthFraction;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _BrushSizeButton({
    required this.widthFraction,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dotSize = switch (widthFraction) {
      < 0.02 => 6.0,
      < 0.04 => 11.0,
      _ => 17.0,
    };

    return Tooltip(
      message: '$label brush',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: selected
                  ? MosaicColors.marigoldSoft
                  : MosaicColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: MosaicColors.ink,
                width: selected ? 2.2 : 1.6,
              ),
            ),
            child: Center(
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: const BoxDecoration(
                  color: MosaicColors.ink,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  final Color color;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _ColorSwatchButton({
    required this.color,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            width: selected ? 34 : 30,
            height: selected ? 34 : 30,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: MosaicColors.ink,
                width: selected ? 3 : 1.8,
              ),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: MosaicColors.ink,
                        offset: Offset(2, 2),
                        blurRadius: 0,
                      ),
                    ]
                  : null,
            ),
            child: selected
                ? Icon(
                    Icons.check_rounded,
                    size: 16,
                    color:
                        ThemeData.estimateBrightnessForColor(color) ==
                            Brightness.light
                        ? MosaicColors.ink
                        : Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _SpectatorCard extends StatelessWidget {
  final String nickname;

  const _SpectatorCard({required this.nickname});

  @override
  Widget build(BuildContext context) {
    return TileCard(
      shadowOffset: const Offset(6, 6),
      color: MosaicColors.surfaceTint,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MosaicAvatar(seed: nickname, size: 68),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: MosaicColors.marigoldSoft,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: MosaicColors.ink, width: 1.6),
            ),
            child: const Text(
              'SPECTATOR',
              style: TextStyle(
                color: MosaicColors.ink,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Watch the big screen!',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 10),
          Text(
            'All picture tiles are filled right now, so cheer everyone on and watch the mosaic come together on the host screen.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}
