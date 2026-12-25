// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../state/room_providers.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import 'player_tile_screen.dart';
import 'player_waiting_screen.dart';

/// Join form screen where players enter a room code (or arrive pre-filled from
/// a QR scan) and pick a nickname.
class JoinRoomScreen extends ConsumerStatefulWidget {
  final String? initialCode;

  const JoinRoomScreen({super.key, this.initialCode});

  @override
  ConsumerState<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends ConsumerState<JoinRoomScreen> {
  static const int _maxNicknameLength = 24;
  static const int _joinCodeLength = 6;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  final TextEditingController _nicknameController = TextEditingController();
  final FocusNode _nicknameFocus = FocusNode();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(
      text: widget.initialCode?.trim().toUpperCase() ?? '',
    );
    if (_codeController.text.length == _joinCodeLength) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nicknameFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nicknameController.dispose();
    _nicknameFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final code = _codeController.text.trim().toUpperCase();
    final nickname = _nicknameController.text.trim();

    setState(() => _isSubmitting = true);
    try {
      final joined = await ref
          .read(serverClientProvider)
          .room
          .joinRoom(code, nickname);
      await SessionStorage.savePlayer(
        joinCode: joined.joinCode,
        playerToken: joined.playerToken,
        nickname: joined.nickname,
      );
      if (!mounted) return;
      if (joined.state == RoomState.live) {
        final assignment = PlayerAssignment(
          joinCode: joined.joinCode,
          state: joined.state,
          nickname: joined.nickname,
          joinedAt: joined.joinedAt,
          imageKey: joined.imageKey,
          rows: joined.rows,
          cols: joined.cols,
          tileIndex: joined.tileIndex,
          isSpectator: joined.tileIndex == null,
          durationSeconds: joined.durationSeconds,
          endsAt: joined.endsAt,
          endedAt: joined.endedAt,
          serverNow: joined.serverNow,
        );
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => PlayerTileScreen(
              joinCode: joined.joinCode,
              playerToken: joined.playerToken,
              nickname: joined.nickname,
              initialAssignment: assignment,
            ),
          ),
        );
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PlayerWaitingScreen(joinedRoom: joined),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyRoomError(error);
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefilled =
        widget.initialCode != null &&
        widget.initialCode!.length == _joinCodeLength;

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  children: [
                    MosaicBackButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 14),
                    const MosaicWordmark(markSize: 30, fontSize: 22),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: TileCard(
                        shadowOffset: const Offset(6, 6),
                        padding: const EdgeInsets.all(26),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (prefilled) ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: MosaicColors.mintSoft,
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: MosaicColors.ink,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      'ROOM CODE READY',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: MosaicColors.ink,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              Text(
                                'Join the Room',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                prefilled
                                    ? 'Pick a nickname so everyone recognizes your tile.'
                                    : 'Enter the 6-character code on the host screen and pick a nickname.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 22),
                              Text(
                                'ROOM CODE',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                      color: MosaicColors.inkSoft,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _codeController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                autocorrect: false,
                                enableSuggestions: false,
                                textInputAction: TextInputAction.next,
                                style: monoCodeStyle(
                                  fontSize: 24,
                                  letterSpacing: 6,
                                ),
                                inputFormatters: [
                                  _UpperCaseRoomCodeFormatter(),
                                  LengthLimitingTextInputFormatter(
                                    _joinCodeLength,
                                  ),
                                ],
                                decoration: const InputDecoration(
                                  hintText: 'ABC234',
                                ),
                                validator: (value) {
                                  final cleaned = (value ?? '')
                                      .trim()
                                      .toUpperCase();
                                  if (cleaned.length != _joinCodeLength) {
                                    return 'Enter the 6-character room code.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'NICKNAME',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                      color: MosaicColors.inkSoft,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _nicknameController,
                                focusNode: _nicknameFocus,
                                maxLength: _maxNicknameLength,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: const InputDecoration(
                                  hintText: 'e.g. Maya',
                                  counterText: '',
                                ),
                                validator: (value) {
                                  final cleaned = (value ?? '').trim();
                                  if (cleaned.isEmpty) {
                                    return 'Pick a nickname to join.';
                                  }
                                  if (cleaned.runes.length >
                                      _maxNicknameLength) {
                                    return 'Max $_maxNicknameLength characters.';
                                  }
                                  return null;
                                },
                              ),
                              if (_errorMessage != null) ...[
                                const SizedBox(height: 14),
                                StatusBanner(message: _errorMessage!),
                              ],
                              const SizedBox(height: 22),
                              MosaicButton(
                                label: _isSubmitting
                                    ? 'Joining…'
                                    : 'Join Lobby',
                                icon: Icons.arrow_forward_rounded,
                                backgroundColor: MosaicColors.cobalt,
                                isLoading: _isSubmitting,
                                expand: true,
                                onPressed: _submit,
                              ),
                            ],
                          ),
                        ),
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
}

class _UpperCaseRoomCodeFormatter extends TextInputFormatter {
  static final RegExp _allowed = RegExp(r'[A-Z2-9]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    final filtered = StringBuffer();
    for (final rune in upper.runes) {
      final ch = String.fromCharCode(rune);
      if (_allowed.hasMatch(ch)) filtered.write(ch);
    }
    final text = filtered.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
