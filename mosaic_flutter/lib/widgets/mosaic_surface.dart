import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/mosaic_theme.dart';

/// Full-screen warm paper backdrop with subtle dot-grid and corner mosaic tiles.
class MosaicBackground extends StatelessWidget {
  final Widget child;
  final bool showCornerTiles;

  const MosaicBackground({
    super.key,
    required this.child,
    this.showCornerTiles = true,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: MosaicColors.canvas),
        CustomPaint(
          painter: _PaperGridPainter(showCornerTiles: showCornerTiles),
          child: const SizedBox.expand(),
        ),
        child,
      ],
    );
  }
}

class _PaperGridPainter extends CustomPainter {
  final bool showCornerTiles;

  const _PaperGridPainter({required this.showCornerTiles});

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle architectural dot grid.
    final dotPaint = Paint()
      ..color = MosaicColors.ink.withValues(alpha: 0.055)
      ..style = PaintingStyle.fill;

    const spacing = 28.0;
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.35, dotPaint);
      }
    }

    if (!showCornerTiles) return;

    // Decorative offset mosaic tiles anchoring opposite corners.
    _drawTiltedTile(
      canvas,
      center: Offset(-10, size.height * 0.14),
      size: 62,
      angle: -0.22,
      color: MosaicColors.marigold.withValues(alpha: 0.28),
    );
    _drawTiltedTile(
      canvas,
      center: Offset(32, size.height * 0.06),
      size: 38,
      angle: 0.18,
      color: MosaicColors.coral.withValues(alpha: 0.22),
    );
    _drawTiltedTile(
      canvas,
      center: Offset(size.width - 14, size.height * 0.86),
      size: 74,
      angle: 0.20,
      color: MosaicColors.cobalt.withValues(alpha: 0.18),
    );
    _drawTiltedTile(
      canvas,
      center: Offset(size.width - 68, size.height * 0.94),
      size: 40,
      angle: -0.15,
      color: MosaicColors.mint.withValues(alpha: 0.25),
    );
  }

  void _drawTiltedTile(
    Canvas canvas, {
    required Offset center,
    required double size,
    required double angle,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size,
      height: size,
    );
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(size * 0.22));
    canvas.drawRRect(rrect, Paint()..color = color);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = MosaicColors.ink.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PaperGridPainter oldDelegate) =>
      oldDelegate.showCornerTiles != showCornerTiles;
}

/// Tactile sticker-like card with crisp ink border and hard offset shadow.
class TileCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Offset shadowOffset;
  final Color borderColor;
  final double borderWidth;

  const TileCard({
    super.key,
    required this.child,
    this.color = MosaicColors.surface,
    this.padding = const EdgeInsets.all(24),
    this.radius = 20,
    this.shadowOffset = const Offset(4, 4),
    this.borderColor = MosaicColors.ink,
    this.borderWidth = 2,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: borderColor,
            offset: shadowOffset,
            blurRadius: 0,
          ),
        ],
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Tactile button that presses physically into its ink shadow.
class MosaicButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool isLoading;
  final bool expand;
  final EdgeInsetsGeometry padding;

  const MosaicButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.backgroundColor = MosaicColors.coral,
    this.foregroundColor = MosaicColors.surface,
    this.isLoading = false,
    this.expand = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
  });

  @override
  State<MosaicButton> createState() => _MosaicButtonState();
}

class _MosaicButtonState extends State<MosaicButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final bg = _enabled ? widget.backgroundColor : MosaicColors.canvasDeep;
    final fg = _enabled ? widget.foregroundColor : MosaicColors.inkMuted;
    final offset = _pressed || !_enabled
        ? const Offset(1, 1)
        : const Offset(4, 4);
    final translate = _pressed || !_enabled ? const Offset(3, 3) : Offset.zero;

    Widget content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: fg,
            ),
          ),
          const SizedBox(width: 10),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 20, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
            ),
          ),
        ),
      ],
    );

    return GestureDetector(
      onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
      onTap: _enabled ? widget.onPressed : null,
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          transform: Matrix4.translationValues(translate.dx, translate.dy, 0),
          width: widget.expand ? double.infinity : null,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _enabled ? MosaicColors.ink : MosaicColors.inkMuted,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: _enabled ? MosaicColors.ink : MosaicColors.inkMuted,
                offset: offset,
                blurRadius: 0,
              ),
            ],
          ),
          child: content,
        ),
      ),
    );
  }
}

/// Playful 2x2 mosaic logo mark paired with bold wordmark.
class MosaicWordmark extends StatelessWidget {
  final double markSize;
  final double fontSize;
  final bool showTagline;

  const MosaicWordmark({
    super.key,
    this.markSize = 44,
    this.fontSize = 36,
    this.showTagline = false,
  });

