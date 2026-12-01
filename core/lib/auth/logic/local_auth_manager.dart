import 'dart:convert';
import 'package:meta/meta.dart';

import 'package:core/core.dart';

/// Access singleton [AuthLocalManager].
AuthLocalManager auth() => Core.get<AuthLocalManager>();

/// Asynchronously retrieve current user.
Future<AuthResponse?> user() => auth().getCurrentUser();

/// Manages local persistence for authentication data and defines backend auth actions.
///
/// It handles two main tokens:
/// 1. The token of the currently active profile ([currentUser.token]).
/// 2. The root token used to manage and switch between multiple profiles ([realToken]).
abstract class AuthLocalManager {
  static const String _kKeyCurrentUser = 'current_user';
  static const String _kKeyRealToken = 'real_token';

  AuthResponse<dynamic>? currentUser;
  final SharedPrefHelper _prefs;
  Future<void> _pendingWrite = Future.value();

  SecureAuthStorage get _secure => Core.get<SecureAuthStorage>();

  // Keep session writes and migration ordered.
  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _pendingWrite.then((_) => action());
    _pendingWrite = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Allows implementations to revoke the active token on explicit sign-out.
  Future<void> revokeSession() async {}

  /// Root token for managing associated profiles.
  String? realToken;

  AuthLocalManager({SharedPrefHelper? prefs})
    : _prefs = prefs ?? Core.get<SharedPrefHelper>();

  /// Load user data. Call at app startup.
  Future<void> init() async {
    await getCurrentUser();
  }

  // --- Local Persistence Logic ---

  /// Sets primary user (initial login). Saves both active profile and root token.
  @mustCallSuper
  Future<void> setAuth(AuthResponse<dynamic> auth) => _serialize(() async {
    await _saveCurrentUser(auth);
    await _saveRealAuthToken(auth.token);
    currentUser = auth;
    Core.get<I>().refresh();
  });

  @mustCallSuper
  Future<void> setSwitchAccount(AuthResponse<dynamic> auth) =>
      _serialize(() async {
        await _saveCurrentUser(auth);
        currentUser = auth;
      });

  Future<void> clearAuth() => _serialize(_clearCurrentUser);

  Future<void> _clearCurrentUser() async {
    currentUser = null;
    try {
      await _secure.deleteToken(_kKeyCurrentUser);
    } finally {
      await _prefs.remove(_kKeyCurrentUser);
    }
  }

  Future<void> clearAuthHard() => _serialize(() async {
    realToken = null;
    try {
      await _clearCurrentUser();
    } finally {
      try {
        await _secure.deleteToken(_kKeyRealToken);
      } finally {
        await _prefs.remove(_kKeyRealToken);
      }
    }
  });

  bool check() => currentUser != null;

  bool guest() => !check();

  /// Loads user from SharedPreferences and restores token from secure storage.
  Future<AuthResponse?> getCurrentUser() => _serialize(() async {
    if (currentUser != null) return currentUser;
    try {
      final stored = _prefs.get<String>(_kKeyCurrentUser);
      if (stored == null) return null;
      final metadata = jsonDecode(stored) as Map<String, dynamic>;
      var token = await _secure.readToken(_kKeyCurrentUser);
      final legacyToken = metadata['token'];
      if (token == null || token.trim().isEmpty) {
        if (legacyToken is! String || legacyToken.trim().isEmpty) return null;
        await _secure.saveToken(_kKeyCurrentUser, legacyToken);
        token = await _secure.readToken(_kKeyCurrentUser);
        if (token != legacyToken) return null;
      }
      final restored = AuthResponse.fromJson({...metadata, 'token': token});
      if (restored.user.id == null || restored.user.id.toString().isEmpty) {
        return null;
      }
      if (metadata.containsKey('token')) await _saveMetadata(restored);
      return currentUser = restored;
    } catch (_) {
      logAuth.warning('Stored session could not be restored');
      return null;
    }
  });

  Future<void> setCurrentUser(AuthResponse user) =>
      _serialize(() => _saveCurrentUser(user));

  Future<void> _saveCurrentUser(AuthResponse user) async {
    if (user.token.trim().isEmpty ||
        user.user.id == null ||
        user.user.id.toString().isEmpty) {
      throw const ServerFailure('invalid_auth_session');
    }
    await _secure.saveToken(_kKeyCurrentUser, user.token);
    await _saveMetadata(user);
  }

  Future<void> _saveMetadata(AuthResponse user) async {
    await _prefs.set<String>(
      _kKeyCurrentUser,
      jsonEncode(user.toJson()..remove('token')),
    );
  }

  /// Updates local user name/photo and persists.
  Future<bool> updateCurrentUser({String? name, String? photo}) async {
    final current = await getCurrentUser();
    return _serialize(() async {
      if (current == null || !identical(current, currentUser)) return false;
      if (name != null) current.user.name = name;
      if (photo != null) current.user.photo = photo;
      await _saveMetadata(current);
      return true;
    });
  }

  // --- Real Token Management ---

  Future<String?> getRealAuthToken() => _serialize(
    () async => realToken = await _secure.readToken(_kKeyRealToken),
  );

  Future<void> setRealAuthToken(String token) =>
      _serialize(() => _saveRealAuthToken(token));

  Future<void> _saveRealAuthToken(String token) async {
    await _secure.saveToken(_kKeyRealToken, token);
    realToken = token;
  }

  Future<void> updateToken(String newToken) => _serialize(() async {
    final current = currentUser;
    if (current == null || newToken.trim().isEmpty) return;
    await _secure.saveToken(_kKeyCurrentUser, newToken);
    current.token = newToken;
  });
}
