import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../config/round_timer.dart';
import '../theme/mosaic_theme.dart';

/// Live countdown badge synchronized to server time via [serverOffset].
class CountdownPill extends StatefulWidget {
  final DateTime endsAt;
  final Duration serverOffset;
  final VoidCallback? onExpired;

  const CountdownPill({
    super.key,
    required this.endsAt,
    required this.serverOffset,
    this.onExpired,
  });

  @override
  State<CountdownPill> createState() => _CountdownPillState();
}

class _CountdownPillState extends State<CountdownPill> {
  Timer? _timer;
  late Duration _remaining;
  bool _expiredFired = false;

  @override
  void initState() {
    super.initState();
    _recompute();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      _recompute();
    });
  }

  @override
  void didUpdateWidget(covariant CountdownPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endsAt != widget.endsAt ||
        oldWidget.serverOffset != widget.serverOffset) {
      _recompute();
    }
  }

  void _recompute() {
    final next = RoundTimer.remaining(
      endsAt: widget.endsAt,
      serverOffset: widget.serverOffset,
    );
    if (next != _remaining || !_timerActive) {
      setState(() => _remaining = next);
    }
    if (next == Duration.zero && !_expiredFired) {
      _expiredFired = true;
      widget.onExpired?.call();
    }
  }

  bool get _timerActive => _timer?.isActive ?? false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isUrgent =
        _remaining <= const Duration(seconds: 10) && _remaining > Duration.zero;
    final isZero = _remaining == Duration.zero;

    final bg = isZero || isUrgent ? MosaicColors.coral : MosaicColors.surface;
    final fg = isZero || isUrgent ? MosaicColors.surface : MosaicColors.ink;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MosaicColors.ink, width: 1.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_rounded, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            RoundTimer.format(_remaining),
            style: monoCodeStyle(
              fontSize: 13,
              letterSpacing: 1,
              color: fg,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
