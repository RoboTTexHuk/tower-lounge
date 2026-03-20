import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show Platform, HttpHeaders, HttpClient, HttpClientRequest, HttpClientResponse;

import 'package:appsflyer_sdk/appsflyer_sdk.dart' as appsflyer_core;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show
    MethodChannel,
    SystemChrome,
    SystemUiOverlayStyle,
    MethodCall,
    VoidCallback;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:fruitlounge/pushLounge.dart';
import 'package:http/http.dart' as http;

import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz_zone;
import 'dart:math' as math;

// ============================================================================
// Константы
// ============================================================================

const String dressRetroLoadedOnceKey = 'loaded_once';
const String dressRetroStatEndpoint = 'https://res.towergame.online/stat';
const String dressRetroCachedFcmKey = 'cached_fcm';
const String dressRetroCachedDeepKey = 'cached_deep_push_uri';

const Set<String> kBankSchemes = {
  'td',
  'rbc',
  'cibc',
  'scotiabank',
  'bmo',
  'bmodigitalbanking',
  'desjardins',
  'tangerine',
  'nationalbank',
  'simplii',
  'dominotoronto',
};

const Set<String> kBankDomains = {
  'td.com',
  'tdcanadatrust.com',
  'easyweb.td.com',
  'rbc.com',
  'royalbank.com',
  'online.royalbank.com',
  'cibc.com',
  'cibc.ca',
  'online.cibc.com',
  'scotiabank.com',
  'scotiaonline.scotiabank.com',
  'bmo.com',
  'bmo.ca',
  'bmodigitalbanking.com',
  'desjardins.com',
  'tangerine.ca',
  'nbc.ca',
  'nationalbank.ca',
  'simplii.com',
  'simplii.ca',
  'dominotoronto.com',
  'dominobank.com',
};

// ============================================================================
// Loader
// ============================================================================

class FruitLoungeLoader extends StatefulWidget {
  const FruitLoungeLoader({Key? key}) : super(key: key);

  @override
  State<FruitLoungeLoader> createState() => _FruitLoungeLoaderState();
}

class _FruitLoungeLoaderState extends State<FruitLoungeLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _leftWordAnimation;
  late Animation<double> _rightWordAnimation;
  late Animation<double> _opacityAnimation;
  late Animation<double> _topBarAnimation;
  late Animation<double> _bottomBarAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _leftWordAnimation =
        CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.7, curve: Curves.easeOut));
    _rightWordAnimation =
        CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.7, curve: Curves.easeOut));
    _opacityAnimation =
        CurvedAnimation(parent: _controller, curve: const Interval(0.2, 1.0, curve: Curves.easeIn));
    _topBarAnimation =
        CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.6, curve: Curves.easeOut));
    _bottomBarAnimation =
        CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.6, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _accentColor => const Color(0xFF7EB6FF);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double fullWidth = math.min(constraints.maxWidth, 320);
        final double lineWidth = fullWidth * 0.8;

        return SizedBox(
          width: fullWidth,
          height: 120,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (BuildContext context, _) {
              final double leftOffset =
                  (1 - _leftWordAnimation.value) * (fullWidth / 2);
              final double rightOffset =
                  (1 - _rightWordAnimation.value) * (fullWidth / 2);

              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: lineWidth,
                    height: 8,
                    child: Align(
                      alignment: Alignment.center,
                      child: FractionallySizedBox(
                        widthFactor: _topBarAnimation.value,
                        child: Container(
                          height: 2,
                          color: _accentColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRect(
                    child: SizedBox(
                      width: fullWidth,
                      height: 60,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.translate(
                            offset: Offset(-leftOffset, 0),
                            child: Opacity(
                              opacity: _opacityAnimation.value,
                              child: Text(
                                'TOWER',
                                style: TextStyle(
                                  color: _accentColor,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 4,
                                ),
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: Offset(rightOffset, 0),
                            child: Opacity(
                              opacity: _opacityAnimation.value,
                              child: Text(
                                'LOUNGE',
                                style: TextStyle(
                                  color: _accentColor,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 4,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: lineWidth,
                    height: 8,
                    child: Align(
                      alignment: Alignment.center,
                      child: FractionallySizedBox(
                        widthFactor: _bottomBarAnimation.value,
                        child: Container(
                          height: 2,
                          color: _accentColor,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

// ============================================================================
// Лёгкие сервисы
// ============================================================================

class TowerLoungeLoggerService {
  static final TowerLoungeLoggerService sharedInstance =
  TowerLoungeLoggerService._internalConstructor();

  TowerLoungeLoggerService._internalConstructor();

  factory TowerLoungeLoggerService() => sharedInstance;

  final Connectivity towerLoungeConnectivity = Connectivity();

  void logInfo(Object message) => print('[I] $message');
  void logWarn(Object message) => print('[W] $message');
  void logError(Object message) => print('[E] $message');
}

class TowerLoungeNetworkService {
  final TowerLoungeLoggerService towerLoungeLogger = TowerLoungeLoggerService();

  Future<void> postJson(
      String url,
      Map<String, dynamic> data,
      ) async {
    try {
      await http.post(
        Uri.parse(url),
        headers: <String, String>{'Content-Type': 'application/json'},
        body: jsonEncode(data),
      );
    } catch (error) {
      towerLoungeLogger.logError('postJson error: $error');
    }
  }
}

// ============================================================================
// Профиль устройства
// ============================================================================

class TowerLoungeDeviceProfile {
  String? deviceId;
  String? sessionId = 'session';
  String? platformName;
  String? osVersion;
  String? appVersion;
  String? languageCode;
  String? timezoneName;
  bool pushEnabled = false;

  bool safeAreaEnabled = false;
  String? safeAreaColor;

  String? baseUserAgent;

  Map<String, dynamic>? lastPushData;

  Map<String, dynamic>? savels;

  Future<void> initialize() async {
    final DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo androidInfo =
      await deviceInfoPlugin.androidInfo;
      deviceId = androidInfo.id;
      platformName = 'android';
      osVersion = androidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo iosInfo = await deviceInfoPlugin.iosInfo;
      deviceId = iosInfo.identifierForVendor;
      platformName = 'ios';
      osVersion = iosInfo.systemVersion;
    }

    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    appVersion = packageInfo.version;
    languageCode = Platform.localeName.split('_').first;
    timezoneName = tz_zone.local.name;
    sessionId = 'test-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> toMap({String? fcmToken}) => <String, dynamic>{
    'fcm_token': fcmToken ?? 'missing_token',
    'device_id': deviceId ?? 'missing_id',
    'app_name': 'bannn',
    'instance_id': sessionId ?? 'missing_session',
    'platform': platformName ?? 'missing_system',
    'os_version': osVersion ?? 'missing_build',
    'app_version': appVersion ?? 'missing_app',
    'language': languageCode ?? 'en',
    'timezone': timezoneName ?? 'UTC',
    'push_enabled': pushEnabled,
    'safe_area_native': safeAreaEnabled,
    'useragent': baseUserAgent ?? 'unknown_useragent',
    'savels': savels ?? <String, dynamic>{},
  };
}

// ============================================================================
// AppsFlyer Spy
// ============================================================================

class TowerLoungeAnalyticsSpyService {
  appsflyer_core.AppsFlyerOptions? appsFlyerOptions;
  appsflyer_core.AppsflyerSdk? appsFlyerSdk;

  String appsFlyerUid = '';
  String appsFlyerData = '';

  Map<String, dynamic>? appsFlyerOneLinkData;

  void startTracking({VoidCallback? onUpdate}) {
    final appsflyer_core.AppsFlyerOptions config =
    appsflyer_core.AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6758657360',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    appsFlyerOptions = config;
    appsFlyerSdk = appsflyer_core.AppsflyerSdk(config);

    appsFlyerSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    appsFlyerSdk?.startSDK(
      onSuccess: () =>
          TowerLoungeLoggerService().logInfo('RetroCarAnalyticsSpy started'),
      onError: (int code, String msg) =>
          TowerLoungeLoggerService().logError('RetroCarAnalyticsSpy error $code: $msg'),
    );

    appsFlyerSdk?.onInstallConversionData((dynamic value) {
      appsFlyerData = value.toString();
      onUpdate?.call();
    });

    appsFlyerSdk?.getAppsFlyerUID().then((dynamic value) {
      appsFlyerUid = value.toString();
      onUpdate?.call();
    });
  }

  void setOneLinkData(Map<String, dynamic> data) {
    appsFlyerOneLinkData = data;
    TowerLoungeLoggerService()
        .logInfo('TowerLoungeAnalyticsSpyService: OneLink data updated: $data');
  }
}

// ============================================================================
// FCM фон
// ============================================================================

@pragma('vm:entry-point')
Future<void> towerLoungeFcmBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  TowerLoungeLoggerService().logInfo('bg-fcm: ${message.messageId}');
  TowerLoungeLoggerService().logInfo('bg-data: ${message.data}');

  final dynamic link = message.data['uri'];
  if (link != null) {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        dressRetroCachedDeepKey,
        link.toString(),
      );
    } catch (e) {
      TowerLoungeLoggerService().logError('bg-fcm save deep failed: $e');
    }
  }
}

// ============================================================================
// FCM Bridge — токен
// ============================================================================

class TowerLoungeFcmBridge {
  final TowerLoungeLoggerService logger = TowerLoungeLoggerService();

  static const MethodChannel _tokenChannel =
  MethodChannel('com.example.fcm/token');

  String? token;
  final List<void Function(String)> tokenWaiters =
  <void Function(String)>[];

  String? get fcmToken => token;

  Timer? _requestTimer;
  int _requestAttempts = 0;
  final int _maxAttempts = 10;

  TowerLoungeFcmBridge() {
    _tokenChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'setToken') {
        final String tokenString = call.arguments as String;
        logger.logInfo(
            'TowerLoungeFcmBridge: got token from native channel = $tokenString');
        if (tokenString.isNotEmpty) {
          setToken(tokenString);
        }
      }
    });

    restoreToken();
    _requestNativeToken();
    _startRequestTimer();
  }

  Future<void> _requestNativeToken() async {
    try {
      logger.logInfo('TowerLoungeFcmBridge: request native getToken()');
      final String? nativeToken =
      await _tokenChannel.invokeMethod<String>('getToken');
      if (nativeToken != null && nativeToken.isNotEmpty) {
        logger.logInfo(
            'TowerLoungeFcmBridge: native getToken() returns $nativeToken');
        setToken(nativeToken);
      } else {
        logger.logWarn(
            'TowerLoungeFcmBridge: native getToken() returned empty');
      }
    } catch (e) {
      logger.logWarn('TowerLoungeFcmBridge: getToken invoke error: $e');
    }
  }

  void _startRequestTimer() {
    _requestTimer?.cancel();
    _requestAttempts = 0;

    _requestTimer = Timer.periodic(const Duration(seconds: 5), (Timer t) async {
      if ((token ?? '').isNotEmpty) {
        logger.logInfo(
            'TowerLoungeFcmBridge: token already set, stop request timer');
        t.cancel();
        return;
      }

      if (_requestAttempts >= _maxAttempts) {
        logger.logWarn(
            'TowerLoungeFcmBridge: max getToken attempts reached, stop timer');
        t.cancel();
        return;
      }

      _requestAttempts++;
      logger.logInfo(
          'TowerLoungeFcmBridge: retry getToken() attempt #$_requestAttempts');
      await _requestNativeToken();
    });
  }

  Future<void> restoreToken() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? cachedToken =
      prefs.getString(dressRetroCachedFcmKey);
      if (cachedToken != null && cachedToken.isNotEmpty) {
        logger.logInfo(
            'TowerLoungeFcmBridge: restored cached token = $cachedToken');
        setToken(cachedToken, notify: false);
      }
    } catch (e) {
      logger.logError('restoreToken error: $e');
    }
  }

  Future<void> persistToken(String newToken) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(dressRetroCachedFcmKey, newToken);
    } catch (e) {
      logger.logError('persistToken error: $e');
    }
  }

  void setToken(
      String newToken, {
        bool notify = true,
      }) {
    token = newToken;
    persistToken(newToken);

    if (notify) {
      for (final void Function(String) callback
      in List<void Function(String)>.from(tokenWaiters)) {
        try {
          callback(newToken);
        } catch (error) {
          logger.logWarn('fcm waiter error: $error');
        }
      }
      tokenWaiters.clear();
    }
  }

  Future<void> waitForToken(
      Function(String token) onToken,
      ) async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if ((token ?? '').isNotEmpty) {
        onToken(token!);
        return;
      }

      tokenWaiters.add(onToken);
    } catch (error) {
      logger.logError('waitForToken error: $error');
    }
  }

  void dispose() {
    _requestTimer?.cancel();
  }
}

// ============================================================================
// Splash / Hall
// ============================================================================

class TowerLoungeHall extends StatefulWidget {
  const TowerLoungeHall({Key? key}) : super(key: key);

  @override
  State<TowerLoungeHall> createState() => _TowerLoungeHallState();
}

class _TowerLoungeHallState extends State<TowerLoungeHall> {
  final TowerLoungeFcmBridge fcmBridgeInstance = TowerLoungeFcmBridge();
  bool navigatedOnce = false;
  Timer? fallbackTimer;

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));

    fcmBridgeInstance.waitForToken((String fcmToken) {
      goToHarbor(fcmToken);
    });

    fallbackTimer = Timer(
      const Duration(seconds: 8),
          () => goToHarbor(''),
    );
  }

  void goToHarbor(String signal) {
    if (navigatedOnce) return;
    navigatedOnce = true;
    fallbackTimer?.cancel();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<Widget>(
        builder: (BuildContext context) =>
            TowerLoungeHarbor(towerLoungeSignal: signal),
      ),
    );
  }

  @override
  void dispose() {
    fallbackTimer?.cancel();
    fcmBridgeInstance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: FruitLoungeLoader(),
        ),
      ),
    );
  }
}

