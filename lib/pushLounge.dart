import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:appsflyer_sdk/appsflyer_sdk.dart'
    show AppsFlyerOptions, AppsflyerSdk;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, SystemUiOverlayStyle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// Если эти классы есть в main.dart – оставь импорт.
import 'main.dart' show MafiaHarbor, CaptainHarbor, BillHarbor;

// ============================================================================
// FruitLounge инфраструктура и паттерны
// ============================================================================

class FruitLoungeLogger {
  const FruitLoungeLogger();

  void fruitLoungeLogInfo(Object message) =>
      debugPrint('[FruitLoungeLogger] $message');
  void fruitLoungeLogWarn(Object message) =>
      debugPrint('[FruitLoungeLogger/WARN] $message');
  void fruitLoungeLogError(Object message) =>
      debugPrint('[FruitLoungeLogger/ERR] $message');
}

class FruitLoungeVault {
  static final FruitLoungeVault fruitLoungeInstance =
  FruitLoungeVault._fruitLoungeInternal();
  FruitLoungeVault._fruitLoungeInternal();
  factory FruitLoungeVault() => fruitLoungeInstance;

  final FruitLoungeLogger fruitLoungeLogger = const FruitLoungeLogger();
}

// ============================================================================
// Константы (статистика/кеш)
// ============================================================================

const String fruitLoungeLoadedOnceKey = 'wheel_loaded_once';
const String fruitLoungeStatEndpoint =
    'https://getgame.portalroullete.bar/stat';
const String fruitLoungeCachedFcmKey = 'wheel_cached_fcm';

// ============================================================================
// Утилиты: FruitLoungeKit
// ============================================================================

class FruitLoungeKit {
  static bool fruitLoungeLooksLikeBareMail(Uri uri) {
    final String fruitLoungeScheme = uri.scheme;
    if (fruitLoungeScheme.isNotEmpty) return false;
    final String fruitLoungeRaw = uri.toString();
    return fruitLoungeRaw.contains('@') && !fruitLoungeRaw.contains(' ');
  }

  static Uri fruitLoungeToMailto(Uri uri) {
    final String fruitLoungeFull = uri.toString();
    final List<String> fruitLoungeBits = fruitLoungeFull.split('?');
    final String fruitLoungeWho = fruitLoungeBits.first;
    final Map<String, String> fruitLoungeQuery =
    fruitLoungeBits.length > 1
        ? Uri.splitQueryString(fruitLoungeBits[1])
        : <String, String>{};
    return Uri(
      scheme: 'mailto',
      path: fruitLoungeWho,
      queryParameters:
      fruitLoungeQuery.isEmpty ? null : fruitLoungeQuery,
    );
  }

  static Uri fruitLoungeGmailize(Uri fruitLoungeMailUri) {
    final Map<String, String> fruitLoungeQp =
        fruitLoungeMailUri.queryParameters;
    final Map<String, String> fruitLoungeParams = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (fruitLoungeMailUri.path.isNotEmpty)
        'to': fruitLoungeMailUri.path,
      if ((fruitLoungeQp['subject'] ?? '').isNotEmpty)
        'su': fruitLoungeQp['subject']!,
      if ((fruitLoungeQp['body'] ?? '').isNotEmpty)
        'body': fruitLoungeQp['body']!,
      if ((fruitLoungeQp['cc'] ?? '').isNotEmpty)
        'cc': fruitLoungeQp['cc']!,
      if ((fruitLoungeQp['bcc'] ?? '').isNotEmpty)
        'bcc': fruitLoungeQp['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', fruitLoungeParams);
  }

  static String fruitLoungeDigitsOnly(String fruitLoungeSource) =>
      fruitLoungeSource.replaceAll(RegExp(r'[^0-9+]'), '');
}

// ============================================================================
// Сервис открытия ссылок: FruitLoungeLinker
// ============================================================================

