import 'dart:async';

import 'package:core/core.dart';
import 'package:geolocator/geolocator.dart' as Geo;

class LocatorImpl implements Locator {
  @override
  Future openAppSettings() async {
    await Geo.Geolocator.openAppSettings();
  }

  @override
  Future<Position> pickFromMap(context, Position position) {
    throw UnimplementedError();
  }

  @override
  Future<Position> viewInMap(context, Position position) {
    throw UnimplementedError();
  }

  @override
  Future<Position> getCurrentPosition() async {
    bool serviceEnabled;
    Geo.LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geo.Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled don't continue
      // accessing the position and request users of the
      // App to enable the location services.
      throw const LocationAccessFailure(
        LocationAccessFailureKind.servicesDisabled,
      );
    }

    permission = await Geo.Geolocator.checkPermission();
    if (permission == Geo.LocationPermission.denied) {
      permission = await Geo.Geolocator.requestPermission();
      if (permission == Geo.LocationPermission.denied) {
        // Permissions are denied, next time you could try
        // requesting permissions again (this is also where
        // Android's shouldShowRequestPermissionRationale
        // returned true. According to Android guidelines
        // your App should show an explanatory UI now.
        throw const LocationAccessFailure(
          LocationAccessFailureKind.permissionDenied,
        );
      }
    }

    if (permission == Geo.LocationPermission.deniedForever) {
      // Permissions are denied forever, handle appropriately.

      throw const LocationAccessFailure(
        LocationAccessFailureKind.permissionPermanentlyDenied,
      );
    }

    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device.
    final Geo.Position p;
    try {
      p = await Geo.Geolocator.getCurrentPosition();
    } on TimeoutException {
      throw const LocationAccessFailure(LocationAccessFailureKind.timeout);
    } catch (_) {
      throw const LocationAccessFailure(LocationAccessFailureKind.unavailable);
    }
    return Position(
      latitude: p.latitude,
      longitude: p.longitude,
      timestamp: p.timestamp.toUtc(),
      heading: p.heading,
      speed: p.speed,
      accuracy: p.accuracy,
    );
  }

  /// ~10 m distance filter: fused provider wake-ups instead of a
  /// `getCurrentPosition()` poll every tick (courier GPS publisher owns
  /// the 5 s move-cap / 15 s stationary heartbeat).
  static const _streamLocationSettings = Geo.LocationSettings(
    distanceFilter: 10,
  );

  @override
  Stream<Position> positionStream() {
    return (Geo.Geolocator.getPositionStream(
      locationSettings: _streamLocationSettings,
    ).map(
      (p) => Position(
        latitude: p.latitude,
        longitude: p.longitude,
        timestamp: p.timestamp.toUtc(),
        heading: p.heading,
        speed: p.speed,
        accuracy: p.accuracy,
      ),
    ));
  }
}