// ============================================================================
// ViewModel + Courier
// ============================================================================

class TowerLoungeBosunViewModel {
  final TowerLoungeDeviceProfile deviceProfileInstance;
  final TowerLoungeAnalyticsSpyService analyticsSpyInstance;

  TowerLoungeBosunViewModel({
    required this.deviceProfileInstance,
    required this.analyticsSpyInstance,
  });

  Map<String, dynamic> deviceMap(String? fcmToken) =>
      deviceProfileInstance.toMap(fcmToken: fcmToken);

  Map<String, dynamic> appsFlyerPayload(
      String? token, {
        String? deepLink,
      }) {
    final Map<String, dynamic> onelinkData =
        analyticsSpyInstance.appsFlyerOneLinkData ??
            <String, dynamic>{};

    return <String, dynamic>{
      'content': <String, dynamic>{
        'af_data': analyticsSpyInstance.appsFlyerData,
        'af_id': analyticsSpyInstance.appsFlyerUid,
        'fb_app_name': 'bannn',
        'app_name': 'bannn',
        'onelink': onelinkData,
        'bundle_identifier': 'com.edfoe.swedbona',
        'app_version': '1.4.0',
        'apple_id': '6758657360',
        'fcm_token': token ?? 'no_token',
        'device_id': deviceProfileInstance.deviceId ?? 'no_device',
        'instance_id':
        deviceProfileInstance.sessionId ?? 'no_instance',
        'platform': deviceProfileInstance.platformName ?? 'no_type',
        'os_version': deviceProfileInstance.osVersion ?? 'no_os',
        'language': deviceProfileInstance.languageCode ?? 'en',
        'timezone': deviceProfileInstance.timezoneName ?? 'UTC',
        'push_enabled': deviceProfileInstance.pushEnabled,
        'useruid': analyticsSpyInstance.appsFlyerUid,
        'safearea': deviceProfileInstance.safeAreaEnabled,
        'safearea_color':
        deviceProfileInstance.safeAreaColor ?? '',
        'useragent':
        deviceProfileInstance.baseUserAgent ?? 'unknown_useragent',
        'push':
        deviceProfileInstance.lastPushData ?? <String, dynamic>{},
        'deep': deepLink,
      },
    };
  }
}

class TowerLoungeCourierService {
  final TowerLoungeBosunViewModel bosun;
  final InAppWebViewController? Function() getWebViewController;

  TowerLoungeCourierService({
    required this.bosun,
    required this.getWebViewController,
  });

