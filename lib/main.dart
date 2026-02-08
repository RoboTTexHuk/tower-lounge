import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show Platform, HttpHeaders, HttpClient, HttpClientRequest, HttpClientResponse;
import 'dart:math' as math;
import 'dart:ui';

import 'package:appsflyer_sdk/appsflyer_sdk.dart' as appsflyer_core;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodChannel, SystemChrome, SystemUiOverlayStyle, MethodCall;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:fruitlounge/pushLounge.dart';
import 'package:http/http.dart' as http;

import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz_zone;


// ============================================================================
// Константы
// ============================================================================

const String dressRetroLoadedOnceKey = 'loaded_once';
const String dressRetroStatEndpoint = 'https://res.towergame.online/stat';
const String dressRetroCachedFcmKey = 'cached_fcm';
const String dressRetroCachedDeepKey = 'cached_deep_push_uri';

// ---------------------- Банк: схемы и домены ----------------------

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
// Лёгкие сервисы
// ============================================================================

class FruitLoungeLoggerService {
  static final FruitLoungeLoggerService sharedInstance =
  FruitLoungeLoggerService._internalConstructor();

  FruitLoungeLoggerService._internalConstructor();

  factory FruitLoungeLoggerService() => sharedInstance;

  final Connectivity loungeConnectivity = Connectivity();

  void logInfo(Object message) => debugPrint('[I] $message');
  void logWarn(Object message) => debugPrint('[W] $message');
  void logError(Object message) => debugPrint('[E] $message');
}

class FruitLoungeNetworkService {
  final FruitLoungeLoggerService loungeLogger = FruitLoungeLoggerService();

  Future<bool> isOnline() async {
    final List<ConnectivityResult> results =
    await loungeLogger.loungeConnectivity.checkConnectivity();
    return results.isNotEmpty && !results.contains(ConnectivityResult.none);
  }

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
      loungeLogger.logError('postJson error: $error');
    }
  }
}

// ============================================================================
// Профиль устройства
// ============================================================================

class FruitLoungeDeviceProfile {
  String? loungeDeviceId;
  String? loungeSessionId = 'retrocar-session';
  String? loungePlatformName;
  String? loungeOsVersion;
  String? loungeAppVersion;
  String? loungeLanguageCode;
  String? loungeTimezoneName;
  bool loungePushEnabled = false;

  Future<void> initialize() async {
    final DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo androidInfo = await deviceInfoPlugin.androidInfo;
      loungeDeviceId = androidInfo.id;
      loungePlatformName = 'android';
      loungeOsVersion = androidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo iosInfo = await deviceInfoPlugin.iosInfo;
      loungeDeviceId = iosInfo.identifierForVendor;
      loungePlatformName = 'ios';
      loungeOsVersion = iosInfo.systemVersion;
    }

    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    loungeAppVersion = packageInfo.version;
    loungeLanguageCode = Platform.localeName.split('_').first;
    loungeTimezoneName = tz_zone.local.name;
    loungeSessionId = 'retrocar-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> toMap({String? fcmToken}) => <String, dynamic>{
    'fcm_token': fcmToken ?? 'missing_token',
    'device_id': loungeDeviceId ?? 'missing_id',
    'app_name': 'fruitlounge',
    'instance_id': loungeSessionId ?? 'missing_session',
    'platform': loungePlatformName ?? 'missing_system',
    'os_version': loungeOsVersion ?? 'missing_build',
    'app_version': loungeAppVersion ?? 'missing_app',
    'language': loungeLanguageCode ?? 'en',
    'timezone': loungeTimezoneName ?? 'UTC',
    'push_enabled': loungePushEnabled,
  };
}

// ============================================================================
// AppsFlyer Spy
// ============================================================================

class FruitLoungeAnalyticsSpyService {
  appsflyer_core.AppsFlyerOptions? loungeAppsFlyerOptions;
  appsflyer_core.AppsflyerSdk? loungeAppsFlyerSdk;

  String loungeAppsFlyerUid = '';
  String loungeAppsFlyerData = '';

