
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:core/core.dart';

/// Abstract base class for all application configurations and constants.
///
/// Concrete classes implement this to provide environment-specific settings
/// (e.g., development, production).
abstract class Config {
  const Config();

  // --- Localization Settings ---
  bool get showBackendErrorMessages => true;

  String get defaultLocalization => 'en';

  String get defaultCurrency => 'TND';

  String get appName => 'Rebelo';

  String get appSlogon => 'Everything on demand';

  String get appLogo => 'assets/imgs/logo.png';

  String get appVersionNumber => '1.0.0';

  /// Geocoder search scope FALLBACK: used at startup and whenever the
  /// resolved zone carries no country. `LocationBLoC` replaces this with the
  /// zone's own country code as soon as a zone resolves.
  String get countryCode => 'TN';

  int get appID => 1;

  /// App-context code for `X-App` + `{app}.*` channels. Null = global
  /// session (today: always null — round-2 decision, forcing a code 404s
  /// global-only surfaces like BOOK).
  String? get appCode => null;

  String get sentryDSN => '';

  List<CustomTheme> get themes => [
    CustomTheme('Light', ThemeData.light()),
    CustomTheme('Dark', ThemeData.dark()),
  ];

  List<CustomLang> get supportedLocales => const [
    CustomLang('English', Locale('en')),
    CustomLang('Français', Locale('fr')),
    CustomLang('العربية', Locale('ar')),
  ];

  List<String> get localDirectories => const [
    'assets/lang/i18n',
  ];

  ///
  /// Fake Gps Helper
  ///

  bool get useFakeGps =>
      kDebugMode &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.windows &&
      const bool.fromEnvironment('COURIER_FAKE_GPS');

  int get fakeGpsPort => const int.fromEnvironment('COURIER_FAKE_GPS_PORT', defaultValue: 8765);


  ///
  /// HOST
  ///

  String get urlScheme => !kDebugMode ? 'https' : 'http';

  String get baseUrl => '$urlScheme://$_host/api/v1';
  

  /// Loopback-aware host: the Android emulator reaches the dev machine via
  /// `10.0.2.2`; desktop OSes use their own loopback. Override with
  /// `--dart-define API_HOST=<lan-ip>` (e.g. physical devices).
  String get _host {
    const apiHost = String.fromEnvironment('API_HOST');
    if (apiHost.isNotEmpty) return apiHost;
    if (kDebugMode) return debugHost;
    return prodHost;
  }

  String get prodHost;

  String get debugHost {
    if (defaultTargetPlatform==TargetPlatform.android) return '10.0.2.2';
    return '127.0.0.1';
  }
  

  ///
  /// PUSHER - WEBSOCKET
  ///
  
  String get pusherKey => 'rebelo-key';

  String get pusherCluster => 'mt1';

  String? get pusherHost {
    const configuredHost = String.fromEnvironment('PUSHER_HOST');
    if (configuredHost.isNotEmpty) return configuredHost;
    return _host;
  }
  
  int? get pusherPort => const int.fromEnvironment(
    'PUSHER_PORT',
    defaultValue: kDebugMode ? 80 : 443,
  );

  String? get pusherScheme => const String.fromEnvironment(
    'PUSHER_SCHEME',
    defaultValue: kDebugMode ? 'ws' : 'wss',
  );

  // Laravel's default `POST /broadcasting/auth` lives OUTSIDE the `/api/v1`
  // prefix baked into [baseUrl]. Derive the origin by stripping the version
  // segment so socket auth hits nginx on port 80 (`http://host/broadcasting/auth`),
  // not `http://host/api/v1/broadcasting/auth` (404).
  String get broadcastingAuthUrl => '${baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '')}/broadcasting/auth';


  // --- Safety ---
  /// Emergency dispatch number dialed by the ride safety toolkit SOS.
  String get emergencyPhone => '197';

  /// Support/report-issue destination for the safety toolkit.
  String get supportUrl => 'https://rebelo.shop/support';

  /// Public trip-tracking URL template. `{uuid}` is replaced with the order
  /// UUID; when null the toolkit shares the `rebelo://tracking/<uuid>` deep
  /// link instead.
  String? get trackingUrl => null;

}
