import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/design/theme.dart';
import 'core/providers.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';

class OilPickApp extends ConsumerWidget {
  const OilPickApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(settingsProvider.select((s) => s.onboardingDone));
    return MaterialApp(
      title: '주유픽',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // 다크 모드는 출시 범위 밖이다(DESIGN 10장). 기기가 다크여도 라이트로 고정한다.
      themeMode: ThemeMode.light,
      home: done ? const HomeScreen() : const OnboardingScreen(),
    );
  }
}
