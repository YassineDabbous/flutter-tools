import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core/core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:notifications/notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _inboxDirty = 'push_fcm.refresh_inbox';
const _deletePending = 'push_fcm.delete_token';
const _sessionEndedAt = 'push_fcm.session_ended_at';

/// A background isolate can request a refresh without retaining account data.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await SharedPreferencesAsync().setBool(_inboxDirty, true);
}

class FcmPushProvider with WidgetsBindingObserver {
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  late final _prefs = SharedPreferencesAsync();
  NotificationService? _service;
  Future<void>? _initialization;
  Future<void> _tokenWork = Future.value();
  int _generation = 0;
  int? _lastSessionEnd;
  String? _lastTapId;
  bool _allowed = false;
  bool _mustDelete = false;

  Future<void> init(NotificationService service) async {
    if (!isSupported) return;
    await (_initialization ??= _initialize(service));
  }

  Future<void> _initialize(NotificationService service) async {
    try {
      await Firebase.initializeApp();
      _mustDelete = await _prefs.getBool(_deletePending) ?? false;
      _lastSessionEnd = await _prefs.getInt(_sessionEndedAt);
      // Earlier builds retained payloads without a recipient.
      await _prefs.remove('push_fcm.pending_data_messages');
    } catch (error) {
      _initialization = null;
      Object().logNet.warning('FCM initialization failed', error);
      return;
    }
    _service = service;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    FirebaseMessaging.onMessage.listen((message) {
      if (_isCurrentMessage(message)) service.handleFcmPayload(message.data);
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
    // The existing Laravel API accepts legacy FCM registration tokens.
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen(
      (token) => syncToken(refreshedToken: token),
    );
    Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) syncToken();
    });
    WidgetsBinding.instance.addObserver(this);
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _handleTap(initial);
    } catch (error) {
      Object().logNet.warning(
        'Could not recover initial notification tap',
        error,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _startMessaging());
  }

  // An old tray entry can still be tapped after switching accounts.
  bool _isCurrentMessage(RemoteMessage message) {
    final cutoff = _lastSessionEnd;
    final sentAt = message.sentTime?.millisecondsSinceEpoch;
    return !_mustDelete &&
        (cutoff == null || sentAt == null || sentAt > cutoff);
  }

  void _handleTap(RemoteMessage message) {
    if (!_isCurrentMessage(message)) return;
    final id = message.messageId;
    if (id != null && id == _lastTapId) return;
    _lastTapId = id;
    _service?.handleNotificationTap(message.data);
  }

  Future<void> _startMessaging() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      _allowed = settings.authorizationStatus != AuthorizationStatus.denied;
      syncToken();
      await _refreshInbox();
    } catch (error) {
      Object().logNet.warning('FCM setup failed', error);
    }
  }

  void invalidateToken() {
    if (!isSupported) return;
    final generation = ++_generation;
    final endedAt = DateTime.now().millisecondsSinceEpoch;
    _lastSessionEnd = endedAt;
    _mustDelete = true;
    _tokenWork = _tokenWork.then((_) async {
      try {
        if (generation != _generation) return;
        _mustDelete = true;
        await _prefs.setBool(_deletePending, true);
        await _prefs.setInt(_sessionEndedAt, endedAt);
        await _deleteToken();
      } catch (error) {
        Object().logNet.warning('FCM token cleanup pending', error);
      }
    });
  }

  Future<void> _deleteToken() async {
    if (!_mustDelete) return;
    // ignore: deprecated_member_use
    await FirebaseMessaging.instance.deleteToken();
    await _prefs.remove(_deletePending);
    _mustDelete = false;
  }

  void syncToken({String? refreshedToken}) {
    final session = auth().currentUser;
    final service = _service;
    if (service == null) return;
    if (!_mustDelete && (!_allowed || session == null)) return;
    final generation = _generation;
    final knownToken = _mustDelete ? null : refreshedToken;
    _tokenWork = _tokenWork.then((_) async {
      try {
        if (generation != _generation ||
            !identical(auth().currentUser, session)) {
          return;
        }
        await _deleteToken();
        if (!_allowed || session == null || generation != _generation) return;
        final token =
            knownToken ??
            // ignore: deprecated_member_use
            await FirebaseMessaging.instance.getToken();
        if (token != null &&
            generation == _generation &&
            identical(auth().currentUser, session)) {
          await service.registerFcmToken(token);
        }
      } catch (error) {
        Object().logNet.warning('FCM token sync pending', error);
      }
    });
  }

  Future<void> _refreshInbox() async {
    try {
      if (await _prefs.getBool(_inboxDirty) == true) {
        await _prefs.remove(_inboxDirty);
        _service?.refreshInbox();
      }
    } catch (error) {
      Object().logNet.warning(
        'Could not reconcile background notifications',
        error,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      syncToken();
      unawaited(_refreshInbox());
    }
  }
}
