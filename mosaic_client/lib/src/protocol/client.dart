/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:http/http.dart' as _i85jenna;
import 'package:mosaic_client/src/protocol/greetings/greeting.dart'
    as _idb276o3;
import 'package:mosaic_client/src/protocol/room/created_room.dart' as _inbb4ie0;
import 'package:mosaic_client/src/protocol/room/drawing_event.dart'
    as _i3qr2hbi;
import 'package:mosaic_client/src/protocol/room/host_room_session.dart'
    as _iazoli9l;
import 'package:mosaic_client/src/protocol/room/joined_room.dart' as _ihhzr6l9;
import 'package:mosaic_client/src/protocol/room/player_assignment.dart'
    as _iiuu9mw7;
import 'package:mosaic_client/src/protocol/room/public_stroke.dart'
    as _ianc6brx;
import 'package:mosaic_client/src/protocol/room/reveal_event.dart' as _ih9mlg5s;
import 'package:mosaic_client/src/protocol/room/room_snapshot.dart'
    as _ilbmxmz7;
import 'package:mosaic_client/src/protocol/room/stroke_input.dart' as _i8bntmxb;
import 'package:serverpod_auth_core_client/serverpod_auth_core_client.dart'
    as _iacc;
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    as _iaic;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'protocol.dart' as _il2as5qe;

