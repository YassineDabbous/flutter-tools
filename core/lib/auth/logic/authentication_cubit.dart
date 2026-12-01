import 'package:bloc/bloc.dart';
import 'package:core/core.dart';
import 'package:equatable/equatable.dart';

/// Manages the in-app authentication state and handles user actions
/// like login, logout, and account switching.
class AuthenticationCubit extends Cubit<AuthenticationState> {
  final AuthLocalManager repository;

  /// Initializes the BLoC and sets the initial state to [AuthenticationInitial].
  AuthenticationCubit({required this.repository})
    : super(AuthenticationInitial());

  // --- State Modification Methods ---

  Future<void> _pendingTransition = Future.value();

  Future<void> _transition(Future<void> Function() action) {
    final result = _pendingTransition.then((_) => action());
    _pendingTransition = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Handles a successful login event.
  Future<void> login(AuthResponse auth) => _transition(() async {
    await repository.setAuth(auth);
    if (!isClosed) emit(AuthenticationAuthenticated(auth: auth));
  });

  Future<void> switchTo(AuthResponse auth) => _transition(() async {
    await repository.setSwitchAccount(auth);
    if (!isClosed) emit(AuthenticationAuthenticated(auth: auth));
  });

  Future<void> logout() =>
      _pendingHardLogout ??
      (_pendingSoftLogout ??= _signOut(
        hard: false,
      ).whenComplete(() => _pendingSoftLogout = null));

  Future<void> logoutHard() => _pendingHardLogout ??= _signOut(
    hard: true,
  ).whenComplete(() => _pendingHardLogout = null);

  Future<void>? _pendingSoftLogout;
  Future<void>? _pendingHardLogout;

  Future<void> _signOut({required bool hard}) => _transition(() async {
    final session = repository.currentUser;
    try {
      if (session != null) await repository.revokeSession();
    } catch (_) {
      logAuth.warning('Session revocation could not be completed');
    }
    if (identical(session, repository.currentUser)) {
      await _clearSession(hard: hard);
    }
  });

  /// Clears a rejected session without trying to revoke its invalid token.
  Future<void> expireSession(AuthResponse session, String token) =>
      _transition(() async {
        if (identical(session, repository.currentUser) &&
            session.token == token) {
          await _clearSession(hard: true);
        }
      });

  Future<void> _clearSession({required bool hard}) async {
    try {
      if (hard) {
        await repository.clearAuthHard();
      } else {
        await repository.clearAuth();
      }
    } finally {
      if (!isClosed) {
        emit(hard ? AuthenticationLogoutHard() : AuthenticationLogout());
      }
    }
  }

  /// Emits the [AuthenticationLogout] state without modifying local storage.
  void emitLogout() {
    logAuth.debug('○○○○○○○ emit Logout state ○○○○○○○');
    emit(AuthenticationLogout());
  }

  /// Emits the [AuthenticationLogoutHard] state without modifying local storage.
  void emitLogoutHard() {
    logAuth.debug('○○○○○○○ emit HardLogout state ○○○○○○○');
    emit(AuthenticationLogoutHard());
  }

  /// Performs a hard logout on the repository without emitting a new state.
  Future<void> localLogout() => _transition(repository.clearAuthHard);
}

// --- Authentication States ---

abstract class AuthenticationState extends Equatable {
  const AuthenticationState();

  @override
  List<Object?> get props => [];
}

class AuthenticationInitial extends AuthenticationState {}

class AuthenticationLogout extends AuthenticationState {}

class AuthenticationLogoutHard extends AuthenticationState {}

class AuthenticationAuthenticated extends AuthenticationState {
  final AuthResponse auth;
  const AuthenticationAuthenticated({required this.auth});

  @override
  List<Object?> get props => [auth];
}

class AuthPasswordRequired extends AuthenticationState {}

class AuthSetupPassword extends AuthenticationState {}

class AuthSuspended extends AuthenticationState {}

class AuthBanned extends AuthenticationState {}

class IdentityPending extends AuthenticationState {}