  Future<InAppWebViewController?> _waitForController({
    Duration timeout = const Duration(seconds: 10),
    Duration interval = const Duration(milliseconds: 200),
  }) async {
    final TowerLoungeLoggerService logger = TowerLoungeLoggerService();
    final DateTime start = DateTime.now();

    while (DateTime.now().difference(start) < timeout) {
      final InAppWebViewController? c = getWebViewController();
      if (c != null) {
        return c;
      }
      await Future<void>.delayed(interval);
    }

    logger.logWarn('_waitForController: timeout, controller is still null');
    return null;
  }

  Future<void> putDeviceToLocalStorage(String? token) async {
    final InAppWebViewController? controller = await _waitForController();
    if (controller == null) return;

    final Map<String, dynamic> map = bosun.deviceMap(token);
    TowerLoungeLoggerService().logInfo("applocal (${jsonEncode(map)});");

    try {
      await controller.evaluateJavascript(
        source:
        "localStorage.setItem('app_data', JSON.stringify(${jsonEncode(map)}));",
      );
    } catch (e, st) {
      TowerLoungeLoggerService()
          .logError('putDeviceToLocalStorage error: $e\n$st');
    }
  }

  Future<void> sendRawToPage(
      String? token, {
        String? deepLink,
      }) async {
    final InAppWebViewController? controller = await _waitForController();
    if (controller == null) return;

    final Map<String, dynamic> payload =
    bosun.appsFlyerPayload(token, deepLink: deepLink);

    final String jsonString = jsonEncode(payload);

    TowerLoungeLoggerService().logInfo('SendRawData: $jsonString');

    final String jsSafeJson = jsonEncode(jsonString);
    final String jsCode = 'sendRawData($jsSafeJson);';

    try {
      await controller.evaluateJavascript(source: jsCode);
    } catch (e, st) {
      TowerLoungeLoggerService()
          .logError('sendRawToPage evaluateJavascript error: $e\n$st');
    }
  }
}

// ============================================================================
// Статистика
// ============================================================================

Future<String> towerLoungeResolveFinalUrl(
    String startUrl, {
      int maxHops = 10,
    }) async {
  final HttpClient httpClient = HttpClient();

  try {
    Uri currentUri = Uri.parse(startUrl);

    for (int index = 0; index < maxHops; index++) {
      final HttpClientRequest request =
      await httpClient.getUrl(currentUri);
      request.followRedirects = false;
      final HttpClientResponse response = await request.close();

      if (response.isRedirect) {
        final String? locationHeader =
        response.headers.value(HttpHeaders.locationHeader);
        if (locationHeader == null || locationHeader.isEmpty) {
          break;
        }

        final Uri nextUri = Uri.parse(locationHeader);
        currentUri = nextUri.hasScheme
            ? nextUri
            : currentUri.resolveUri(nextUri);
        continue;
      }

      return currentUri.toString();
    }

    return currentUri.toString();
  } catch (error) {
    print('goldenLuxuryResolveFinalUrl error: $error');
    return startUrl;
  } finally {
    httpClient.close(force: true);
  }
}

Future<void> towerLoungePostStat({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageLoadTs,
}) async {
  try {
    final String resolvedUrl = await towerLoungeResolveFinalUrl(url);

    final Map<String, dynamic> payload = <String, dynamic>{
      'event': event,
      'timestart': timeStart,
      'timefinsh': timeFinish,
      'url': resolvedUrl,
      'appleID': '6758657360',
      'open_count': '$appSid/$timeStart',
    };

    print('goldenLuxuryStat $payload');

    final http.Response response = await http.post(
      Uri.parse('$dressRetroStatEndpoint/$appSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );

    print(
        'goldenLuxuryStat resp=${response.statusCode} body=${response.body}');
  } catch (error) {
    print('goldenLuxuryPostStat error: $error');
  }
}

// ============================================================================
// Банковские утилиты
// ============================================================================

bool towerLoungeIsBankScheme(Uri uri) {
  final String scheme = uri.scheme.toLowerCase();
  return kBankSchemes.contains(scheme);
}

bool towerLoungeIsBankDomain(Uri uri) {
  final String host = uri.host.toLowerCase();
  if (host.isEmpty) return false;

  for (final String bank in kBankDomains) {
    final String bankHost = bank.toLowerCase();
    if (host == bankHost || host.endsWith('.$bankHost')) {
      return true;
    }
  }
  return false;
}

Future<bool> towerLoungeOpenBank(Uri uri) async {
  try {
    if (towerLoungeIsBankScheme(uri)) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return ok;
    }

    if ((uri.scheme == 'http' || uri.scheme == 'https') &&
        towerLoungeIsBankDomain(uri)) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return ok;
    }
  } catch (e) {
    print('towerLoungeOpenBank error: $e; url=$uri');
  }
  return false;
}

// ============================================================================
// Главный WebView — Harbor
// ============================================================================

class TowerLoungeHarbor extends StatefulWidget {
  final String? towerLoungeSignal;

  const TowerLoungeHarbor({super.key, required this.towerLoungeSignal});

  @override
  State<TowerLoungeHarbor> createState() => _TowerLoungeHarborState();
}