/// By extending [EmailOtpIdpBaseEndpoint], the email identity provider
/// endpoints, including the passwordless sign-in with one-time passwords, are
/// made available on the server and enable the corresponding sign-in widget on
/// the client.
///
/// Extend [EmailIdpBaseEndpoint] instead for the password based sign-in only.
/// {@category Endpoint}
class EndpointEmailIdp extends _iaic.EndpointEmailOtpIdpBase {
  EndpointEmailIdp(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'emailIdp';

  /// Starts a passwordless login by sending a one-time password to [email].
  ///
  /// The code is sent whether or not an account is registered for the email.
  /// If none is, verifying the code lets the user create a new account.
  ///
  /// Always returns a login request ID, which must be passed to
  /// [verifyOtpLoginCode] together with the one-time password.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.policyViolation] if the email is
  ///   not valid.
  /// - [EmailAccountRequestExceptionReason.tooManyAttempts] if too many
  ///   one-time passwords have been requested for the email.
  @override
  _ida.Future<_isc.UuidValue> startOtpLogin({required String email}) =>
      caller.callServerEndpoint<_isc.UuidValue>(
        'emailIdp',
        'startOtpLogin',
        {'email': email},
      );

  /// Verifies a one-time password and returns a token to complete the login.
  ///
  /// If [EmailAccountOtpVerificationResult.accountExists] is `true`, pass the
  /// token to [finishOtpLogin] to sign in. Otherwise, have the user accept the
  /// terms (and optionally set a password if
  /// [EmailAccountOtpVerificationResult.allowPassword] is `true`) and pass it
  /// to [finishOtpRegistration] to create the account.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the login request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.tooManyAttempts] if the user has
  ///   made too many attempts to verify the code.
  /// - [EmailAccountRequestExceptionReason.invalid] if no request exists for
  ///   the given [otpLoginRequestId] or [verificationCode] is invalid.
  @override
  _ida.Future<_iaic.EmailAccountOtpVerificationResult> verifyOtpLoginCode({
    required _isc.UuidValue otpLoginRequestId,
    required String verificationCode,
  }) => caller.callServerEndpoint<_iaic.EmailAccountOtpVerificationResult>(
    'emailIdp',
    'verifyOtpLoginCode',
    {
      'otpLoginRequestId': otpLoginRequestId,
      'verificationCode': verificationCode,
    },
  );

  /// Completes a passwordless login for an existing account and returns a new
  /// session.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the login request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.invalid] if the [otpLoginToken] is
  ///   invalid or no account exists for the email.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  @override
  _ida.Future<_iacc.AuthSuccess> finishOtpLogin({
    required String otpLoginToken,
  }) => caller.callServerEndpoint<_iacc.AuthSuccess>(
    'emailIdp',
    'finishOtpLogin',
    {'otpLoginToken': otpLoginToken},
  );

  /// Completes a passwordless login for an email without an account, by
  /// creating a new auth user with a profile and attaching the verified email
  /// to it.
  ///
  /// Must only be called after the user accepted the terms. The [password] is
  /// optional, and may only be set if
  /// [EmailAccountOtpVerificationResult.allowPassword] was `true`.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the login request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.policyViolation] if a password is
  ///   given but not allowed, or it does not comply with the password policy.
  /// - [EmailAccountRequestExceptionReason.invalid] if the [otpLoginToken] is
  ///   invalid or an account already exists for the email.
  ///
  /// Returns a session for the newly created user.
  @override
  _ida.Future<_iacc.AuthSuccess> finishOtpRegistration({
    required String otpLoginToken,
    String? password,
  }) => caller.callServerEndpoint<_iacc.AuthSuccess>(
    'emailIdp',
    'finishOtpRegistration',
    {
      'otpLoginToken': otpLoginToken,
      'password': password,
    },
  );

  /// Logs in the user and returns a new session.
  ///
  /// Throws an [EmailAccountLoginException] in case of errors, with reason:
  /// - [EmailAccountLoginExceptionReason.invalidCredentials] if the email or
  ///   password is incorrect.
  /// - [EmailAccountLoginExceptionReason.tooManyAttempts] if there have been
  ///   too many failed login attempts.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  @override
  _ida.Future<_iacc.AuthSuccess> login({
    required String email,
    required String password,
  }) => caller.callServerEndpoint<_iacc.AuthSuccess>(
    'emailIdp',
    'login',
    {
      'email': email,
      'password': password,
    },
  );

  /// Starts the registration for a new user account with an email-based login
  /// associated to it.
  ///
  /// Upon successful completion of this method, an email will have been
  /// sent to [email] with a verification link, which the user must open to
  /// complete the registration.
  ///
  /// Returns an account request ID, which can be used to complete the
  /// registration. If the email is already registered, the returned ID will not
  /// be valid.
  ///
  /// Throws an [EmailAccountRequestException] with reason
  /// [EmailAccountRequestExceptionReason.tooManyAttempts] if too many
  /// registrations have been started for [email] within the configured
  /// timeframe.
  @override
  _ida.Future<_isc.UuidValue> startRegistration({required String email}) =>
      caller.callServerEndpoint<_isc.UuidValue>(
        'emailIdp',
        'startRegistration',
        {'email': email},
      );

  /// Verifies an account request code and returns a token
  /// that can be used to complete the account creation.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the account request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.policyViolation] if the password
  ///   does not comply with the password policy.
  /// - [EmailAccountRequestExceptionReason.invalid] if no request exists
  ///   for the given [accountRequestId] or [verificationCode] is invalid.
  @override
  _ida.Future<String> verifyRegistrationCode({
    required _isc.UuidValue accountRequestId,
    required String verificationCode,
  }) => caller.callServerEndpoint<String>(
    'emailIdp',
    'verifyRegistrationCode',
    {
      'accountRequestId': accountRequestId,
      'verificationCode': verificationCode,
    },
  );

  /// Completes a new account registration, creating a new auth user with a
  /// profile and attaching the given email account to it.
  ///
  /// Throws an [EmailAccountRequestException] in case of errors, with reason:
  /// - [EmailAccountRequestExceptionReason.expired] if the account request has
  ///   already expired.
  /// - [EmailAccountRequestExceptionReason.policyViolation] if the password
  ///   does not comply with the password policy.
  /// - [EmailAccountRequestExceptionReason.invalid] if the [registrationToken]
  ///   is invalid.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  ///
  /// Returns a session for the newly created user.
  @override
  _ida.Future<_iacc.AuthSuccess> finishRegistration({
    required String registrationToken,
    required String password,
  }) => caller.callServerEndpoint<_iacc.AuthSuccess>(
    'emailIdp',
    'finishRegistration',
    {
      'registrationToken': registrationToken,
      'password': password,
    },
  );

  /// Requests a password reset for [email].
  ///
  /// If the email address is registered, an email with reset instructions will
  /// be send out. If the email is unknown, this method will have no effect.
  ///
  /// Always returns a password reset request ID, which can be used to complete
  /// the reset. If the email is not registered, the returned ID will not be
  /// valid.
  ///
  /// Throws an [EmailAccountPasswordResetException] in case of errors, with reason:
  /// - [EmailAccountPasswordResetExceptionReason.tooManyAttempts] if the user has
  ///   made too many attempts trying to request a password reset.
  ///
  @override
  _ida.Future<_isc.UuidValue> startPasswordReset({required String email}) =>
      caller.callServerEndpoint<_isc.UuidValue>(
        'emailIdp',
        'startPasswordReset',
        {'email': email},
      );

  /// Verifies a password reset code and returns a finishPasswordResetToken
  /// that can be used to finish the password reset.
  ///
  /// Throws an [EmailAccountPasswordResetException] in case of errors, with reason:
  /// - [EmailAccountPasswordResetExceptionReason.expired] if the password reset
  ///   request has already expired.
  /// - [EmailAccountPasswordResetExceptionReason.tooManyAttempts] if the user has
  ///   made too many attempts trying to verify the password reset.
  /// - [EmailAccountPasswordResetExceptionReason.invalid] if no request exists
  ///   for the given [passwordResetRequestId] or [verificationCode] is invalid.
  ///
  /// If multiple steps are required to complete the password reset, this endpoint
  /// should be overridden to return credentials for the next step instead
  /// of the credentials for setting the password.
  @override
  _ida.Future<String> verifyPasswordResetCode({
    required _isc.UuidValue passwordResetRequestId,
    required String verificationCode,
  }) => caller.callServerEndpoint<String>(
    'emailIdp',
    'verifyPasswordResetCode',
    {
      'passwordResetRequestId': passwordResetRequestId,
      'verificationCode': verificationCode,
    },
  );

  /// Completes a password reset request by setting a new password.
  ///
  /// The [verificationCode] returned from [verifyPasswordResetCode] is used to
  /// validate the password reset request.
  ///
  /// Throws an [EmailAccountPasswordResetException] in case of errors, with reason:
  /// - [EmailAccountPasswordResetExceptionReason.expired] if the password reset
  ///   request has already expired.
  /// - [EmailAccountPasswordResetExceptionReason.policyViolation] if the new
  ///   password does not comply with the password policy.
  /// - [EmailAccountPasswordResetExceptionReason.invalid] if no request exists
  ///   for the given [passwordResetRequestId] or [verificationCode] is invalid.
  ///
  /// Throws an [AuthUserBlockedException] if the auth user is blocked.
  @override
  _ida.Future<void> finishPasswordReset({
    required String finishPasswordResetToken,
    required String newPassword,
  }) => caller.callServerEndpoint<void>(
    'emailIdp',
    'finishPasswordReset',
    {
      'finishPasswordResetToken': finishPasswordResetToken,
      'newPassword': newPassword,
    },
  );

  @override
  _ida.Future<bool> hasAccount() => caller.callServerEndpoint<bool>(
    'emailIdp',
    'hasAccount',
    {},
  );
}

/// By extending [RefreshJwtTokensEndpoint], the JWT token refresh endpoint
/// is made available on the server and enables automatic token refresh on the client.
/// {@category Endpoint}
class EndpointJwtRefresh extends _iacc.EndpointRefreshJwtTokens {
  EndpointJwtRefresh(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'jwtRefresh';

  /// Creates a new token pair for the given [refreshToken].
  ///
  /// If [refreshToken] is omitted, cookie-mode web clients fall back to the
  /// configured HttpOnly refresh cookie. When neither source is present this
  /// throws [RefreshTokenNotFoundException], the same public "no usable refresh
  /// credential" exception used for unknown refresh tokens.
  ///
  /// Can throw the following exceptions:
  /// -[RefreshTokenMalformedException]: refresh token is malformed and could
  ///   not be parsed. Not expected to happen for tokens issued by the server.
  /// -[RefreshTokenNotFoundException]: refresh token is unknown to the server.
  ///   Either the token was deleted or generated by a different server.
  /// -[RefreshTokenExpiredException]: refresh token has expired. Will happen
  ///   only if it has not been used within configured `refreshTokenLifetime`.
  /// -[RefreshTokenInvalidSecretException]: refresh token is incorrect, meaning
  ///   it does not refer to the current secret refresh token. This indicates
  ///   either a malfunctioning client or a malicious attempt by someone who has
  ///   obtained the refresh token. In this case the underlying refresh token
  ///   will be deleted, and access to it will expire fully when the last access
  ///   token is elapsed.
  ///
  /// This endpoint is unauthenticated, meaning the client won't include any
  /// authentication information with the call.
  @override
  _ida.Future<_iacc.AuthSuccess> refreshAccessToken({String? refreshToken}) =>
      caller.callServerEndpoint<_iacc.AuthSuccess>(
        'jwtRefresh',
        'refreshAccessToken',
        {'refreshToken': refreshToken},
        authenticated: false,
      );
}

/// This is an example endpoint that returns a greeting message through
/// its [hello] method.
/// {@category Endpoint}
class EndpointGreeting extends _isc.EndpointRef {
  EndpointGreeting(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'greeting';

  /// Returns a personalized greeting message: "Hello {name}".
  _ida.Future<_idb276o3.Greeting> hello(String name) =>
      caller.callServerEndpoint<_idb276o3.Greeting>(
        'greeting',
        'hello',
        {'name': name},
      );
}

/// Manages same-room party game lobbies: creating rooms, joining (including
/// late joining), starting with a picture + countdown timer, live drawing,
/// reveal/ending (lazy auto-finish without future calls), and host moderation
/// without exposing tokens.
/// {@category Endpoint}
class EndpointRoom extends _isc.EndpointRef {
  EndpointRoom(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'room';

  /// Creates a new waiting room, deletes rooms older than 24 hours, and
  /// returns the join code plus the host's private token.
  _ida.Future<_inbb4ie0.CreatedRoom> createRoom() =>
      caller.callServerEndpoint<_inbb4ie0.CreatedRoom>(
        'room',
        'createRoom',
        {},
      );

  /// Verifies [hostToken] and starts a waiting room with [imageKey] and a
  /// round timer of [durationSeconds] (60, 90, or 120).
  _ida.Future<_ilbmxmz7.RoomSnapshot> startRoom(
    String code,
    String hostToken,
    String imageKey,
    int durationSeconds,
  ) => caller.callServerEndpoint<_ilbmxmz7.RoomSnapshot>(
    'room',
    'startRoom',
    {
      'code': code,
      'hostToken': hostToken,
      'imageKey': imageKey,
      'durationSeconds': durationSeconds,
    },
  );

  /// Verifies [hostToken] and ends a live room (for timer expiry or "End now").
  /// Safe to call multiple times: if already ended, returns the current state.
  _ida.Future<_ilbmxmz7.RoomSnapshot> finishRoom(
    String code,
    String hostToken,
  ) => caller.callServerEndpoint<_ilbmxmz7.RoomSnapshot>(
    'room',
    'finishRoom',
    {
      'code': code,
      'hostToken': hostToken,
    },
  );

  /// Verifies [hostToken], deletes all strokes on [tileIndex], and notifies
  /// watchers live so both host and player clear the tile.
  _ida.Future<void> clearTile(
    String code,
    String hostToken,
    int tileIndex,
  ) => caller.callServerEndpoint<void>(
    'room',
    'clearTile',
    {
      'code': code,
      'hostToken': hostToken,
      'tileIndex': tileIndex,
    },
  );

  /// Verifies [hostToken], removes a participant (cascade-deleting their
  /// strokes so their token stops working immediately and their tile becomes
  /// free), and broadcasts updated room + drawing events.
  _ida.Future<_ilbmxmz7.RoomSnapshot> removePlayer(
    String code,
    String hostToken,
    int participantId,
  ) => caller.callServerEndpoint<_ilbmxmz7.RoomSnapshot>(
    'room',
    'removePlayer',
    {
      'code': code,
      'hostToken': hostToken,
      'participantId': participantId,
    },
  );

  /// Verifies [hostToken] so a refreshed host browser restores the lobby, game,
  /// or reveal screen without exposing tokens.
  _ida.Future<_iazoli9l.HostRoomSession> resumeHost(
    String code,
    String hostToken,
  ) => caller.callServerEndpoint<_iazoli9l.HostRoomSession>(
    'room',
    'resumeHost',
    {
      'code': code,
      'hostToken': hostToken,
    },
  );

  /// Validates input, adds a participant to a waiting or live room (assigning
  /// the first free tile to late joiners when available, else spectator),
  /// broadcasts the updated token-free snapshot, and returns the player's own
  /// token. Ended rooms reject joins.
  _ida.Future<_ihhzr6l9.JoinedRoom> joinRoom(
    String code,
    String nickname,
  ) => caller.callServerEndpoint<_ihhzr6l9.JoinedRoom>(
    'room',
    'joinRoom',
    {
      'code': code,
      'nickname': nickname,
    },
  );

  /// Verifies [playerToken] for [code] and returns only that player's own
  /// assignment (tile index, spectator status, and timer metadata).
  _ida.Future<_iiuu9mw7.PlayerAssignment> getMyTile(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<_iiuu9mw7.PlayerAssignment>(
    'room',
    'getMyTile',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );

  /// Streams the current lobby state first (including `state`, timer fields,
  /// `serverNow`, grid, `imageKey`, and each player's `tileIndex`) and then
  /// every subsequent change without missing events.
  _ida.Stream<_ilbmxmz7.RoomSnapshot> watchRoom(String code) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ilbmxmz7.RoomSnapshot>,
        _ilbmxmz7.RoomSnapshot
      >(
        'room',
        'watchRoom',
        {'code': code},
        {},
      );

  /// Validates and persists a drawing stroke for the verified player's own
  /// tile, enforcing the `endsAt + 1s` timer limit and ignoring duplicates.
  ///
  /// Returns `null` if the stroke's `gestureId` has already been undone (so
  /// in-flight segments never reappear after an undo).
  _ida.Future<_ianc6brx.PublicStroke?> addStroke(
    String code,
    String playerToken,
    _i8bntmxb.StrokeInput stroke,
  ) => caller.callServerEndpoint<_ianc6brx.PublicStroke?>(
    'room',
    'addStroke',
    {
      'code': code,
      'playerToken': playerToken,
      'stroke': stroke,
    },
  );

  /// Persistent single-connection input stream for live drawing uploads.
  ///
  /// Eliminates per-segment HTTP/RPC dispatch, header parsing, and session-log
  /// database writes while keeping every server check (token, room state,
  /// `endsAt + 1s`, tile ownership, undo tombstones, and duplicate idempotency)
  /// inside the same single atomic CTE query as [addStroke].
  ///
  /// Yields the acknowledged `clientStrokeId` (or `undone:<clientStrokeId>`
  /// when the gesture was already undone) in strict per-player arrival order.
  _ida.Stream<String> submitStrokes(
    String code,
    String playerToken,
    _ida.Stream<_i8bntmxb.StrokeInput> strokes,
  ) => caller.callStreamingServerEndpoint<_ida.Stream<String>, String>(
    'room',
    'submitStrokes',
    {
      'code': code,
      'playerToken': playerToken,
    },
    {'strokes': strokes},
  );

  /// Verifies [playerToken], records an idempotent tombstone for [gestureId],
  /// deletes all segments of that gesture belonging to the caller, and
  /// broadcasts `gestureUndone` live.
  ///
  /// Repeated or retried calls with the same [gestureId] are safe no-ops and
  /// will never undo a second gesture.
  _ida.Future<bool> undoGesture(
    String code,
    String playerToken,
    String gestureId,
  ) => caller.callServerEndpoint<bool>(
    'room',
    'undoGesture',
    {
      'code': code,
      'playerToken': playerToken,
      'gestureId': gestureId,
    },
  );

  /// Streams saved strokes first and then live `DrawingEvent`s (`stroke` and
  /// `tileCleared`) without missing events.
  ///
  /// - While `waiting`/`live`: host sees all tiles; players see only their own
  ///   tile; spectators and outsiders are rejected.
  /// - Once `ended` (reveal): host, players, and spectators of that room may
  ///   read all tiles; outsiders remain rejected.
  _ida.Stream<_i3qr2hbi.DrawingEvent> watchDrawing(
    String code,
    String token,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i3qr2hbi.DrawingEvent>,
        _i3qr2hbi.DrawingEvent
      >(
        'room',
        'watchDrawing',
        {
          'code': code,
          'token': token,
        },
        {},
      );

  /// Sends one ephemeral live emoji reaction on the Reveal screen.
  ///
  /// Verifies the caller's token (host, player, or spectator), confirms the
  /// room has ended, enforces the strict 7-emoji allowlist, and rate-limits
  /// each person to ~2 reactions per second. Never writes to PostgreSQL.
  _ida.Future<void> sendReaction(
    String code,
    String token,
    String emoji,
  ) => caller.callServerEndpoint<void>(
    'room',
    'sendReaction',
    {
      'code': code,
      'token': token,
      'emoji': emoji,
    },
  );

  /// Sets (or clears with `null`) the host's spotlighted tile on the Reveal
  /// screen, broadcasting to every player and spectator in the room.
  _ida.Future<void> spotlightTile(
    String code,
    String hostToken,
    int? tileIndex,
  ) => caller.callServerEndpoint<void>(
    'room',
    'spotlightTile',
    {
      'code': code,
      'hostToken': hostToken,
      'tileIndex': tileIndex,
    },
  );

  /// Streams Reveal-only state: first a `snapshot` with token-free artist names
  /// and the host's currently highlighted tile, then live emoji `reaction`
  /// and host `spotlight` events without missing events.
  _ida.Stream<_ih9mlg5s.RevealEvent> watchReveal(
    String code,
    String token,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ih9mlg5s.RevealEvent>,
        _ih9mlg5s.RevealEvent
      >(
        'room',
        'watchReveal',
        {
          'code': code,
          'token': token,
        },
        {},
      );
}

class Modules {
  Modules(Client client) : _client = client;

  final Client _client;

  late final _iaic.Caller serverpod_auth_idp = _iaic.Caller(_client);

  late final _iacc.Caller serverpod_auth_core = _iacc.Caller(_client);
}

class Client extends _isc.ServerpodClientShared {
  Client(
    String host, {
    dynamic securityContext,
    Duration? streamingConnectionTimeout,
    Duration? connectionTimeout,
    Function(
      _isc.MethodCallContext,
      Object,
      StackTrace,
    )?
    onFailedCall,
    Function(_isc.MethodCallContext)? onSucceededCall,
    bool? disconnectStreamsOnLostInternetConnection,
    _i85jenna.Client? httpClientOverride,
  }) : super(
         host,
         _il2as5qe.Protocol(),
         securityContext: securityContext,
         streamingConnectionTimeout: streamingConnectionTimeout,
         connectionTimeout: connectionTimeout,
         onFailedCall: onFailedCall,
         onSucceededCall: onSucceededCall,
         disconnectStreamsOnLostInternetConnection:
             disconnectStreamsOnLostInternetConnection,
         httpClientOverride: httpClientOverride,
       );

  late final EndpointEmailIdp emailIdp = EndpointEmailIdp(this);

  late final EndpointJwtRefresh jwtRefresh = EndpointJwtRefresh(this);

  late final EndpointGreeting greeting = EndpointGreeting(this);

  late final EndpointRoom room = EndpointRoom(this);

  late final Modules modules = Modules(this);

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {
    'emailIdp': emailIdp,
    'jwtRefresh': jwtRefresh,
    'greeting': greeting,
    'room': room,
  };

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {
    'serverpod_auth_idp': modules.serverpod_auth_idp,
    'serverpod_auth_core': modules.serverpod_auth_core,
  };
}
