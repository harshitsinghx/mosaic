// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import 'host_lobby_screen.dart';
import 'join_room_screen.dart';

/// Landing screen with bold Host / Join actions for the party game.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openHostLobby(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const HostLobbyScreen(),
      ),
    );
  }

  void _openJoinForm(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const JoinRoomScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MosaicWordmark(
                      markSize: 54,
                      fontSize: 48,
                      showTagline: true,
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: MosaicColors.marigoldSoft,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: MosaicColors.ink, width: 1.6),
                      ),
                      child: Text(
                        'SAME-ROOM PARTY GAME  •  NO SIGN-IN NEEDED',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: MosaicColors.ink,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 620;
                        final hostCard = _ActionChoiceCard(
                          eyebrow: 'BIG SCREEN / TV',
                          title: 'Host a Room',
                          description:
                              'Open a live lobby with a scannable QR code and 6-letter join code for your room.',
                          buttonLabel: 'Create Lobby',
                          buttonIcon: Icons.qr_code_2_rounded,
                          accent: MosaicColors.coral,
                          icon: Icons.tv_rounded,
                          onTap: () => _openHostLobby(context),
                        );
                        final joinCard = _ActionChoiceCard(
                          eyebrow: 'PHONE BROWSER',
                          title: 'Join a Room',
                          description:
                              'Got a room code from the host? Hop in with a nickname and wait for the picture.',
                          buttonLabel: 'Enter Code',
                          buttonIcon: Icons.login_rounded,
                          accent: MosaicColors.cobalt,
                          icon: Icons.smartphone_rounded,
                          onTap: () => _openJoinForm(context),
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: hostCard),
                              const SizedBox(width: 24),
                              Expanded(child: joinCard),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            hostCard,
                            const SizedBox(height: 20),
                            joinCard,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 36),
                    Text(
                      'Everyone draws one tile. The host screen fills in live.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: MosaicColors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionChoiceCard extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String description;
  final String buttonLabel;
  final IconData buttonIcon;
  final Color accent;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionChoiceCard({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.accent,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TileCard(
      shadowOffset: const Offset(6, 6),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: MosaicColors.ink, width: 2),
                ),
                child: Icon(icon, color: MosaicColors.surface, size: 26),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  eyebrow,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: MosaicColors.inkMuted,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          MosaicButton(
            label: buttonLabel,
            icon: buttonIcon,
            backgroundColor: accent,
            expand: true,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}