class _TowerLoungeHarborState extends State<TowerLoungeHarbor>
    with WidgetsBindingObserver {
  InAppWebViewController? webViewController;
  final String homeUrl = 'https://res.towergame.online/';

  int webViewKeyCounter = 0;
  DateTime? sleepAt;
  bool veilVisible = false;
  double warmProgress = 0.0;
  late Timer warmTimer;
  final int warmSeconds = 6;
  bool coverVisible = true;

  bool loadedOnceSent = false;
  int? firstPageTimestamp;

  TowerLoungeCourierService? courier;
  TowerLoungeBosunViewModel? bosunInstance;

  String currentUrl = '';
  int startLoadTimestamp = 0;

  final TowerLoungeDeviceProfile deviceProfileInstance = TowerLoungeDeviceProfile();
  final TowerLoungeAnalyticsSpyService analyticsSpyInstance =
  TowerLoungeAnalyticsSpyService();

  final Set<String> specialSchemes = <String>{
    'tg',
    'telegram',
    'whatsapp',
    'viber',
    'skype',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
    'bnl',
  };

  final Set<String> externalHosts = <String>{
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
    'm.me',
    'signal.me',
    'bnl.com',
    'www.bnl.com',
    'facebook.com',
    'www.facebook.com',
    'm.facebook.com',
    'instagram.com',
    'www.instagram.com',
    'twitter.com',
    'www.twitter.com',
    'x.com',
    'www.x.com',
  };

  String? deepLinkFromPush;

  String? baseUserAgentValue;
  String currentUserAgentValue = "";
  String? trackedCurrentUrl;

  String? serverUserAgent;

  bool safeAreaEnabledState = false;
  Color safeAreaBackgroundColor = const Color(0xFF000000);

  bool startupSendRawDone = false;

  String? pendingLoadedJs;

  bool loadedJsExecutedOnce = false;

  bool isInGoogleAuth = false;

  List<String> buttonWhitelist = <String>[];
  bool showBackButton = false;

  static const MethodChannel appsFlyerDeepLinkChannel =
  MethodChannel('appsflyer_deeplink_channel');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    firstPageTimestamp = DateTime.now().millisecondsSinceEpoch;
    trackedCurrentUrl = homeUrl;

    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          coverVisible = false;
        });
      }
    });

    Future<void>.delayed(const Duration(seconds: 7), () {
      if (!mounted) return;
      setState(() {
        veilVisible = true;
      });
    });

    bindPushChannelFromAppDelegate();
    bindAppsFlyerDeepLinkChannel();
    bootHarbor();
  }

  void bindAppsFlyerDeepLinkChannel() {
    appsFlyerDeepLinkChannel.setMethodCallHandler(
          (MethodCall call) async {
        if (call.method == 'onDeepLink') {
          try {
            final dynamic args = call.arguments;

            Map<String, dynamic> payload;

            print(" Data Deepl link ${args.toString()}");
            if (args is Map) {
              payload = Map<String, dynamic>.from(args as Map);
            } else if (args is String) {
              payload = jsonDecode(args) as Map<String, dynamic>;
            } else {
              payload = <String, dynamic>{'raw': args.toString()};
            }

            TowerLoungeLoggerService().logInfo(
              'AppsFlyer onDeepLink from iOS: $payload',
            );

            final dynamic raw = payload['raw'];
            if (raw is Map) {
              final Map<String, dynamic> normalized =
              Map<String, dynamic>.from(raw as Map);

              print("One Link Data $normalized");
              analyticsSpyInstance.setOneLinkData(normalized);
            } else {
              analyticsSpyInstance.setOneLinkData(payload);
            }
          } catch (e, st) {
            TowerLoungeLoggerService()
                .logError('Error in onDeepLink handler: $e\n$st');
          }
        }
      },
    );
  }

  void bindPushChannelFromAppDelegate() {
    const MethodChannel pushChannel = MethodChannel('com.example.fcm/push');

    pushChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'setPushData') {
        try {
          Map<String, dynamic> pushData;
          if (call.arguments is Map) {
            pushData = Map<String, dynamic>.from(call.arguments);
            print("Get Push Data $pushData");
          } else if (call.arguments is String) {
            pushData =
            jsonDecode(call.arguments as String) as Map<String, dynamic>;
          } else {
            pushData = <String, dynamic>{'raw': call.arguments.toString()};
          }

          TowerLoungeLoggerService()
              .logInfo('Got push data from AppDelegate: $pushData');

          deviceProfileInstance.lastPushData = pushData;

          final dynamic uriRaw = pushData['uri'] ?? pushData['deep_link'];
          if (uriRaw != null && uriRaw.toString().isNotEmpty) {
            final String u = uriRaw.toString();
            deepLinkFromPush = u;
            await saveCachedDeep(u);
          }
        } catch (e, st) {
          TowerLoungeLoggerService()
              .logError('setPushData handler error: $e\n$st');
        }
      }
    });
  }

  Future<void> updateUserAgentFromServerPayload(
      Map<dynamic, dynamic> root) async {
    String? fullua;
    String? uatail;

    final dynamic content = root['content'];
    if (content is Map) {
      if (content['fullua'] != null &&
          content['fullua'].toString().trim().isNotEmpty) {
        fullua = content['fullua'].toString().trim();
      }
      if (content['uatail'] != null &&
          content['uatail'].toString().trim().isNotEmpty) {
        uatail = content['uatail'].toString().trim();
      }
    }

    if (fullua == null &&
        root['fullua'] != null &&
        root['fullua'].toString().trim().isNotEmpty) {
      fullua = root['fullua'].toString().trim();
    }
    if (uatail == null &&
        root['uatail'] != null &&
        root['uatail'].toString().trim().isNotEmpty) {
      uatail = root['uatail'].toString().trim();
    }

    if (uatail == null) {
      final dynamic adata = root['adata'];
      if (adata is Map &&
          adata['uatail'] != null &&
          adata['uatail'].toString().trim().isNotEmpty) {
        uatail = adata['uatail'].toString().trim();
      }
    }

    await applyUserAgent(fullua: fullua, uatail: uatail);
  }

  Future<void> applyUserAgent({String? fullua, String? uatail}) async {
    if (webViewController == null) return;

    if (baseUserAgentValue == null || baseUserAgentValue!.trim().isEmpty) {
      try {
        final ua = await webViewController!.evaluateJavascript(
          source: "navigator.userAgent",
        );
        if (ua is String && ua.trim().isNotEmpty) {
          baseUserAgentValue = ua.trim();
          currentUserAgentValue = baseUserAgentValue!;
          deviceProfileInstance.baseUserAgent = baseUserAgentValue;
          TowerLoungeLoggerService()
              .logInfo('Base User-Agent detected: $baseUserAgentValue');
        }
      } catch (e) {
        TowerLoungeLoggerService()
            .logWarn('Failed to get base userAgent from JS: $e');
      }
    }

    if (baseUserAgentValue == null || baseUserAgentValue!.trim().isEmpty) {
      TowerLoungeLoggerService()
          .logWarn('Base User-Agent is still null/empty, skip UA update');
      return;
    }

    TowerLoungeLoggerService().logInfo(
        'Server UA payload: fullua="$fullua", uatail="$uatail", base="$baseUserAgentValue"');

    String newUa;
    if (fullua != null && fullua.trim().isNotEmpty) {
      newUa = fullua.trim();
    } else if (uatail != null && uatail.trim().isNotEmpty) {
      newUa = "${baseUserAgentValue!}/${uatail.trim()}";
    } else {
      newUa = "${baseUserAgentValue!}";
    }

    serverUserAgent = newUa;
    TowerLoungeLoggerService()
        .logInfo('Server UA calculated and stored: $serverUserAgent');
  }

  Future<void> applyNormalUserAgentIfNeeded() async {
    if (webViewController == null) return;

    if (isInGoogleAuth) {
      TowerLoungeLoggerService().logInfo(
          'Skip normal UA apply because we are in Google auth flow');
      return;
    }

    final String targetUa = serverUserAgent ?? baseUserAgentValue ?? 'random';

    if (targetUa == currentUserAgentValue) {
      TowerLoungeLoggerService()
          .logInfo('Normal UA unchanged, keeping: $currentUserAgentValue');
      return;
    }

    TowerLoungeLoggerService()
        .logInfo('Applying NORMAL WebView User-Agent: $targetUa');

    try {
      await webViewController!.setSettings(
        settings: InAppWebViewSettings(userAgent: targetUa),
      );
      currentUserAgentValue = targetUa;
      print('[UA] NORMAL WEBVIEW USER AGENT: $currentUserAgentValue');
    } catch (e) {
      TowerLoungeLoggerService()
          .logError('Error while setting normal User-Agent "$targetUa": $e');
    }
  }

  Future<void> printJsUserAgent() async {
    if (webViewController == null) return;

    try {
      final ua = await webViewController!.evaluateJavascript(
        source: "navigator.userAgent",
      );

      if (ua is String) {
        print('[JS UA] navigator.userAgent = $ua');
      } else {
        print('[JS UA] navigator.userAgent (non-string) = $ua');
      }
    } catch (e, st) {
      print('Error reading navigator.userAgent: $e\n$st');
    }
  }

  Future<void> debugPrintCurrentUserAgent() async {
    TowerLoungeLoggerService()
        .logInfo('[STATE UA] _currentUserAgent = $currentUserAgentValue');
    await printJsUserAgent();
  }

  bool isGoogleUrl(Uri uri) {
    final String full = uri.toString().toLowerCase();
    return full.contains('google');
  }

  Future<void> addRandomToUserAgentForGoogle() async {
    if (webViewController == null) return;

    const String targetUa = 'random';

    if (currentUserAgentValue == targetUa && isInGoogleAuth) {
      TowerLoungeLoggerService()
          .logInfo('Already in Google flow with random UA, skip reapply');
      return;
    }

    TowerLoungeLoggerService().logInfo(
        'Switching User-Agent to RANDOM for Google URL: $targetUa');

    try {
      await webViewController!.setSettings(
        settings: InAppWebViewSettings(userAgent: targetUa),
      );
      currentUserAgentValue = targetUa;
      isInGoogleAuth = true;
      print('[UA] GOOGLE RANDOM USER AGENT: $currentUserAgentValue');
    } catch (e) {
      TowerLoungeLoggerService().logError(
          'Error while setting RANDOM User-Agent for Google URL: $e');
    }
  }

  Future<void> restoreUserAgentAfterGoogleIfNeeded() async {
    if (!isInGoogleAuth) {
      return;
    }
    TowerLoungeLoggerService()
        .logInfo('Restoring normal User-Agent after leaving Google URL');
    isInGoogleAuth = false;
    await applyNormalUserAgentIfNeeded();
  }

  Future<void> loadLoadedFlag() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    loadedOnceSent = prefs.getBool(dressRetroLoadedOnceKey) ?? false;
  }

  Future<void> saveLoadedFlag() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(dressRetroLoadedOnceKey, true);
    loadedOnceSent = true;
  }

  Future<void> loadCachedDeep() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? cached = prefs.getString(dressRetroCachedDeepKey);
      if ((cached ?? '').isNotEmpty) {
        deepLinkFromPush = cached;
      }
    } catch (_) {}
  }

  Future<void> saveCachedDeep(String uri) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(dressRetroCachedDeepKey, uri);
    } catch (_) {}
  }

  Future<void> sendLoadedOnce({
    required String url,
    required int timestart,
  }) async {
    if (loadedOnceSent) return;

    final int now = DateTime.now().millisecondsSinceEpoch;

    await towerLoungePostStat(
      event: 'Loaded',
      timeStart: timestart,
      timeFinish: now,
      url: url,
      appSid: analyticsSpyInstance.appsFlyerUid,
      firstPageLoadTs: firstPageTimestamp,
    );

    await saveLoadedFlag();
  }

  void bootHarbor() {
    startWarmProgress();
    wireFcmHandlers();
    analyticsSpyInstance.startTracking(
      onUpdate: () => setState(() {}),
    );
    bindNotificationTap();
    prepareDeviceProfile();
  }

  void wireFcmHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final dynamic link = message.data['uri'];
      if (link != null) {
        final String uri = link.toString();
        deepLinkFromPush = uri;
        await saveCachedDeep(uri);
      } else {
        resetHomeAfterDelay();
      }
    });

    FirebaseMessaging.onMessageOpenedApp
        .listen((RemoteMessage message) async {
      final dynamic link = message.data['uri'];
      if (link != null) {
        final String uri = link.toString();
        deepLinkFromPush = uri;
        await saveCachedDeep(uri);

        navigateToUri(uri);

        await pushDeviceInfo();
        await pushAppsFlyerData();
      } else {
        resetHomeAfterDelay();
      }
    });
  }

  void bindNotificationTap() {
    MethodChannel('com.example.fcm/notification')
        .setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onNotificationTap') {
        final Map<String, dynamic> payload =
        Map<String, dynamic>.from(call.arguments);
        final String? uriRaw = payload['uri']?.toString();

        if (uriRaw != null &&
            uriRaw.isNotEmpty &&
            !uriRaw.contains('Нет URI')) {
          final String uri = uriRaw;
          deepLinkFromPush = uri;
          await saveCachedDeep(uri);

          if (!context.mounted) return;

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<Widget>(
              builder: (BuildContext context) => FruitLoungeTableView(uri),
            ),
                (Route<dynamic> route) => false,
          );

          await pushDeviceInfo();
          await pushAppsFlyerData();
        }
      }
    });
  }

  Future<void> prepareDeviceProfile() async {
    try {
      await deviceProfileInstance.initialize();

      final FirebaseMessaging messaging = FirebaseMessaging.instance;
      final NotificationSettings settings =
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      deviceProfileInstance.pushEnabled =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus ==
                  AuthorizationStatus.provisional;

      await loadLoadedFlag();
      await loadCachedDeep();

      bosunInstance = TowerLoungeBosunViewModel(
        deviceProfileInstance: deviceProfileInstance,
        analyticsSpyInstance: analyticsSpyInstance,
      );

      courier = TowerLoungeCourierService(
        bosun: bosunInstance!,
        getWebViewController: () => webViewController,
      );
    } catch (error) {
      TowerLoungeLoggerService().logError('prepareDeviceProfile fail: $error');
    }
  }

  void navigateToUri(String link) async {
    try {
      await webViewController?.loadUrl(
        urlRequest: URLRequest(url: WebUri(link)),
      );
    } catch (error) {
      TowerLoungeLoggerService().logError('navigate error: $error');
    }
  }

  void resetHomeAfterDelay() {
    Future<void>.delayed(const Duration(seconds: 3), () {
      try {
        webViewController?.loadUrl(
          urlRequest: URLRequest(url: WebUri(homeUrl)),
        );
      } catch (_) {}
    });
  }

  String? resolveTokenForShip() {
    if (widget.towerLoungeSignal != null && widget.towerLoungeSignal!.isNotEmpty) {
      return widget.towerLoungeSignal;
    }
    return null;
  }

  Future<void> sendAllDataToPageTwice() async {
    await pushDeviceInfo();
    await pushAppsFlyerData();
    Future<void>.delayed(const Duration(seconds: 6), () async {
      await pushDeviceInfo();
      await pushAppsFlyerData();
    });
  }

  Future<void> pushDeviceInfo() async {
    final String? token = resolveTokenForShip();

    try {
      await courier?.putDeviceToLocalStorage(token);
    } catch (error) {
      TowerLoungeLoggerService().logError('pushDeviceInfo error: $error');
    }
  }

  Future<void> pushAppsFlyerData() async {
    final String? token = resolveTokenForShip();

    try {
      await courier?.sendRawToPage(
        token,
        deepLink: deepLinkFromPush,
      );
    } catch (error) {
      TowerLoungeLoggerService().logError('pushAppsFlyerData error: $error');
    }
  }

  void startWarmProgress() {
    int tick = 0;
    warmProgress = 0.0;

    warmTimer =
        Timer.periodic(const Duration(milliseconds: 100), (Timer timer) {
          if (!mounted) return;

          setState(() {
            tick++;
            warmProgress = tick / (warmSeconds * 10);

            if (warmProgress >= 1.0) {
              warmProgress = 1.0;
              warmTimer.cancel();
            }
          });
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      sleepAt = DateTime.now();
    }

    if (state == AppLifecycleState.resumed) {
      if (Platform.isIOS && sleepAt != null) {
        final DateTime now = DateTime.now();
        final Duration drift = now.difference(sleepAt!);

        if (drift > const Duration(minutes: 25)) {
          reboardHarbor();
        }
      }
      sleepAt = null;
    }
  }

  void reboardHarbor() {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<Widget>(
          builder: (BuildContext context) =>
              TowerLoungeHarbor(towerLoungeSignal: widget.towerLoungeSignal),
        ),
            (Route<dynamic> route) => false,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    warmTimer.cancel();
    super.dispose();
  }

  bool isBareEmail(Uri uri) {
    final String scheme = uri.scheme;
    if (scheme.isNotEmpty) return false;
    final String raw = uri.toString();
    return raw.contains('@') && !raw.contains(' ');
  }

  Uri toMailto(Uri uri) {
    final String full = uri.toString();
    final List<String> parts = full.split('?');
    final String email = parts.first;
    final Map<String, String> queryParams = parts.length > 1
        ? Uri.splitQueryString(parts[1])
        : <String, String>{};

    return Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );
  }

  Future<bool> openMailExternal(Uri mailto) async {
    try {
      final String scheme = mailto.scheme.toLowerCase();
      final String path = mailto.path.toLowerCase();

      TowerLoungeLoggerService().logInfo(
          'openMailExternal: scheme=$scheme path=$path uri=$mailto');

      if (scheme != 'mailto') {
        final bool ok = await launchUrl(
          mailto,
          mode: LaunchMode.externalApplication,
        );
        TowerLoungeLoggerService()
            .logInfo('openMailExternal: non-mailto result=$ok');
        return ok;
      }

      final bool can = await canLaunchUrl(mailto);
      TowerLoungeLoggerService()
          .logInfo('openMailExternal: canLaunchUrl(mailto) = $can');

      if (can) {
        final bool ok = await launchUrl(
          mailto,
          mode: LaunchMode.externalApplication,
        );
        TowerLoungeLoggerService()
            .logInfo('openMailExternal: externalApplication result=$ok');
        if (ok) return true;
      }

      TowerLoungeLoggerService().logWarn(
          'openMailExternal: no native handler for mailto, fallback to Gmail Web');
      final Uri gmailUri = gmailizeMailto(mailto);
      final bool webOk = await openWeb(gmailUri);
      TowerLoungeLoggerService()
          .logInfo('openMailExternal: Gmail Web fallback result=$webOk');
      return webOk;
    } catch (e, st) {
      TowerLoungeLoggerService()
          .logError('openMailExternal error: $e\n$st; url=$mailto');
      return false;
    }
  }

  Future<bool> openMailWeb(Uri mailto) async {
    final Uri gmailUri = gmailizeMailto(mailto);
    return openWeb(gmailUri);
  }

  Uri gmailizeMailto(Uri mailUri) {
    final Map<String, String> queryParams = mailUri.queryParameters;

    final Map<String, String> params = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (mailUri.path.isNotEmpty) 'to': mailUri.path,
      if ((queryParams['subject'] ?? '').isNotEmpty)
        'su': queryParams['subject']!,
      if ((queryParams['body'] ?? '').isNotEmpty)
        'body': queryParams['body']!,
      if ((queryParams['cc'] ?? '').isNotEmpty)
        'cc': queryParams['cc']!,
      if ((queryParams['bcc'] ?? '').isNotEmpty)
        'bcc': queryParams['bcc']!,
    };

    return Uri.https('mail.google.com', '/mail/', params);
  }

  bool isPlatformLink(Uri uri) {
    final String scheme = uri.scheme.toLowerCase();
    if (specialSchemes.contains(scheme)) {
      return true;
    }

    if (scheme == 'http' || scheme == 'https') {
      final String host = uri.host.toLowerCase();

      if (externalHosts.contains(host)) {
        return true;
      }

      if (host.endsWith('t.me')) return true;
      if (host.endsWith('wa.me')) return true;
      if (host.endsWith('m.me')) return true;
      if (host.endsWith('signal.me')) return true;
      if (host.endsWith('facebook.com')) return true;
      if (host.endsWith('instagram.com')) return true;
      if (host.endsWith('twitter.com')) return true;
      if (host.endsWith('x.com')) return true;
    }

    return false;
  }

  String digitsOnly(String source) =>
      source.replaceAll(RegExp(r'[^0-9+]'), '');

  Uri httpizePlatformUri(Uri uri) {
    final String scheme = uri.scheme.toLowerCase();

    if (scheme == 'tg' || scheme == 'telegram') {
      final Map<String, String> qp = uri.queryParameters;
      final String? domain = qp['domain'];

      if (domain != null && domain.isNotEmpty) {
        return Uri.https(
          't.me',
          '/$domain',
          <String, String>{
            if (qp['start'] != null) 'start': qp['start']!,
          },
        );
      }

      final String path = uri.path.isNotEmpty ? uri.path : '';

      return Uri.https(
        't.me',
        '/$path',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    if ((scheme == 'http' || scheme == 'https') &&
        uri.host.toLowerCase().endsWith('t.me')) {
      return uri;
    }

    if (scheme == 'viber') {
      return uri;
    }

    if (scheme == 'whatsapp') {
      final Map<String, String> qp = uri.queryParameters;
      final String? phone = qp['phone'];
      final String? text = qp['text'];

      if (phone != null && phone.isNotEmpty) {
        return Uri.https(
          'wa.me',
          '/${digitsOnly(phone)}',
          <String, String>{
            if (text != null && text.isNotEmpty) 'text': text,
          },
        );
      }

      return Uri.https(
        'wa.me',
        '/',
        <String, String>{
          if (text != null && text.isNotEmpty) 'text': text,
        },
      );
    }

    if ((scheme == 'http' || scheme == 'https') &&
        (uri.host.toLowerCase().endsWith('wa.me') ||
            uri.host.toLowerCase().endsWith('whatsapp.com'))) {
      return uri;
    }

    if (scheme == 'skype') {
      return uri;
    }

    if (scheme == 'fb-messenger') {
      final String path =
      uri.pathSegments.isNotEmpty ? uri.pathSegments.join('/') : '';
      final Map<String, String> qp = uri.queryParameters;

      final String id = qp['id'] ?? qp['user'] ?? path;

      if (id.isNotEmpty) {
        return Uri.https(
          'm.me',
          '/$id',
          uri.queryParameters.isEmpty ? null : uri.queryParameters,
        );
      }

      return Uri.https(
        'm.me',
        '/',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    if (scheme == 'sgnl') {
      final Map<String, String> qp = uri.queryParameters;
      final String? phone = qp['phone'];
      final String? username = qp['username'];

      if (phone != null && phone.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/#p/${digitsOnly(phone)}',
        );
      }

      if (username != null && username.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/#u/$username',
        );
      }

      final String path = uri.pathSegments.join('/');
      if (path.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/$path',
          uri.queryParameters.isEmpty ? null : uri.queryParameters,
        );
      }

      return uri;
    }

    if (scheme == 'tel') {
      return Uri.parse('tel:${digitsOnly(uri.path)}');
    }

    if (scheme == 'mailto') {
      return uri;
    }

    if (scheme == 'bnl') {
      final String newPath = uri.path.isNotEmpty ? uri.path : '';
      return Uri.https(
        'bnl.com',
        '/$newPath',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    return uri;
  }

  Future<bool> openWeb(Uri uri) async {
    try {
      if (await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
      )) {
        return true;
      }

      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      try {
        return await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }

  Future<bool> openExternal(Uri uri) async {
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      return false;
    }
  }

  void handleServerSavedata(String savedata) {
    print('onServerResponse savedata: $savedata');
  }

  Color parseHexColor(String hex) {
    String value = hex.trim();
    if (value.startsWith('#')) value = value.substring(1);
    if (value.length == 6) {
      value = 'FF$value';
    }
    final intColor = int.tryParse(value, radix: 16) ?? 0xFF000000;
    return Color(intColor);
  }

  Future<void> updateAppDataInLocalStorageFromProfile() async {
    if (webViewController == null) return;

    final String? token = resolveTokenForShip();
    final Map<String, dynamic> map =
    deviceProfileInstance.toMap(fcmToken: token);

    TowerLoungeLoggerService()
        .logInfo('updateAppDataFromProfile: ${jsonEncode(map)}');

    try {
      await webViewController!.evaluateJavascript(
        source:
        "localStorage.setItem('app_data', JSON.stringify(${jsonEncode(map)}));",
      );
    } catch (e, st) {
      TowerLoungeLoggerService().logError(
          'updateAppDataInLocalStorageFromProfile error: $e\n$st');
    }
  }

  void updateExtraDataFromServerPayload(Map<dynamic, dynamic> root) {
    try {
      final dynamic adataRaw = root['adata'];
      if (adataRaw is Map) {
        final Map adata = adataRaw;

        final dynamic buttonswlRaw = adata['buttonswl'];
        if (buttonswlRaw is List) {
          final List<String> list = buttonswlRaw
              .where((e) => e != null)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();
          setState(() {
            buttonWhitelist = list;
          });
          TowerLoungeLoggerService()
              .logInfo('buttonswl updated: $buttonWhitelist');
          updateBackButtonVisibility();
        }

        final dynamic savelsRaw = adata['savels'];
        if (savelsRaw is Map) {
          deviceProfileInstance.savels =
          Map<String, dynamic>.from(savelsRaw);
          TowerLoungeLoggerService()
              .logInfo('savels stored in profile: ${deviceProfileInstance.savels}');
          updateAppDataInLocalStorageFromProfile();
        }
      }
    } catch (e, st) {
      TowerLoungeLoggerService()
          .logError('Error in updateExtraDataFromServerPayload: $e\n$st');
    }
  }

  void updateSafeAreaFromServerPayload(Map<dynamic, dynamic> root) {
    TowerLoungeLoggerService()
        .logInfo('SAFEAREA RAW PAYLOAD: ${jsonEncode(root)}');

    bool? safearea;
    String? bgLightHex;
    String? bgDarkHex;

    final dynamic content = root['content'];
    if (content is Map) {
      if (content['safearea'] != null) {
        final dynamic raw = content['safearea'];
        if (raw is bool) {
          safearea = raw;
        } else if (raw is String) {
          final String v = raw.toLowerCase().trim();
          if (v == 'true' || v == '1' || v == 'yes') safearea = true;
          if (v == 'false' || v == '0' || v == 'no') safearea = false;
        } else if (raw is num) {
          safearea = raw != 0;
        }
      }

      if (content['safearea_color'] != null &&
          content['safearea_color'].toString().trim().isNotEmpty) {
        bgLightHex = content['safearea_color'].toString().trim();
        bgDarkHex = bgLightHex;
      }
    }

    final dynamic adata = root['adata'];
    if (adata is Map) {
      if (safearea == null && adata['safearea'] != null) {
        final dynamic raw = adata['safearea'];
        if (raw is bool) {
          safearea = raw;
        } else if (raw is String) {
          final String v = raw.toLowerCase().trim();
          if (v == 'true' || v == '1' || v == 'yes') safearea = true;
          if (v == 'false' || v == '0' || v == 'no') safearea = false;
        } else if (raw is num) {
          safearea = raw != 0;
        }
      }

      if (adata['bgsareaw'] != null &&
          adata['bgsareaw'].toString().trim().isNotEmpty) {
        bgLightHex = adata['bgsareaw'].toString().trim();
      }
      if (adata['bgsareab'] != null &&
          adata['bgsareab'].toString().trim().isNotEmpty) {
        bgDarkHex = adata['bgsareab'].toString().trim();
      }
    }

    if (safearea == null && root['safearea'] != null) {
      final dynamic raw = root['safearea'];
      if (raw is bool) {
        safearea = raw;
      } else if (raw is String) {
        final String v = raw.toLowerCase().trim();
        if (v == 'true' || v == '1' || v == 'yes') safearea = true;
        if (v == 'false' || v == '0' || v == 'no') safearea = false;
      } else if (raw is num) {
        safearea = raw != 0;
      }
    }

    TowerLoungeLoggerService().logInfo(
        'SAFEAREA PARSED: enabled=$safearea, light=$bgLightHex, dark=$bgDarkHex');

    if (safearea == null) {
      return;
    }

    final Brightness platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;

    String? chosenHex;
    if (platformBrightness == Brightness.light) {
      chosenHex = bgLightHex ?? bgDarkHex;
    } else {
      chosenHex = bgDarkHex ?? bgLightHex;
    }

    final bool enabled = safearea;
    Color background =
    enabled ? const Color(0xFF1A1A22) : const Color(0xFF000000);

    if (enabled && chosenHex != null && chosenHex.isNotEmpty) {
      background = parseHexColor(chosenHex);
    }

    setState(() {
      safeAreaEnabledState = enabled;
      safeAreaBackgroundColor = background;
      deviceProfileInstance.safeAreaEnabled = enabled;
      deviceProfileInstance.safeAreaColor =
      enabled ? (chosenHex ?? '#1A1A22') : '';
    });

    TowerLoungeLoggerService().logInfo(
        'SAFEAREA STATE UPDATED: enabled=$safeAreaEnabledState, color=$safeAreaBackgroundColor (brightness=$platformBrightness)');
  }

  bool matchesButtonWhitelist(String url) {
    if (url.isEmpty) return false;
    Uri? uri;
    try {
      uri = Uri.parse(url);
    } catch (_) {
      return false;
    }

    final String host = uri.host.toLowerCase();
    final String full = uri.toString();

    for (final String item in buttonWhitelist) {
      final String trimmed = item.trim();
      if (trimmed.isEmpty) continue;

      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        if (full.startsWith(trimmed)) return true;
      } else {
        final String domain = trimmed.toLowerCase();
        if (host == domain || host.endsWith('.$domain')) return true;
      }
    }

    return false;
  }

  Future<void> updateBackButtonVisibility() async {
    final String current = trackedCurrentUrl ?? currentUrl;
    final bool shouldShow = matchesButtonWhitelist(current);
    if (shouldShow != showBackButton) {
      setState(() {
        showBackButton = shouldShow;
      });
    }
  }

  Future<void> handleBackButtonPressed() async {
    if (webViewController == null) return;
    try {
      if (await webViewController!.canGoBack()) {
        await webViewController!.goBack();
      } else {
        await webViewController!.loadUrl(
          urlRequest: URLRequest(url: WebUri(homeUrl)),
        );
      }
    } catch (e, st) {
      TowerLoungeLoggerService()
          .logError('Error on back button pressed: $e\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    bindNotificationTap();

    final Color bgColor =
    safeAreaEnabledState ? safeAreaBackgroundColor : Colors.black;

    final Widget inAppWeb = Stack(
      children: <Widget>[
        if (coverVisible)
          const Center(child: FruitLoungeLoader())
        else
          Container(
            color: bgColor,
            child: Stack(
              children: <Widget>[
                InAppWebView(
                  key: ValueKey<int>(webViewKeyCounter),
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    disableDefaultErrorPage: true,
                    mediaPlaybackRequiresUserGesture: false,
                    allowsInlineMediaPlayback: true,
                    allowsPictureInPictureMediaPlayback: true,
                    useOnDownloadStart: true,
                    javaScriptCanOpenWindowsAutomatically: true,
                    useShouldOverrideUrlLoading: true,
                    supportMultipleWindows: true,
                    transparentBackground: true,
                  ),
                  initialUrlRequest: URLRequest(
                    url: WebUri(homeUrl),
                  ),
                  onWebViewCreated:
                      (InAppWebViewController controller) async {
                    webViewController = controller;
                    trackedCurrentUrl = homeUrl;

                    bosunInstance ??= TowerLoungeBosunViewModel(
                      deviceProfileInstance: deviceProfileInstance,
                      analyticsSpyInstance: analyticsSpyInstance,
                    );

                    courier ??= TowerLoungeCourierService(
                      bosun: bosunInstance!,
                      getWebViewController: () => webViewController,
                    );

                    try {
                      final ua = await controller.evaluateJavascript(
                        source: "navigator.userAgent",
                      );
                      if (ua is String && ua.trim().isNotEmpty) {
                        baseUserAgentValue = ua.trim();
                        currentUserAgentValue = baseUserAgentValue!;
                        deviceProfileInstance.baseUserAgent =
                            baseUserAgentValue;
                        TowerLoungeLoggerService().logInfo(
                            'Initial WebView User-Agent: $baseUserAgentValue');
                        print(
                            '[UA] INITIAL WEBVIEW USER AGENT: $baseUserAgentValue');
                      }
                    } catch (e) {
                      TowerLoungeLoggerService().logWarn(
                          'Failed to read navigator.userAgent on create: $e');
                    }

                    await applyNormalUserAgentIfNeeded();

                    controller.addJavaScriptHandler(
                      handlerName: 'onServerResponse',
                      callback: (List<dynamic> args) async {
                        if (args.isEmpty) return null;

                        print("Get Data server $args");

                        try {
                          dynamic first = args[0];

                          if (first is List && first.isNotEmpty) {
                            first = first.first;
                          }

                          if (first is Map) {
                            final Map<dynamic, dynamic> root = first;

                            if (root['savedata'] != null) {
                              handleServerSavedata(
                                  root['savedata'].toString());
                            }

                            updateExtraDataFromServerPayload(root);
                            updateSafeAreaFromServerPayload(root);
                            await updateUserAgentFromServerPayload(root);

                            await applyNormalUserAgentIfNeeded();

                            try {
                              if (!loadedJsExecutedOnce) {
                                final dynamic adataRaw = root['adata'];
                                if (adataRaw is Map) {
                                  final Map adata = adataRaw;
                                  final dynamic loadedJsRaw =
                                  adata['loadedjs'];
                                  if (loadedJsRaw != null) {
                                    final String loadedJs =
                                    loadedJsRaw.toString().trim();
                                    if (loadedJs.isNotEmpty) {
                                      pendingLoadedJs = loadedJs;
                                      TowerLoungeLoggerService().logInfo(
                                        'loadedjs received, will execute ONCE after 6 seconds',
                                      );

                                      Future<void>.delayed(
                                        const Duration(seconds: 6),
                                            () async {
                                          if (!mounted) return;
                                          if (loadedJsExecutedOnce) {
                                            TowerLoungeLoggerService().logInfo(
                                                'Skipping loadedjs: already executed once');
                                            return;
                                          }
                                          if (webViewController == null) {
                                            TowerLoungeLoggerService().logWarn(
                                                'Skipping loadedjs execution: controller is null');
                                            return;
                                          }
                                          final String? jsToRun =
                                              pendingLoadedJs;
                                          if (jsToRun == null ||
                                              jsToRun.isEmpty) {
                                            return;
                                          }
                                          TowerLoungeLoggerService().logInfo(
                                              'Executing loadedjs from server payload (ONCE, delayed 6s)');
                                          try {
                                            await webViewController
                                                ?.evaluateJavascript(
                                              source: jsToRun,
                                            );
                                            loadedJsExecutedOnce = true;
                                          } catch (e, st) {
                                            TowerLoungeLoggerService().logError(
                                                'Error executing delayed loadedjs: $e\n$st');
                                          }
                                        },
                                      );
                                    }
                                  }
                                }
                              } else {
                                TowerLoungeLoggerService().logInfo(
                                    'loadedjs ignored: already executed once earlier');
                              }
                            } catch (e, st) {
                              TowerLoungeLoggerService().logError(
                                  'Error scheduling loadedjs: $e\n$st');
                            }
                          }
                        } catch (e, st) {
                          print('onServerResponse error: $e\n$st');
                        }

                        return null;
                      },
                    );
                  },
                  onLoadStart:
                      (InAppWebViewController controller, Uri? uri) async {
                    setState(() {
                      startLoadTimestamp =
                          DateTime.now().millisecondsSinceEpoch;
                    });

                    final Uri? viewUri = uri;
                    if (viewUri != null) {
                      trackedCurrentUrl = viewUri.toString();

                      if (isGoogleUrl(viewUri)) {
                        await addRandomToUserAgentForGoogle();
                      } else {
                        await restoreUserAgentAfterGoogleIfNeeded();
                        await applyNormalUserAgentIfNeeded();
                      }

                      await updateBackButtonVisibility();

                      if (isBareEmail(viewUri)) {
                        try {
                          await controller.stopLoading();
                        } catch (_) {}
                        final Uri mailto = toMailto(viewUri);
                        await openMailExternal(mailto);
                        return;
                      }

                      final String scheme =
                      viewUri.scheme.toLowerCase();

                      if (scheme == 'mailto') {
                        try {
                          await controller.stopLoading();
                        } catch (_) {}
                        await openMailExternal(viewUri);
                        return;
                      }

                      if (towerLoungeIsBankScheme(viewUri)) {
                        try {
                          await controller.stopLoading();
                        } catch (_) {}
                        await towerLoungeOpenBank(viewUri);
                        return;
                      }

                      if (scheme != 'http' && scheme != 'https') {
                        try {
                          await controller.stopLoading();
                        } catch (_) {}
                      }
                    }
                  },
                  onLoadError: (
                      InAppWebViewController controller,
                      Uri? uri,
                      int code,
                      String message,
                      ) async {
                    final int now =
                        DateTime.now().millisecondsSinceEpoch;
                    final String event =
                        'InAppWebViewError(code=$code, message=$message)';

                    await towerLoungePostStat(
                      event: event,
                      timeStart: now,
                      timeFinish: now,
                      url: uri?.toString() ?? '',
                      appSid: analyticsSpyInstance.appsFlyerUid,
                      firstPageLoadTs: firstPageTimestamp,
                    );
                  },
                  onReceivedError: (
                      InAppWebViewController controller,
                      WebResourceRequest request,
                      WebResourceError error,
                      ) async {
                    final int now =
                        DateTime.now().millisecondsSinceEpoch;
                    final String description =
                    (error.description ?? '').toString();
                    final String event =
                        'WebResourceError(code=$error, message=$description)';

                    await towerLoungePostStat(
                      event: event,
                      timeStart: now,
                      timeFinish: now,
                      url: request.url?.toString() ?? '',
                      appSid: analyticsSpyInstance.appsFlyerUid,
                      firstPageLoadTs: firstPageTimestamp,
                    );
                  },
                  onLoadStop:
                      (InAppWebViewController controller, Uri? uri) async {
                    setState(() {
                      currentUrl = uri.toString();
                      trackedCurrentUrl = currentUrl;
                    });

                    if (uri != null && !isGoogleUrl(uri)) {
                      await restoreUserAgentAfterGoogleIfNeeded();
                      await applyNormalUserAgentIfNeeded();
                    }

                    await debugPrintCurrentUserAgent();

                    await sendAllDataToPageTwice();
                    await updateBackButtonVisibility();

                    Future<void>.delayed(
                      const Duration(seconds: 20),
                          () {
                        sendLoadedOnce(
                          url: currentUrl.toString(),
                          timestart: startLoadTimestamp,
                        );
                      },
                    );
                  },
                  shouldOverrideUrlLoading:
                      (InAppWebViewController controller,
                      NavigationAction action) async {
                    final Uri? uri = action.request.url;
                    if (uri == null) {
                      return NavigationActionPolicy.ALLOW;
                    }

                    trackedCurrentUrl = uri.toString();
                    await updateBackButtonVisibility();

                    if (isGoogleUrl(uri)) {
                      await addRandomToUserAgentForGoogle();
                    } else {
                      await restoreUserAgentAfterGoogleIfNeeded();
                      await applyNormalUserAgentIfNeeded();
                    }

                    if (isBareEmail(uri)) {
                      final Uri mailto = toMailto(uri);
                      await openMailExternal(mailto);
                      return NavigationActionPolicy.CANCEL;
                    }

                    final String scheme = uri.scheme.toLowerCase();

                    if (scheme == 'mailto') {
                      await openMailExternal(uri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (towerLoungeIsBankScheme(uri)) {
                      await towerLoungeOpenBank(uri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if ((scheme == 'http' || scheme == 'https') &&
                        towerLoungeIsBankDomain(uri)) {
                      await towerLoungeOpenBank(uri);

                      if (isAdobeRedirect(uri)) {
                        if (context.mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdobeRedirectScreen(uri: uri),
                            ),
                          );
                        }
                        return NavigationActionPolicy.CANCEL;
                      }
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (scheme == 'tel') {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                      return NavigationActionPolicy.CANCEL;
                    }

                    final String host = uri.host.toLowerCase();
                    final bool isSocial =
                        host.endsWith('facebook.com') ||
                            host.endsWith('instagram.com') ||
                            host.endsWith('twitter.com') ||
                            host.endsWith('x.com');

                    if (isSocial) {
                      await openExternal(uri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (isPlatformLink(uri)) {
                      final Uri webUri =
                      httpizePlatformUri(uri);
                      await openExternal(webUri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (scheme != 'http' && scheme != 'https') {
                      return NavigationActionPolicy.CANCEL;
                    }

                    return NavigationActionPolicy.ALLOW;
                  },
                  onCreateWindow:
                      (InAppWebViewController controller,
                      CreateWindowAction request) async {
                    final Uri? uri = request.request.url;
                    if (uri == null) {
                      return false;
                    }

                    trackedCurrentUrl = uri.toString();
                    await updateBackButtonVisibility();

                    if (isGoogleUrl(uri)) {
                      await addRandomToUserAgentForGoogle();
                    } else {
                      await restoreUserAgentAfterGoogleIfNeeded();
                      await applyNormalUserAgentIfNeeded();
                    }

                    if (towerLoungeIsBankScheme(uri) ||
                        ((uri.scheme == 'http' ||
                            uri.scheme == 'https') &&
                            towerLoungeIsBankDomain(uri))) {
                      await towerLoungeOpenBank(uri);
                      return false;
                    }

                    if (isBareEmail(uri)) {
                      final Uri mailto = toMailto(uri);
                      await openMailExternal(mailto);
                      return false;
                    }

                    final String scheme = uri.scheme.toLowerCase();

                    if (scheme == 'mailto') {
                      await openMailExternal(uri);
                      return false;
                    }

                    if (scheme == 'tel') {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                      return false;
                    }

                    final String host = uri.host.toLowerCase();
                    final bool isSocial =
                        host.endsWith('facebook.com') ||
                            host.endsWith('instagram.com') ||
                            host.endsWith('twitter.com') ||
                            host.endsWith('x.com');

                    if (isSocial) {
                      await openExternal(uri);
                      return false;
                    }

                    if (isPlatformLink(uri)) {
                      final Uri webUri =
                      httpizePlatformUri(uri);
                      await openExternal(webUri);
                      return false;
                    }

                    if (scheme == 'http' || scheme == 'https') {
                      controller.loadUrl(
                        urlRequest: URLRequest(
                          url: WebUri(uri.toString()),
                        ),
                      );
                    }

                    return false;
                  },
                  onDownloadStartRequest:
                      (InAppWebViewController controller,
                      DownloadStartRequest req) async {
                    await openExternal(req.url);
                  },
                ),
                Visibility(
                  visible: !veilVisible,
                  child: const Center(child: FruitLoungeLoader()),
                ),
              ],
            ),
          ),
      ],
    );

    final Widget topBackBar = (safeAreaEnabledState && showBackButton)
        ? Container(
      color: safeAreaBackgroundColor,
      padding: const EdgeInsets.only(left: 4, right: 4),
      height: 48,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: handleBackButtonPressed,
          ),
        ],
      ),
    )
        : const SizedBox.shrink();

    final Widget fullScreen = Column(
      children: [
        topBackBar,
        Expanded(child: inAppWeb),
      ],
    );

    final Widget body = safeAreaEnabledState
        ? SafeArea(
      child: fullScreen,
    )
        : fullScreen;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SizedBox.expand(
          child: ColoredBox(
            color: bgColor,
            child: body,
          ),
        ),
      ),
    );
  }

  bool isAdobeRedirect(Uri uri) {
    final String host = uri.host.toLowerCase();
    return host == 'c00.adobe.com';
  }
}

// ---------------------- Экран для c00.adobe.com ----------------------

class AdobeRedirectScreen extends StatelessWidget {
  final Uri uri;

  const AdobeRedirectScreen({super.key, required this.uri});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF111111),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "Go to the App Store and download the app.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                ),
              ),
              SizedBox(height: 24),
              SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// main()
// ============================================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(towerLoungeFcmBackgroundHandler);

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  tz_data.initializeTimeZones();

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: TowerLoungeHall(),
    ),
  );
}