  @override
  Widget build(BuildContext context) {
    final tile = (markSize - 6) / 2;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Transform.rotate(
              angle: -0.06,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: MosaicColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: MosaicColors.ink, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: MosaicColors.ink,
                      offset: Offset(3, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniSquare(size: tile, color: MosaicColors.coral),
                        const SizedBox(width: 3),
                        _MiniSquare(size: tile, color: MosaicColors.marigold),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniSquare(size: tile, color: MosaicColors.mint),
                        const SizedBox(width: 3),
                        _MiniSquare(size: tile, color: MosaicColors.cobalt),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              'MOSAIC',
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                fontSize: fontSize,
                letterSpacing: 1.5,
                height: 1,
              ),
            ),
          ],
        ),
        if (showTagline) ...[
          const SizedBox(height: 10),
          Text(
            'Draw one tile. Reveal one masterpiece.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: MosaicColors.inkSoft,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

class _MiniSquare extends StatelessWidget {
  final double size;
  final Color color;

  const _MiniSquare({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: MosaicColors.ink, width: 1.5),
      ),
    );
  }
}

/// Deterministic 3x3 miniature mosaic avatar unique to a player nickname.
class MosaicAvatar extends StatelessWidget {
  final String seed;
  final double size;

  const MosaicAvatar({
    super.key,
    required this.seed,
    this.size = 38,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = MosaicColors.tileColorFor(seed);
    final initial = seed.trim().isNotEmpty
        ? seed.trim().characters.first.toUpperCase()
        : '?';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: MosaicColors.ink, width: 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.22),
              child: CustomPaint(
                painter: _MiniTileOverlayPainter(seed: seed),
              ),
            ),
          ),
          Text(
            initial,
            style: TextStyle(
              color: MosaicColors.surface,
              fontWeight: FontWeight.w900,
              fontSize: size * 0.46,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTileOverlayPainter extends CustomPainter {
  final String seed;

  const _MiniTileOverlayPainter({required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed.hashCode);
    final cell = size.width / 3;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final shade = rng.nextBool() ? Colors.white : Colors.black;
        canvas.drawRect(
          Rect.fromLTWH(c * cell, r * cell, cell, cell),
          Paint()
            ..color = shade.withValues(alpha: 0.08 + rng.nextDouble() * 0.08),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MiniTileOverlayPainter oldDelegate) =>
      oldDelegate.seed != seed;
}

/// Tactile player chip shown in both the Host Lobby and Player Waiting screens.
class PlayerTileCard extends StatelessWidget {
  final String nickname;
  final bool isYou;

  const PlayerTileCard({
    super.key,
    required this.nickname,
    this.isYou = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isYou ? MosaicColors.marigoldSoft : MosaicColors.surfaceTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: MosaicColors.ink,
          width: isYou ? 2.4 : 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: MosaicColors.ink,
            offset: isYou ? const Offset(3, 3) : const Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MosaicAvatar(seed: nickname, size: 34),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              nickname,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (isYou) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: MosaicColors.ink,
                borderRadius: BorderRadius.circular(99),
              ),
              child: const Text(
                'YOU',
                style: TextStyle(
                  color: MosaicColors.surface,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum LobbyStatusKind { connecting, live, reconnecting, error }

/// Status pill showing whether the live lobby WebSocket is connected.
class ConnectionPill extends StatefulWidget {
  final LobbyStatusKind status;
  final String? label;

  const ConnectionPill({
    super.key,
    required this.status,
    this.label,
  });

  @override
  State<ConnectionPill> createState() => _ConnectionPillState();
}

class _ConnectionPillState extends State<ConnectionPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (bg, dot, text) = switch (widget.status) {
      LobbyStatusKind.live => (
        MosaicColors.mintSoft,
        MosaicColors.mint,
        widget.label ?? 'Live',
      ),
      LobbyStatusKind.connecting => (
        MosaicColors.marigoldSoft,
        MosaicColors.marigold,
        widget.label ?? 'Connecting…',
      ),
      LobbyStatusKind.reconnecting => (
        MosaicColors.marigoldSoft,
        MosaicColors.marigold,
        widget.label ?? 'Reconnecting…',
      ),
      LobbyStatusKind.error => (
        MosaicColors.errorSoft,
        MosaicColors.coralDeep,
        widget.label ?? 'Disconnected',
      ),
    };

    final isAnimated =
        widget.status == LobbyStatusKind.live ||
        widget.status == LobbyStatusKind.connecting ||
        widget.status == LobbyStatusKind.reconnecting;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: MosaicColors.ink, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final opacity = isAnimated
                  ? 0.45 + 0.55 * _pulseController.value
                  : 1.0;
              return Opacity(
                opacity: opacity,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    border: Border.all(color: MosaicColors.ink, width: 1),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 7),
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: MosaicColors.ink,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tactile inline error or warning banner with optional retry action.
class StatusBanner extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color backgroundColor;
  final Color textColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StatusBanner({
    super.key,
    required this.message,
    this.icon = Icons.error_outline_rounded,
    this.backgroundColor = MosaicColors.errorSoft,
    this.textColor = MosaicColors.errorInk,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MosaicColors.ink, width: 1.6),
      ),
      child: Row(
        children: [
          Icon(icon, color: textColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: MosaicColors.ink,
                backgroundColor: MosaicColors.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: const BorderSide(color: MosaicColors.ink, width: 1.5),
                ),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Subtle back button styled to match Mosaic's ink-bordered cards.
class MosaicBackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const MosaicBackButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MosaicColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: MosaicColors.ink, width: 2),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Icon(
            Icons.arrow_back_rounded,
            color: MosaicColors.ink,
            size: 20,
          ),
        ),
      ),
    );
  }
}
