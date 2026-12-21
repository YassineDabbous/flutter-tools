import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

import 'geolocator.dart';

/// Reads simulated fixes from the local Rebelo GPS simulator.
class SimulatorLocator extends LocatorImpl {
  SimulatorLocator({int port = 8765})
    : _endpoint = Uri(
        scheme: 'ws',
        host: '127.0.0.1',
        port: port,
        path: '/gps',
      ) {
    if (port < 1 || port > 65535) {
      throw RangeError.range(port, 1, 65535, 'port');
    }
  }

  static const _connectTimeout = Duration(seconds: 3);
  static const _retryDelay = Duration(seconds: 2);
  static const _fixTimeout = Duration(seconds: 8);
  static const _idleTimeout = Duration(seconds: 15);

  final Uri _endpoint;
  late final _positions = StreamController<Position>.broadcast(
    onListen: () => unawaited(_connect()),
    onCancel: _disconnect,
  );
  HttpClient? _client;
  WebSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  final _fixAge = Stopwatch();
  Position? _latestFix;
  StateError? _inactivePlayback;

  @override
  Future<Position> getCurrentPosition() async {
    final inactive = _inactivePlayback;
    if (inactive != null) throw inactive;
    final fix = _latestFix;
    if (fix != null && _fixAge.elapsed < _idleTimeout) return fix;
    return _positions.stream
        .timeout(
          _fixTimeout,
          onTimeout: (sink) => sink.addError(
            TimeoutException('No fix received from $_endpoint'),
          ),
        )
        .first;
  }

  @override
  Stream<Position> positionStream() => _positions.stream.timeout(
    _idleTimeout,
    onTimeout: (sink) =>
        sink.addError(TimeoutException('No recent fix from $_endpoint')),
  );

  Future<void> _connect() async {
    final client = HttpClient();
    _client = client;
    try {
      final socket =
          await WebSocket.connect(_endpoint.toString(), customClient: client)
              .then((socket) {
                if (_client == client) return socket;
                socket.close().ignore();
                return null;
              })
              .timeout(_connectTimeout);
      if (socket == null) return;
      if (_client != client) {
        socket.close().ignore();
        return;
      }
      _socket = socket;
      _subscription = socket.listen(
        _readMessage,
        onError: (Object error, StackTrace stack) =>
            _connectionLost(client, error, stack),
        onDone: () => _connectionLost(
          client,
          StateError('GPS simulator disconnected from $_endpoint'),
        ),
      );
    } catch (error, stack) {
      _connectionLost(client, error, stack);
    }
  }

  void _connectionLost(HttpClient client, Object error, [StackTrace? stack]) {
    if (_client != client) return;
    _disconnect();
    _positions.addError(error, stack);
    _retry = Timer(_retryDelay, () => unawaited(_connect()));
  }

  void _disconnect() {
    _retry?.cancel();
    _retry = null;
    _subscription?.cancel().ignore();
    _subscription = null;
    _socket?.close().ignore();
    _socket = null;
    _client?.close(force: true);
    _client = null;
    _latestFix = null;
    _fixAge.stop();
    _inactivePlayback = null;
  }

  void _readMessage(dynamic frame) {
    try {
      if (frame is! String) {
        throw const FormatException('Expected a GPS simulator JSON message');
      }
      final message = jsonDecode(frame);
      if (message is! Map<String, dynamic>) {
        throw const FormatException('Expected a GPS simulator JSON object');
      }
      final type = message['type'];
      if (type != 'location' && type != 'state') return;
      if (message['version'] != 1) {
        throw const FormatException(
          'Unsupported GPS simulator message version',
        );
      }

      if (type == 'state') {
        final state = message['state'];
        switch (state) {
          case 'idle' || 'paused' || 'finished':
            _latestFix = null;
            _fixAge.stop();
            final error = StateError('GPS simulator playback is $state');
            _inactivePlayback = error;
            _positions.addError(error);
          case 'running':
            _inactivePlayback = null;
            _latestFix = null;
            _fixAge.stop();
        }
        return;
      }

      final latitude = _readNumber(message['latitude']);
      final longitude = _readNumber(message['longitude']);
      if (latitude == null ||
          latitude.abs() > 90 ||
          longitude == null ||
          longitude.abs() > 180) {
        throw const FormatException('Invalid GPS simulator coordinates');
      }

      final position = Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: DateTime.tryParse(message['timestamp']?.toString() ?? '')
            ?.toUtc(),
        speed: _readNumber(message['speed']),
        heading: _readNumber(message['heading']),
        accuracy: _readNumber(message['accuracy']),
      );
      _latestFix = position;
      _fixAge
        ..reset()
        ..start();
      _positions.add(position);
    } on FormatException catch (error, stack) {
      _positions.addError(error, stack);
    }
  }

  static double? _readNumber(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : null;
}
