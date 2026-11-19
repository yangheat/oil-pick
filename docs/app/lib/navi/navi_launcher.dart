import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';

/// 내비 앱 실행 인터페이스(SPEC 8.2). 목적지에 경유지(주유소)를 더해 연다.
abstract class NaviLauncher {
  Future<bool> isInstalled();

  /// [via]가 null이면 [destination]만 안내한다.
  Future<void> launch({required Place destination, Place? via});

  /// 미설치일 때 이동할 스토어 주소.
  Uri get storeUrl;
}

/// 외부 URL 열기. 테스트에서 가짜로 바꾼다.
abstract class UrlOpener {
  Future<bool> canOpen(Uri uri);
  Future<bool> open(Uri uri);
}

class UrlLauncherOpener implements UrlOpener {
  const UrlLauncherOpener();

  @override
  Future<bool> canOpen(Uri uri) => canLaunchUrl(uri);

  @override
  Future<bool> open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// 앱 식별자. 네이버지도 `appname`에 쓰는 값(Android applicationId = iOS 번들 ID).
const appIdentifier = 'com.oilpick.oilpick';

bool get isIosPlatform => defaultTargetPlatform == TargetPlatform.iOS;
