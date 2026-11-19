import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kakao_flutter_sdk_navi/kakao_flutter_sdk_navi.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kakaoNativeAppKey.isNotEmpty) await KakaoSdk.init(nativeAppKey: kakaoNativeAppKey);
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    // 실패한 요청을 자동으로 다시 시도하지 않는다(재시도는 사용자가 버튼으로 한다).
    retry: (_, _) => null,
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const OilPickApp(),
  ));
}