  void startTracking({VoidCallback? onUpdate}) {
    final appsflyer_core.AppsFlyerOptions config =
    appsflyer_core.AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6756967643',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    loungeAppsFlyerOptions = config;
    loungeAppsFlyerSdk = appsflyer_core.AppsflyerSdk(config);

    loungeAppsFlyerSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    loungeAppsFlyerSdk?.startSDK(
      onSuccess: () =>
          FruitLoungeLoggerService().logInfo('RetroCarAnalyticsSpy started'),
      onError: (int code, String msg) =>
          FruitLoungeLoggerService().logError('RetroCarAnalyticsSpy error $code: $msg'),
    );

    loungeAppsFlyerSdk?.onInstallConversionData((dynamic value) {
      loungeAppsFlyerData = value.toString();
      onUpdate?.call();
    });

    loungeAppsFlyerSdk?.getAppsFlyerUID().then((dynamic value) {
      loungeAppsFlyerUid = value.toString();
      onUpdate?.call();
    });
  }
}

// ============================================================================
// Fruit Lounge Loader — анимация слов Fruit / Lounge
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
                  // Верхняя линия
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
                  // Текст FRUIT LOUNGE
                  ClipRect(
                    child: SizedBox(
                      width: fullWidth,
                      height: 60,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Левая часть "FRUIT"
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
                          // Правая часть "LOUNGE"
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
                  // Нижняя линия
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
// FCM фон
// ============================================================================

@pragma('vm:entry-point')
Future<void> fruitLoungeFcmBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  FruitLoungeLoggerService().logInfo('bg-fcm: ${message.messageId}');
  FruitLoungeLoggerService().logInfo('bg-data: ${message.data}');

  final dynamic link = message.data['uri'];
  if (link != null) {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        dressRetroCachedDeepKey,
        link.toString(),
      );
    } catch (e) {
      FruitLoungeLoggerService().logError('bg-fcm save deep failed: $e');
    }
  }
}

// ============================================================================
// FCM Bridge
// ============================================================================

class FruitLoungeFcmBridge {
  final FruitLoungeLoggerService loungeLogger = FruitLoungeLoggerService();
  String? loungeToken;
  final List<void Function(String)> loungeTokenWaiters =
  <void Function(String)>[];

  String? get loungeFcmToken => loungeToken;

  FruitLoungeFcmBridge() {
    const MethodChannel('com.example.fcm/token')
        .setMethodCallHandler((MethodCall call) async {
      if (call.method == 'setToken') {
        final String tokenString = call.arguments as String;
        if (tokenString.isNotEmpty) {
          setToken(tokenString);
        }
      }
    });

    restoreToken();
  }

  Future<void> restoreToken() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? cachedToken = prefs.getString(dressRetroCachedFcmKey);
      if (cachedToken != null && cachedToken.isNotEmpty) {
        setToken(cachedToken, notify: false);
      }
    } catch (_) {}
  }

  Future<void> persistToken(String newToken) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(dressRetroCachedFcmKey, newToken);
    } catch (_) {}
  }

  void setToken(
      String newToken, {
        bool notify = true,
      }) {
    loungeToken = newToken;
    persistToken(newToken);
    if (notify) {
      for (final void Function(String) callback
      in List<void Function(String)>.from(loungeTokenWaiters)) {
        try {
          callback(newToken);
        } catch (error) {
          loungeLogger.logWarn('fcm waiter error: $error');
        }
      }
      loungeTokenWaiters.clear();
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

      if ((loungeToken ?? '').isNotEmpty) {
        onToken(loungeToken!);
        return;
      }

      loungeTokenWaiters.add(onToken);
    } catch (error) {
      loungeLogger.logError('waitToken error: $error');
    }
  }
}

// ============================================================================
// Splash / Hall
// ============================================================================

class FruitLoungeHall extends StatefulWidget {
  const FruitLoungeHall({Key? key}) : super(key: key);

  @override
  State<FruitLoungeHall> createState() => _FruitLoungeHallState();
}