class FruitLoungeLinker {
  static Future<bool> fruitLoungeOpen(Uri fruitLoungeUri) async {
    try {
      if (await launchUrl(
        fruitLoungeUri,
        mode: LaunchMode.inAppBrowserView,
      )) {
        return true;
      }
      return await launchUrl(
        fruitLoungeUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (fruitLoungeError) {
      debugPrint('FruitLoungeLinker error: $fruitLoungeError; url=$fruitLoungeUri');
      try {
        return await launchUrl(
          fruitLoungeUri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }
}

// ============================================================================
// FCM Background Handler
// ============================================================================

@pragma('vm:entry-point')
Future<void> fruitLoungeFcmBackgroundHandler(
    RemoteMessage fruitLoungeMessage) async {
  debugPrint("FruitLounge ID: ${fruitLoungeMessage.messageId}");
  debugPrint("FruitLounge Data: ${fruitLoungeMessage.data}");
}

// ============================================================================
// FruitLoungeDeviceProfile: информация об устройстве
// ============================================================================

class FruitLoungeDeviceProfile {
  String? fruitLoungeDeviceId;
  String? fruitLoungeSessionId = 'wheel-one-off';
  String? fruitLoungePlatformKind;
  String? fruitLoungeOsBuild;
  String? fruitLoungeAppVersion;
  String? fruitLoungeLocaleCode;
  String? fruitLoungeTimezoneName;
  bool fruitLoungePushEnabled = true;

  Future<void> fruitLoungeInitialize() async {
    final DeviceInfoPlugin fruitLoungeInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo fruitLoungeAndroidInfo =
      await fruitLoungeInfoPlugin.androidInfo;
      fruitLoungeDeviceId = fruitLoungeAndroidInfo.id;
      fruitLoungePlatformKind = 'android';
      fruitLoungeOsBuild = fruitLoungeAndroidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo fruitLoungeIosInfo =
      await fruitLoungeInfoPlugin.iosInfo;
      fruitLoungeDeviceId = fruitLoungeIosInfo.identifierForVendor;
      fruitLoungePlatformKind = 'ios';
      fruitLoungeOsBuild = fruitLoungeIosInfo.systemVersion;
    }

    final PackageInfo fruitLoungePackageInfo =
    await PackageInfo.fromPlatform();
    fruitLoungeAppVersion = fruitLoungePackageInfo.version;
    fruitLoungeLocaleCode = Platform.localeName.split('_').first;
    fruitLoungeTimezoneName = timezone.local.name;
    fruitLoungeSessionId =
    'wheel-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> fruitLoungeAsMap({String? fcmToken}) => {
    'fcm_token': fcmToken ?? 'missing_token',
    'device_id': fruitLoungeDeviceId ?? 'missing_id',
    'app_name': 'joiler',
    'instance_id': fruitLoungeSessionId ?? 'missing_session',
    'platform': fruitLoungePlatformKind ?? 'missing_system',
    'os_version': fruitLoungeOsBuild ?? 'missing_build',
    'app_version': fruitLoungeAppVersion ?? 'missing_app',
    'language': fruitLoungeLocaleCode ?? 'en',
    'timezone': fruitLoungeTimezoneName ?? 'UTC',
    'push_enabled': fruitLoungePushEnabled,
  };
}

// ============================================================================
// AppsFlyer шпион: FruitLoungeSpy
// ============================================================================

class FruitLoungeSpy {
  AppsFlyerOptions? fruitLoungeOptions;
  AppsflyerSdk? fruitLoungeSdk;

  String fruitLoungeAppsFlyerUid = '';
  String fruitLoungeAppsFlyerData = '';

  void fruitLoungeStart({VoidCallback? onUpdate}) {
    final AppsFlyerOptions fruitLoungeOpts = AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6756072063',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    fruitLoungeOptions = fruitLoungeOpts;
    fruitLoungeSdk = AppsflyerSdk(fruitLoungeOpts);

    fruitLoungeSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    fruitLoungeSdk?.startSDK(
      onSuccess: () => FruitLoungeVault()
          .fruitLoungeLogger
          .fruitLoungeLogInfo('FruitLoungeSpy started'),
      onError: (fruitLoungeCode, fruitLoungeMsg) => FruitLoungeVault()
          .fruitLoungeLogger
          .fruitLoungeLogError(
          'FruitLoungeSpy error $fruitLoungeCode: $fruitLoungeMsg'),
    );

    fruitLoungeSdk?.onInstallConversionData((fruitLoungeValue) {
      fruitLoungeAppsFlyerData = fruitLoungeValue.toString();
      onUpdate?.call();
    });

    fruitLoungeSdk?.getAppsFlyerUID().then((fruitLoungeValue) {
      fruitLoungeAppsFlyerUid = fruitLoungeValue.toString();
      onUpdate?.call();
    });
  }
}

// ============================================================================
// Мост для FCM токена: FruitLoungeFcmBridge
// ============================================================================

class FruitLoungeFcmBridge {
  final FruitLoungeLogger fruitLoungeLog = const FruitLoungeLogger();
  String? fruitLoungeToken;
  final List<void Function(String)> fruitLoungeWaiters =
  <void Function(String)>[];

  String? get fruitLoungeFcmToken => fruitLoungeToken;

  FruitLoungeFcmBridge() {
    const MethodChannel('com.example.fcm/token')
        .setMethodCallHandler((MethodCall fruitLoungeCall) async {
      if (fruitLoungeCall.method == 'setToken') {
        final String fruitLoungeTokenString =
        fruitLoungeCall.arguments as String;
        if (fruitLoungeTokenString.isNotEmpty) {
          fruitLoungeSetToken(fruitLoungeTokenString);
        }
      }
    });

    fruitLoungeRestoreToken();
  }

  Future<void> fruitLoungeRestoreToken() async {
    try {
      final SharedPreferences fruitLoungePrefs =
      await SharedPreferences.getInstance();
      final String? fruitLoungeCached =
      fruitLoungePrefs.getString(fruitLoungeCachedFcmKey);
      if (fruitLoungeCached != null && fruitLoungeCached.isNotEmpty) {
        fruitLoungeSetToken(fruitLoungeCached, notify: false);
      }
    } catch (_) {}
  }

  Future<void> fruitLoungePersistToken(String fruitLoungeNewToken) async {
    try {
      final SharedPreferences fruitLoungePrefs =
      await SharedPreferences.getInstance();
      await fruitLoungePrefs.setString(
          fruitLoungeCachedFcmKey, fruitLoungeNewToken);
    } catch (_) {}
  }

  void fruitLoungeSetToken(
      String fruitLoungeNewToken, {
        bool notify = true,
      }) {
    fruitLoungeToken = fruitLoungeNewToken;
    fruitLoungePersistToken(fruitLoungeNewToken);
    if (notify) {
      for (final void Function(String) fruitLoungeCallback
      in List<void Function(String)>.from(fruitLoungeWaiters)) {
        try {
          fruitLoungeCallback(fruitLoungeNewToken);
        } catch (fruitLoungeErr) {
          fruitLoungeLog
              .fruitLoungeLogWarn('fcm waiter error: $fruitLoungeErr');
        }
      }
      fruitLoungeWaiters.clear();
    }
  }

  Future<void> fruitLoungeWaitForToken(
      Function(String fruitLoungeTokenValue) fruitLoungeOnToken,
      ) async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if ((fruitLoungeToken ?? '').isNotEmpty) {
        fruitLoungeOnToken(fruitLoungeToken!);
        return;
      }

      fruitLoungeWaiters.add(fruitLoungeOnToken);
    } catch (fruitLoungeErr) {
      fruitLoungeLog
          .fruitLoungeLogError('wheelWaitToken error: $fruitLoungeErr');
    }
  }
}

// ============================================================================
// FruitLounge Loader: слова FRUIT / LOUNGE выезжают слева/справа
// ============================================================================

class FruitLoungeLoader extends StatefulWidget {
  const FruitLoungeLoader({Key? key}) : super(key: key);

  @override
  State<FruitLoungeLoader> createState() => _FruitLoungeLoaderState();
}

class _FruitLoungeLoaderState extends State<FruitLoungeLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController fruitLoungeController;
  late Animation<double> fruitLoungeLeftWordAnim;
  late Animation<double> fruitLoungeRightWordAnim;
  late Animation<double> fruitLoungeOpacityAnim;
  late Animation<double> fruitLoungeTopBarAnim;
  late Animation<double> fruitLoungeBottomBarAnim;

  @override
  void initState() {
    super.initState();

    fruitLoungeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    fruitLoungeLeftWordAnim = CurvedAnimation(
      parent: fruitLoungeController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );

    fruitLoungeRightWordAnim = CurvedAnimation(
      parent: fruitLoungeController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );

    fruitLoungeOpacityAnim = CurvedAnimation(
      parent: fruitLoungeController,
      curve: const Interval(0.2, 1.0, curve: Curves.easeIn),
    );

    fruitLoungeTopBarAnim = CurvedAnimation(
      parent: fruitLoungeController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );

    fruitLoungeBottomBarAnim = CurvedAnimation(
      parent: fruitLoungeController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    fruitLoungeController.dispose();
    super.dispose();
  }

  Color get fruitLoungeAccentColor => const Color(0xFF7EB6FF);

  @override
  Widget build(BuildContext context) {
    final double fruitLoungeWidth =
    MediaQuery.of(context).size.width.clamp(0, 360);

    final double fruitLoungeLineWidth = fruitLoungeWidth * 0.8;

    return SizedBox(
      width: fruitLoungeWidth,
      height: 120,
      child: AnimatedBuilder(
        animation: fruitLoungeController,
        builder: (BuildContext context, _) {
          final double fruitLoungeLeftOffset =
              (1 - fruitLoungeLeftWordAnim.value) *
                  (fruitLoungeWidth / 2);
          final double fruitLoungeRightOffset =
              (1 - fruitLoungeRightWordAnim.value) *
                  (fruitLoungeWidth / 2);

          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Верхняя линия
              SizedBox(
                width: fruitLoungeLineWidth,
                height: 8,
                child: Align(
                  alignment: Alignment.center,
                  child: FractionallySizedBox(
                    widthFactor: fruitLoungeTopBarAnim.value,
                    child: Container(
                      height: 2,
                      color: fruitLoungeAccentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              // Текст FRUIT / LOUNGE
              ClipRect(
                child: SizedBox(
                  width: fruitLoungeWidth,
                  height: 60,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // FRUIT слева
                      Transform.translate(
                        offset: Offset(-fruitLoungeLeftOffset, 0),
                        child: Opacity(
                          opacity: fruitLoungeOpacityAnim.value,
                          child: Text(
                            'FRUIT',
                            style: TextStyle(
                              color: fruitLoungeAccentColor,
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 4,
                            ),
                          ),
                        ),
                      ),
                      // LOUNGE справа
                      Transform.translate(
                        offset: Offset(fruitLoungeRightOffset, 0),
                        child: Opacity(
                          opacity: fruitLoungeOpacityAnim.value,
                          child: Text(
                            'LOUNGE',
                            style: TextStyle(
                              color: fruitLoungeAccentColor,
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
                width: fruitLoungeLineWidth,
                height: 8,
                child: Align(
                  alignment: Alignment.center,
                  child: FractionallySizedBox(
                    widthFactor: fruitLoungeBottomBarAnim.value,
                    child: Container(
                      height: 2,
                      color: fruitLoungeAccentColor,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================================
// Статистика
// ============================================================================

Future<String> fruitLoungeFinalUrl(
    String fruitLoungeStartUrl, {
      int maxHops = 10,
    }) async {
  final HttpClient fruitLoungeClient = HttpClient();

  try {
    Uri fruitLoungeCurrentUri = Uri.parse(fruitLoungeStartUrl);

    for (int fruitLoungeI = 0; fruitLoungeI < maxHops; fruitLoungeI++) {
      final HttpClientRequest fruitLoungeRequest =
      await fruitLoungeClient.getUrl(fruitLoungeCurrentUri);
      fruitLoungeRequest.followRedirects = false;
      final HttpClientResponse fruitLoungeResponse =
      await fruitLoungeRequest.close();

      if (fruitLoungeResponse.isRedirect) {
        final String? fruitLoungeLoc =
        fruitLoungeResponse.headers.value(HttpHeaders.locationHeader);
        if (fruitLoungeLoc == null || fruitLoungeLoc.isEmpty) break;

        final Uri fruitLoungeNextUri = Uri.parse(fruitLoungeLoc);
        fruitLoungeCurrentUri = fruitLoungeNextUri.hasScheme
            ? fruitLoungeNextUri
            : fruitLoungeCurrentUri.resolveUri(fruitLoungeNextUri);
        continue;
      }

      return fruitLoungeCurrentUri.toString();
    }

    return fruitLoungeCurrentUri.toString();
  } catch (fruitLoungeError) {
    debugPrint('fruitLoungeFinalUrl error: $fruitLoungeError');
    return fruitLoungeStartUrl;
  } finally {
    fruitLoungeClient.close(force: true);
  }
}

Future<void> fruitLoungePostStat({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageTs,
}) async {
  try {
    final String fruitLoungeResolvedUrl =
    await fruitLoungeFinalUrl(url);
    final Map<String, dynamic> fruitLoungePayload =
    <String, dynamic>{
      'event': event,
      'timestart': timeStart,
      'timefinsh': timeFinish,
      'url': fruitLoungeResolvedUrl,
      'appleID': '6755681349',
      'open_count': '$appSid/$timeStart',
    };

    debugPrint('fruitLoungeStat $fruitLoungePayload');

    final http.Response fruitLoungeResp = await http.post(
      Uri.parse('$fruitLoungeStatEndpoint/$appSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(fruitLoungePayload),
    );

    debugPrint(
        'fruitLoungeStat resp=${fruitLoungeResp.statusCode} body=${fruitLoungeResp.body}');
  } catch (fruitLoungeError) {
    debugPrint('fruitLoungePostStat error: $fruitLoungeError');
  }
}

// ============================================================================
// WebView-экран: FruitLoungeTableView
// ============================================================================

class FruitLoungeTableView extends StatefulWidget
    with WidgetsBindingObserver {
  String fruitLoungeStartingUrl;
  FruitLoungeTableView(this.fruitLoungeStartingUrl, {super.key});

  @override
  State<FruitLoungeTableView> createState() =>
      _FruitLoungeTableViewState(fruitLoungeStartingUrl);
}

class _FruitLoungeTableViewState extends State<FruitLoungeTableView>
    with WidgetsBindingObserver {
  _FruitLoungeTableViewState(this.fruitLoungeCurrentUrl);

  final FruitLoungeVault fruitLoungeVault = FruitLoungeVault();

  late InAppWebViewController fruitLoungeWebViewController;
  String? fruitLoungePushToken;
  final FruitLoungeDeviceProfile fruitLoungeDeviceProfile =
  FruitLoungeDeviceProfile();
  final FruitLoungeSpy fruitLoungeSpy = FruitLoungeSpy();

  bool fruitLoungeOverlayBusy = false;
  String fruitLoungeCurrentUrl;
  DateTime? fruitLoungeLastPausedAt;

  bool fruitLoungeLoadedOnceSent = false;
  int? fruitLoungeFirstPageTimestamp;
  int fruitLoungeStartLoadTimestamp = 0;

  final Set<String> fruitLoungeExternalHosts = <String>{
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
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

  final Set<String> fruitLoungeExternalSchemes = <String>{
    'tg',
    'telegram',
    'whatsapp',
    'bnl',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
  };

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    FirebaseMessaging.onBackgroundMessage(
        fruitLoungeFcmBackgroundHandler);

    fruitLoungeFirstPageTimestamp =
        DateTime.now().millisecondsSinceEpoch;

    fruitLoungeInitPushAndGetToken();
    fruitLoungeDeviceProfile.fruitLoungeInitialize();
    fruitLoungeWireForegroundPushHandlers();
    fruitLoungeBindPlatformNotificationTap();
    fruitLoungeSpy.fruitLoungeStart(onUpdate: () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState fruitLoungeState) {
    if (fruitLoungeState == AppLifecycleState.paused) {
      fruitLoungeLastPausedAt = DateTime.now();
    }
    if (fruitLoungeState == AppLifecycleState.resumed) {
      if (Platform.isIOS && fruitLoungeLastPausedAt != null) {
        final DateTime fruitLoungeNow = DateTime.now();
        final Duration fruitLoungeDrift =
        fruitLoungeNow.difference(fruitLoungeLastPausedAt!);
        if (fruitLoungeDrift > const Duration(minutes: 25)) {
          fruitLoungeForceReloadToLobby();
        }
      }
      fruitLoungeLastPausedAt = null;
    }
  }

  void fruitLoungeForceReloadToLobby() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      // Здесь можно вернуть в лобби (MafiaHarbor / CaptainHarbor / BillHarbor),
      // если нужно.
    });
  }

  // --------------------------------------------------------------------------
  // Push / FCM
  // --------------------------------------------------------------------------

  void fruitLoungeWireForegroundPushHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage fruitLoungeMsg) {
      if (fruitLoungeMsg.data['uri'] != null) {
        fruitLoungeNavigateTo(fruitLoungeMsg.data['uri'].toString());
      } else {
        fruitLoungeReturnToCurrentUrl();
      }
    });

    FirebaseMessaging.onMessageOpenedApp
        .listen((RemoteMessage fruitLoungeMsg) {
      if (fruitLoungeMsg.data['uri'] != null) {
        fruitLoungeNavigateTo(fruitLoungeMsg.data['uri'].toString());
      } else {
        fruitLoungeReturnToCurrentUrl();
      }
    });
  }

  void fruitLoungeNavigateTo(String fruitLoungeNewUrl) async {
    await fruitLoungeWebViewController.loadUrl(
      urlRequest: URLRequest(url: WebUri(fruitLoungeNewUrl)),
    );
  }

  void fruitLoungeReturnToCurrentUrl() async {
    Future<void>.delayed(const Duration(seconds: 3), () {
      fruitLoungeWebViewController.loadUrl(
        urlRequest: URLRequest(url: WebUri(fruitLoungeCurrentUrl)),
      );
    });
  }

  Future<void> fruitLoungeInitPushAndGetToken() async {
    final FirebaseMessaging fruitLoungeFm = FirebaseMessaging.instance;
    await fruitLoungeFm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    fruitLoungePushToken = await fruitLoungeFm.getToken();
  }

  // --------------------------------------------------------------------------
  // Привязка канала: тап по уведомлению из native
  // --------------------------------------------------------------------------

  void fruitLoungeBindPlatformNotificationTap() {
    MethodChannel('com.example.fcm/notification')
        .setMethodCallHandler((MethodCall fruitLoungeCall) async {
      if (fruitLoungeCall.method == "onNotificationTap") {
        final Map<String, dynamic> fruitLoungePayload =
        Map<String, dynamic>.from(fruitLoungeCall.arguments);
        debugPrint(
            "URI from platform tap: ${fruitLoungePayload['uri']}");
        final String? fruitLoungeUriString =
        fruitLoungePayload["uri"]?.toString();
        if (fruitLoungeUriString != null &&
            !fruitLoungeUriString.contains("Нет URI")) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<Widget>(
              builder: (BuildContext fruitLoungeContext) =>
                  FruitLoungeTableView(fruitLoungeUriString),
            ),
                (Route<dynamic> fruitLoungeRoute) => false,
          );
        }
      }
    });
  }

  // --------------------------------------------------------------------------
  // UI
  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    fruitLoungeBindPlatformNotificationTap();

    final bool fruitLoungeIsDark =
        MediaQuery.of(context).platformBrightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: fruitLoungeIsDark
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            InAppWebView(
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
              ),
              initialUrlRequest: URLRequest(
                url: WebUri(fruitLoungeCurrentUrl),
              ),
              onWebViewCreated:
                  (InAppWebViewController fruitLoungeController) {
                fruitLoungeWebViewController = fruitLoungeController;

                fruitLoungeWebViewController.addJavaScriptHandler(
                  handlerName: 'onServerResponse',
                  callback: (List<dynamic> fruitLoungeArgs) {
                    fruitLoungeVault.fruitLoungeLogger.fruitLoungeLogInfo(
                        "JS Args: $fruitLoungeArgs");
                    try {
                      return fruitLoungeArgs.reduce(
                            (dynamic fruitLoungeV, dynamic fruitLoungeE) =>
                        fruitLoungeV + fruitLoungeE,
                      );
                    } catch (_) {
                      return fruitLoungeArgs.toString();
                    }
                  },
                );
              },
              onLoadStart: (
                  InAppWebViewController fruitLoungeController,
                  Uri? fruitLoungeUri,
                  ) async {
                fruitLoungeStartLoadTimestamp =
                    DateTime.now().millisecondsSinceEpoch;

                if (fruitLoungeUri != null) {
                  if (FruitLoungeKit.fruitLoungeLooksLikeBareMail(
                      fruitLoungeUri)) {
                    try {
                      await fruitLoungeController.stopLoading();
                    } catch (_) {}
                    final Uri fruitLoungeMailto =
                    FruitLoungeKit.fruitLoungeToMailto(
                        fruitLoungeUri);
                    await FruitLoungeLinker.fruitLoungeOpen(
                      FruitLoungeKit.fruitLoungeGmailize(
                          fruitLoungeMailto),
                    );
                    return;
                  }

                  final String fruitLoungeScheme =
                  fruitLoungeUri.scheme.toLowerCase();
                  if (fruitLoungeScheme != 'http' &&
                      fruitLoungeScheme != 'https') {
                    try {
                      await fruitLoungeController.stopLoading();
                    } catch (_) {}
                  }
                }
              },
              onLoadStop: (
                  InAppWebViewController fruitLoungeController,
                  Uri? fruitLoungeUri,
                  ) async {
                await fruitLoungeController.evaluateJavascript(
                  source: "console.log('Hello from Roulette JS!');",
                );

                setState(() {
                  fruitLoungeCurrentUrl =
                      fruitLoungeUri?.toString() ?? fruitLoungeCurrentUrl;
                });

                Future<void>.delayed(const Duration(seconds: 20), () {
                  fruitLoungeSendLoadedOnce();
                });
              },
              shouldOverrideUrlLoading: (
                  InAppWebViewController fruitLoungeController,
                  NavigationAction fruitLoungeNav,
                  ) async {
                final Uri? fruitLoungeUri = fruitLoungeNav.request.url;
                if (fruitLoungeUri == null) {
                  return NavigationActionPolicy.ALLOW;
                }

                if (FruitLoungeKit.fruitLoungeLooksLikeBareMail(
                    fruitLoungeUri)) {
                  final Uri fruitLoungeMailto =
                  FruitLoungeKit.fruitLoungeToMailto(fruitLoungeUri);
                  await FruitLoungeLinker.fruitLoungeOpen(
                    FruitLoungeKit.fruitLoungeGmailize(fruitLoungeMailto),
                  );
                  return NavigationActionPolicy.CANCEL;
                }

                final String fruitLoungeScheme =
                fruitLoungeUri.scheme.toLowerCase();

                if (fruitLoungeScheme == 'mailto') {
                  await FruitLoungeLinker.fruitLoungeOpen(
                    FruitLoungeKit.fruitLoungeGmailize(fruitLoungeUri),
                  );
                  return NavigationActionPolicy.CANCEL;
                }

                if (fruitLoungeScheme == 'tel') {
                  await launchUrl(
                    fruitLoungeUri,
                    mode: LaunchMode.externalApplication,
                  );
                  return NavigationActionPolicy.CANCEL;
                }

                final String fruitLoungeHost =
                fruitLoungeUri.host.toLowerCase();
                final bool fruitLoungeIsSocial =
                    fruitLoungeHost.endsWith('facebook.com') ||
                        fruitLoungeHost.endsWith('instagram.com') ||
                        fruitLoungeHost.endsWith('twitter.com') ||
                        fruitLoungeHost.endsWith('x.com');

                if (fruitLoungeIsSocial) {
                  await FruitLoungeLinker.fruitLoungeOpen(
                      fruitLoungeUri);
                  return NavigationActionPolicy.CANCEL;
                }

                if (fruitLoungeIsExternalDestination(fruitLoungeUri)) {
                  final Uri fruitLoungeMapped =
                  fruitLoungeMapExternalToHttp(fruitLoungeUri);
                  await FruitLoungeLinker.fruitLoungeOpen(
                      fruitLoungeMapped);
                  return NavigationActionPolicy.CANCEL;
                }

                if (fruitLoungeScheme != 'http' &&
                    fruitLoungeScheme != 'https') {
                  return NavigationActionPolicy.CANCEL;
                }

                return NavigationActionPolicy.ALLOW;
              },
              onCreateWindow: (
                  InAppWebViewController fruitLoungeController,
                  CreateWindowAction fruitLoungeReq,
                  ) async {
                final Uri? fruitLoungeUrl = fruitLoungeReq.request.url;
                if (fruitLoungeUrl == null) return false;

                if (FruitLoungeKit.fruitLoungeLooksLikeBareMail(
                    fruitLoungeUrl)) {
                  final Uri fruitLoungeMail =
                  FruitLoungeKit.fruitLoungeToMailto(fruitLoungeUrl);
                  await FruitLoungeLinker.fruitLoungeOpen(
                    FruitLoungeKit.fruitLoungeGmailize(fruitLoungeMail),
                  );
                  return false;
                }

                final String fruitLoungeScheme =
                fruitLoungeUrl.scheme.toLowerCase();

                if (fruitLoungeScheme == 'mailto') {
                  await FruitLoungeLinker.fruitLoungeOpen(
                    FruitLoungeKit.fruitLoungeGmailize(fruitLoungeUrl),
                  );
                  return false;
                }

                if (fruitLoungeScheme == 'tel') {
                  await launchUrl(
                    fruitLoungeUrl,
                    mode: LaunchMode.externalApplication,
                  );
                  return false;
                }

                final String fruitLoungeHost =
                fruitLoungeUrl.host.toLowerCase();
                final bool fruitLoungeIsSocial =
                    fruitLoungeHost.endsWith('facebook.com') ||
                        fruitLoungeHost.endsWith('instagram.com') ||
                        fruitLoungeHost.endsWith('twitter.com') ||
                        fruitLoungeHost.endsWith('x.com');

                if (fruitLoungeIsSocial) {
                  await FruitLoungeLinker.fruitLoungeOpen(fruitLoungeUrl);
                  return false;
                }

                if (fruitLoungeIsExternalDestination(fruitLoungeUrl)) {
                  final Uri fruitLoungeMapped =
                  fruitLoungeMapExternalToHttp(fruitLoungeUrl);
                  await FruitLoungeLinker.fruitLoungeOpen(
                      fruitLoungeMapped);
                  return false;
                }

                if (fruitLoungeScheme == 'http' ||
                    fruitLoungeScheme == 'https') {
                  fruitLoungeController.loadUrl(
                    urlRequest: URLRequest(
                        url: WebUri(fruitLoungeUrl.toString())),
                  );
                }

                return false;
              },
            ),
            if (fruitLoungeOverlayBusy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black87,
                  child: Center(
                    child: FruitLoungeLoader(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ========================================================================
  // Внешние “столы” (протоколы/мессенджеры/соцсети)
  // ========================================================================

  bool fruitLoungeIsExternalDestination(Uri fruitLoungeUri) {
    final String fruitLoungeScheme =
    fruitLoungeUri.scheme.toLowerCase();
    if (fruitLoungeExternalSchemes.contains(fruitLoungeScheme)) {
      return true;
    }

    if (fruitLoungeScheme == 'http' || fruitLoungeScheme == 'https') {
      final String fruitLoungeHost =
      fruitLoungeUri.host.toLowerCase();
      if (fruitLoungeExternalHosts.contains(fruitLoungeHost)) {
        return true;
      }
      if (fruitLoungeHost.endsWith('t.me')) return true;
      if (fruitLoungeHost.endsWith('wa.me')) return true;
      if (fruitLoungeHost.endsWith('m.me')) return true;
      if (fruitLoungeHost.endsWith('signal.me')) return true;
      if (fruitLoungeHost.endsWith('facebook.com')) return true;
      if (fruitLoungeHost.endsWith('instagram.com')) return true;
      if (fruitLoungeHost.endsWith('twitter.com')) return true;
      if (fruitLoungeHost.endsWith('x.com')) return true;
    }

    return false;
  }

  Uri fruitLoungeMapExternalToHttp(Uri fruitLoungeUri) {
    final String fruitLoungeScheme =
    fruitLoungeUri.scheme.toLowerCase();

    if (fruitLoungeScheme == 'tg' || fruitLoungeScheme == 'telegram') {
      final Map<String, String> fruitLoungeQp =
          fruitLoungeUri.queryParameters;
      final String? fruitLoungeDomain = fruitLoungeQp['domain'];
      if (fruitLoungeDomain != null && fruitLoungeDomain.isNotEmpty) {
        return Uri.https(
          't.me',
          '/$fruitLoungeDomain',
          <String, String>{
            if (fruitLoungeQp['start'] != null)
              'start': fruitLoungeQp['start']!,
          },
        );
      }
      final String fruitLoungePath =
      fruitLoungeUri.path.isNotEmpty ? fruitLoungeUri.path : '';
      return Uri.https(
        't.me',
        '/$fruitLoungePath',
        fruitLoungeUri.queryParameters.isEmpty
            ? null
            : fruitLoungeUri.queryParameters,
      );
    }

    if (fruitLoungeScheme == 'whatsapp') {
      final Map<String, String> fruitLoungeQp =
          fruitLoungeUri.queryParameters;
      final String? fruitLoungePhone = fruitLoungeQp['phone'];
      final String? fruitLoungeText = fruitLoungeQp['text'];
      if (fruitLoungePhone != null && fruitLoungePhone.isNotEmpty) {
        return Uri.https(
          'wa.me',
          '/${FruitLoungeKit.fruitLoungeDigitsOnly(fruitLoungePhone)}',
          <String, String>{
            if (fruitLoungeText != null && fruitLoungeText.isNotEmpty)
              'text': fruitLoungeText,
          },
        );
      }
      return Uri.https(
        'wa.me',
        '/',
        <String, String>{
          if (fruitLoungeText != null && fruitLoungeText.isNotEmpty)
            'text': fruitLoungeText,
        },
      );
    }

    if (fruitLoungeScheme == 'bnl') {
      final String fruitLoungeNewPath =
      fruitLoungeUri.path.isNotEmpty ? fruitLoungeUri.path : '';
      return Uri.https(
        'bnl.com',
        '/$fruitLoungeNewPath',
        fruitLoungeUri.queryParameters.isEmpty
            ? null
            : fruitLoungeUri.queryParameters,
      );
    }

    return fruitLoungeUri;
  }

  Future<void> fruitLoungeSendLoadedOnce() async {
    if (fruitLoungeLoadedOnceSent) {
      debugPrint('FruitLounge Loaded already sent, skip');
      return;
    }

    final int fruitLoungeNow =
        DateTime.now().millisecondsSinceEpoch;

    await fruitLoungePostStat(
      event: 'Loaded',
      timeStart: fruitLoungeStartLoadTimestamp,
      timeFinish: fruitLoungeNow,
      url: fruitLoungeCurrentUrl,
      appSid: fruitLoungeSpy.fruitLoungeAppsFlyerUid,
      firstPageTs: fruitLoungeFirstPageTimestamp,
    );

    fruitLoungeLoadedOnceSent = true;
  }
}