class _FruitLoungeHallState extends State<FruitLoungeHall> {
  final FruitLoungeFcmBridge fcmBridgeInstance = FruitLoungeFcmBridge();
  bool hasNavigatedOnce = false;
  Timer? fallbackTimer;

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));

    // Ждём токен через мост
    fcmBridgeInstance.waitForToken((String token) {
      goToHarbor(token);
    });

    // Фоллбек, если токен долго не приходит
    fallbackTimer = Timer(
      const Duration(seconds: 8),
          () => goToHarbor(''),
    );
  }

  void goToHarbor(String signal) {
    if (hasNavigatedOnce) return;
    hasNavigatedOnce = true;
    fallbackTimer?.cancel();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<Widget>(
        builder: (BuildContext context) =>
            FruitLoungeHarbor(loungeSignal: signal),
      ),
    );
  }

  @override
  void dispose() {
    fallbackTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Чистый чёрный экран + FruitLoungeLoader по центру
    return Scaffold(
      backgroundColor: Colors.black,
      body: const SafeArea(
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

class FruitLoungeBosunViewModel {
  final FruitLoungeDeviceProfile deviceProfileInstance;
  final FruitLoungeAnalyticsSpyService analyticsSpyInstance;

  FruitLoungeBosunViewModel({
    required this.deviceProfileInstance,
    required this.analyticsSpyInstance,
  });

  Map<String, dynamic> deviceMap(String? fcmToken) =>
      deviceProfileInstance.toMap(fcmToken: fcmToken);

  Map<String, dynamic> appsFlyerPayload(
      String? token, {
        String? deepLink,
      }) =>
      <String, dynamic>{
        'content': <String, dynamic>{
          'af_data': analyticsSpyInstance.loungeAppsFlyerData,
          'af_id': analyticsSpyInstance.loungeAppsFlyerUid,
          'fb_app_name': 'bannn',
          'app_name': 'bannn',
          'deep': deepLink,
          'bundle_identifier': 'com.edfoe.swedbona',
          'app_version': '1.0.0',
          'apple_id': '6758657360',
          'fcm_token': token ?? 'no_token',
          'device_id': deviceProfileInstance.loungeDeviceId ?? 'no_device',
          'instance_id': deviceProfileInstance.loungeSessionId ?? 'no_instance',
          'platform': deviceProfileInstance.loungePlatformName ?? 'no_type',
          'os_version': deviceProfileInstance.loungeOsVersion ?? 'no_os',
          'app_version': deviceProfileInstance.loungeAppVersion ?? 'no_app',
          'language': deviceProfileInstance.loungeLanguageCode ?? 'en',
          'timezone': deviceProfileInstance.loungeTimezoneName ?? 'UTC',
          'push_enabled': deviceProfileInstance.loungePushEnabled,
          'useruid': analyticsSpyInstance.loungeAppsFlyerUid,
        },
      };
}

class FruitLoungeCourierService {
  final FruitLoungeBosunViewModel bosun;
  final InAppWebViewController? Function() getWebViewController;

  FruitLoungeCourierService({
    required this.bosun,
    required this.getWebViewController,
  });

  Future<void> putDeviceToLocalStorage(String? token) async {
    final InAppWebViewController? controller = getWebViewController();
    if (controller == null) return;

    final Map<String, dynamic> map = bosun.deviceMap(token);
    await controller.evaluateJavascript(
      source:
      "localStorage.setItem('app_data', JSON.stringify(${jsonEncode(map)}));",
    );
  }

  Future<void> sendRawToPage(
      String? token, {
        String? deepLink,
      }) async {
    final InAppWebViewController? controller = getWebViewController();
    if (controller == null) return;

    final Map<String, dynamic> payload =
    bosun.appsFlyerPayload(token, deepLink: deepLink);
    final String jsonString = jsonEncode(payload);

    FruitLoungeLoggerService().logInfo('SendRawData: $jsonString');

    await controller.evaluateJavascript(
      source: 'sendRawData(${jsonEncode(jsonString)});',
    );
  }
}

// ============================================================================
// Статистика / переходы
// ============================================================================

Future<String> fruitLoungeResolveFinalUrl(
    String startUrl, {
      int maxHops = 10,
    }) async {
  final HttpClient httpClient = HttpClient();

  try {
    Uri currentUri = Uri.parse(startUrl);

    for (int index = 0; index < maxHops; index++) {
      final HttpClientRequest request = await httpClient.getUrl(currentUri);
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
    debugPrint('goldenLuxuryResolveFinalUrl error: $error');
    return startUrl;
  } finally {
    httpClient.close(force: true);
  }
}

Future<void> fruitLoungePostStat({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageLoadTs,
}) async {
  try {
    final String resolvedUrl = await fruitLoungeResolveFinalUrl(url);

    final Map<String, dynamic> payload = <String, dynamic>{
      'event': event,
      'timestart': timeStart,
      'timefinsh': timeFinish,
      'url': resolvedUrl,
      'appleID': '6758657360',
      'open_count': '$appSid/$timeStart',
    };

    debugPrint('goldenLuxuryStat $payload');

    final http.Response response = await http.post(
      Uri.parse('$dressRetroStatEndpoint/$appSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );

    debugPrint(
        'goldenLuxuryStat resp=${response.statusCode} body=${response.body}');
  } catch (error) {
    debugPrint('goldenLuxuryPostStat error: $error');
  }
}

// ============================================================================
// Утилиты для банковских ссылок
// ============================================================================

bool fruitLoungeIsBankScheme(Uri uri) {
  final String scheme = uri.scheme.toLowerCase();
  return kBankSchemes.contains(scheme);
}

bool fruitLoungeIsBankDomain(Uri uri) {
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

Future<bool> fruitLoungeOpenBank(Uri uri) async {
  try {
    if (fruitLoungeIsBankScheme(uri)) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return ok;
    }

    if ((uri.scheme == 'http' || uri.scheme == 'https') &&
        fruitLoungeIsBankDomain(uri)) {
      final bool ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return ok;
    }
  } catch (e) {
    debugPrint('fruitLoungeOpenBank error: $e; url=$uri');
  }
  return false;
}

// ============================================================================
// Главный WebView — Harbor
// ============================================================================

class FruitLoungeHarbor extends StatefulWidget {
  final String? loungeSignal;

  const FruitLoungeHarbor({super.key, required this.loungeSignal});

  @override
  State<FruitLoungeHarbor> createState() => _FruitLoungeHarborState();
}

class _FruitLoungeHarborState extends State<FruitLoungeHarbor>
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

  FruitLoungeCourierService? courier;
  FruitLoungeBosunViewModel? bosunInstance;

  String currentUrl = '';
  int startLoadTimestamp = 0;

  final FruitLoungeDeviceProfile deviceProfileInstance =
  FruitLoungeDeviceProfile();
  final FruitLoungeAnalyticsSpyService analyticsSpyInstance =
  FruitLoungeAnalyticsSpyService();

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
  String? localFcmToken;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    firstPageTimestamp = DateTime.now().millisecondsSinceEpoch;

    // Скрываем крышку через 2 секунды
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          coverVisible = false;
        });
      }
    });

    // Включаем вуаль через 7 секунд
    Future<void>.delayed(const Duration(seconds: 7), () {
      if (!mounted) return;
      setState(() {
        veilVisible = true;
      });
    });

    bootHarbor();
    _initLocalFcmToken();
  }

  Future<void> _initLocalFcmToken() async {
    try {
      final String? t = await FirebaseMessaging.instance.getToken();
      if (mounted) {
        setState(() {
          localFcmToken = t;
        });
      }
    } catch (e) {
      FruitLoungeLoggerService().logError('getToken error: $e');
    }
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
    if (loadedOnceSent) {
      debugPrint('Loaded already sent, skip');
      return;
    }

    final int now = DateTime.now().millisecondsSinceEpoch;

    await fruitLoungePostStat(
      event: 'Loaded',
      timeStart: timestart,
      timeFinish: now,
      url: url,
      appSid: analyticsSpyInstance.loungeAppsFlyerUid,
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

    Future<void>.delayed(const Duration(seconds: 6), () async {
      await pushDeviceInfo();
      await pushAppsFlyerData();
    });
  }

  void wireFcmHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final dynamic link = message.data['uri'];
      if (link != null) {
        final String uri = link.toString();
        deepLinkFromPush = uri;
        await saveCachedDeep(uri);
        navigateToUri(uri);
      } else {
        resetHomeAfterDelay();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      final dynamic link = message.data['uri'];
      if (link != null) {
        final String uri = link.toString();
        deepLinkFromPush = uri;
        await saveCachedDeep(uri);
        navigateToUri(uri);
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
        if (payload['uri'] != null &&
            !payload['uri'].toString().contains('Нет URI')) {
          final String uri = payload['uri'].toString();
          deepLinkFromPush = uri;
          await saveCachedDeep(uri);

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<Widget>(
              builder: (BuildContext context) => FruitLoungeTableView(uri),
            ),
                (Route<dynamic> route) => false,
          );
        }
      }
    });
  }

  Future<void> prepareDeviceProfile() async {
    try {
      await deviceProfileInstance.initialize();

      final FirebaseMessaging messaging = FirebaseMessaging.instance;
      final NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      deviceProfileInstance.loungePushEnabled =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;

      await loadLoadedFlag();
      await loadCachedDeep();

      bosunInstance = FruitLoungeBosunViewModel(
        deviceProfileInstance: deviceProfileInstance,
        analyticsSpyInstance: analyticsSpyInstance,
      );

      courier = FruitLoungeCourierService(
        bosun: bosunInstance!,
        getWebViewController: () => webViewController,
      );
    } catch (error) {
      FruitLoungeLoggerService().logError('prepareDeviceProfile fail: $error');
    }
  }

  void navigateToUri(String link) async {
    try {
      await webViewController?.loadUrl(
        urlRequest: URLRequest(url: WebUri(link)),
      );
    } catch (error) {
      FruitLoungeLoggerService().logError('navigate error: $error');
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

  String? _resolveTokenForShip() {
    if (widget.loungeSignal != null && widget.loungeSignal!.isNotEmpty) {
      return widget.loungeSignal;
    }
    if ((localFcmToken ?? '').isNotEmpty) {
      return localFcmToken;
    }
    return null;
  }

  Future<void> pushDeviceInfo() async {
    final String? token = _resolveTokenForShip();

    FruitLoungeLoggerService().logInfo('TOKEN ship $token');
    try {
      await courier?.putDeviceToLocalStorage(
        token,
      );
    } catch (error) {
      FruitLoungeLoggerService().logError('pushDeviceInfo error: $error');
    }
  }

  Future<void> pushAppsFlyerData() async {
    final String? token = _resolveTokenForShip();

    try {
      await courier?.sendRawToPage(
        token,
        deepLink: deepLinkFromPush,
      );
    } catch (error) {
      FruitLoungeLoggerService().logError('pushAppsFlyerData error: $error');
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
              FruitLoungeHarbor(loungeSignal: widget.loungeSignal),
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
    final Map<String, String> queryParams =
    parts.length > 1 ? Uri.splitQueryString(parts[1]) : <String, String>{};

    return Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );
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
      debugPrint('openInAppBrowser error: $error; url=$uri');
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
      debugPrint('openExternal error: $error; url=$uri');
      return false;
    }
  }

  void handleServerSavedata(String savedata) {
    debugPrint('onServerResponse savedata: $savedata');


  }

  /// Трекинговые ссылки Adobe, ведущие дальше в App Store
  bool _isAdobeRedirect(Uri uri) {
    final host = uri.host.toLowerCase();
    // пример: http://c00.adobe.com/...
    return host == 'c00.adobe.com';
  }

  @override
  Widget build(BuildContext context) {
    bindNotificationTap();

    Widget content = Column(
      children: [
        Expanded(
          child: Stack(
            children: <Widget>[
              if (coverVisible)
                const Center(child: FruitLoungeLoader())
              else
                Container(
                  color: Colors.black,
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
                            (InAppWebViewController controller) {
                          webViewController = controller;

                          bosunInstance ??= FruitLoungeBosunViewModel(
                            deviceProfileInstance: deviceProfileInstance,
                            analyticsSpyInstance: analyticsSpyInstance,
                          );

                          courier ??= FruitLoungeCourierService(
                            bosun: bosunInstance!,
                            getWebViewController: () => webViewController,
                          );

                          controller.addJavaScriptHandler(
                            handlerName: 'onServerResponse',
                            callback: (List<dynamic> args) {
                              debugPrint('onServerResponse raw args: $args');

                              if (args.isEmpty) return null;

                              try {
                                if (args[0] is Map) {
                                  final dynamic raw =
                                  (args[0] as Map)['savedata'];

                                  debugPrint("saveDATA ${raw.toString()}");
                                  handleServerSavedata(
                                      raw?.toString() ?? '');
                                } else if (args[0] is String) {
                                  handleServerSavedata(args[0] as String);
                                } else if (args[0] is bool) {
                                  handleServerSavedata(
                                      (args[0] as bool).toString());
                                }
                              } catch (e, st) {
                                debugPrint(
                                    'onServerResponse error: $e\n$st');
                              }

                              return null;
                            },
                          );
                        },
                        onLoadStart: (
                            InAppWebViewController controller,
                            Uri? uri,
                            ) async {
                          setState(() {
                            startLoadTimestamp =
                                DateTime.now().millisecondsSinceEpoch;
                          });

                          final Uri? viewUri = uri;
                          if (viewUri != null) {
                            if (isBareEmail(viewUri)) {
                              try {
                                await controller.stopLoading();
                              } catch (_) {}
                              final Uri mailto = toMailto(viewUri);
                              await openMailWeb(mailto);
                              return;
                            }

                            final String scheme =
                            viewUri.scheme.toLowerCase();

                            if (fruitLoungeIsBankScheme(viewUri)) {
                              try {
                                await controller.stopLoading();
                              } catch (_) {}
                              await fruitLoungeOpenBank(viewUri);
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

                          await fruitLoungePostStat(
                            event: event,
                            timeStart: now,
                            timeFinish: now,
                            url: uri?.toString() ?? '',
                            appSid: analyticsSpyInstance.loungeAppsFlyerUid,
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

                          await fruitLoungePostStat(
                            event: event,
                            timeStart: now,
                            timeFinish: now,
                            url: request.url?.toString() ?? '',
                            appSid: analyticsSpyInstance.loungeAppsFlyerUid,
                            firstPageLoadTs: firstPageTimestamp,
                          );
                        },
                        onLoadStop: (
                            InAppWebViewController controller,
                            Uri? uri,
                            ) async {
                          await pushDeviceInfo();
                          await pushAppsFlyerData();

                          setState(() {
                            currentUrl = uri.toString();
                          });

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
                        shouldOverrideUrlLoading: (
                            InAppWebViewController controller,
                            NavigationAction action,
                            ) async {
                          final Uri? uri = action.request.url;
                          if (uri == null) {
                            return NavigationActionPolicy.ALLOW;
                          }

                          if (isBareEmail(uri)) {
                            final Uri mailto = toMailto(uri);
                            await openMailWeb(mailto);
                            return NavigationActionPolicy.CANCEL;
                          }

                          final String scheme = uri.scheme.toLowerCase();

                          if (fruitLoungeIsBankScheme(uri)) {
                            await fruitLoungeOpenBank(uri);
                            return NavigationActionPolicy.CANCEL;
                          }

                          if ((scheme == 'http' || scheme == 'https') &&
                              fruitLoungeIsBankDomain(uri)) {
                            await fruitLoungeOpenBank(uri);

                            // Трекинг Adobe (c00.adobe.com) → показываем свой экран
                            if (_isAdobeRedirect(uri)) {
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

                          if (scheme == 'mailto') {
                            await openMailWeb(uri);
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
                            final Uri webUri = httpizePlatformUri(uri);
                            await openExternal(webUri);
                            return NavigationActionPolicy.CANCEL;
                          }

                          if (scheme != 'http' && scheme != 'https') {
                            return NavigationActionPolicy.CANCEL;
                          }

                          return NavigationActionPolicy.ALLOW;
                        },
                        onCreateWindow: (
                            InAppWebViewController controller,
                            CreateWindowAction request,
                            ) async {
                          final Uri? uri = request.request.url;
                          if (uri == null) {
                            return false;
                          }

                          if (fruitLoungeIsBankScheme(uri) ||
                              ((uri.scheme == 'http' ||
                                  uri.scheme == 'https') &&
                                  fruitLoungeIsBankDomain(uri))) {
                            await fruitLoungeOpenBank(uri);
                            return false;
                          }

                          if (isBareEmail(uri)) {
                            final Uri mailto = toMailto(uri);
                            await openMailWeb(mailto);
                            return false;
                          }

                          final String scheme = uri.scheme.toLowerCase();

                          if (scheme == 'mailto') {
                            await openMailWeb(uri);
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
                            final Uri webUri = httpizePlatformUri(uri);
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
                        onDownloadStartRequest: (
                            InAppWebViewController controller,
                            DownloadStartRequest req,
                            ) async {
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
          ),
        ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.expand(
          child: ColoredBox(
            color: Colors.black,
            child: content,
          ),
        ),
      ),
    );
  }
}

// ---------------------- Экран для c00.adobe.com ----------------------

class AdobeRedirectScreen extends StatelessWidget {
  final Uri uri;

  const AdobeRedirectScreen({super.key, required this.uri});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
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
  FirebaseMessaging.onBackgroundMessage(fruitLoungeFcmBackgroundHandler);

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  tz_data.initializeTimeZones();

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: FruitLoungeHall(),
    ),
  );
}