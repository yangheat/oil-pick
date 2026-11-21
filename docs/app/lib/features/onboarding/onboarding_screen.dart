import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/tokens.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

/// 온보딩(최초 1회): 주력 내비 → 유종 → 위치 권한(SPEC 8.1).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _steps = 3;
  int _step = 0;
  Navi _navi = Navi.kakao;
  Fuel _fuel = Fuel.gasoline;
  bool _busy = false;

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingDone: true));
  }

  Future<void> _next() async {
    switch (_step) {
      case 0:
        await ref.read(settingsProvider.notifier).update((s) => s.copyWith(navi: _navi));
      case 1:
        await ref.read(settingsProvider.notifier).update((s) => s.copyWith(fuel: _fuel));
    }
    setState(() => _step++);
  }

  Future<void> _allowLocation() async {
    setState(() => _busy = true);
    try {
      await ref.read(locationServiceProvider).request();
      ref.invalidate(locationProvider);
    } catch (_) {
      // 권한 요청이 실패해도 온보딩은 끝낸다(홈에서 다시 안내).
    }
    await _finish();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _step == _steps - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _topBar(),
            const SizedBox(height: AppSpace.s24),
            Expanded(child: SingleChildScrollView(child: _stepBody())),
            const SizedBox(height: AppSpace.s16),
            if (!isLast) BigButton(label: '다음', onPressed: _next),
            if (isLast) ...[
              BigButton(label: '위치 권한 허용', onPressed: _busy ? null : _allowLocation),
              SizedBox(
                width: double.infinity,
                height: AppSize.touch,
                child: TextButton(onPressed: _busy ? null : _finish, child: const Text('나중에')),
              ),
            ],
            const SizedBox(height: AppSpace.s16),
          ]),
        ),
      ),
    );
  }

  /// 뒤로 버튼(첫 단계는 자리만)과 3칸 진행 막대(DESIGN 7.4). 지난 칸·현재 칸 `ink`, 남은 칸 `line`.
  /// 화면 낭독기에는 "시작하기 1/3"으로 읽힌다.
  Widget _topBar() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: AppSize.touch,
          child: _step > 0
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: '뒤로',
                    constraints: const BoxConstraints.tightFor(width: AppSize.touch, height: AppSize.touch),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                    icon: const Icon(Icons.arrow_back, size: 24),
                    onPressed: () => setState(() => _step--),
                  ),
                )
              : null,
        ),
        Semantics(
          label: '시작하기 ${_step + 1}/$_steps',
          child: ExcludeSemantics(
            child: Row(children: [
              for (var i = 0; i < _steps; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: SizedBox(
                    height: AppSpace.s4,
                    child: ColoredBox(color: i <= _step ? AppColors.ink : AppColors.line),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ]);

  Widget _question(String q, Widget? sub) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(q, style: AppText.question),
        if (sub != null) ...[
          const SizedBox(height: AppSpace.s8),
          DefaultTextStyle.merge(style: AppText.body.copyWith(color: AppColors.inkSub), child: sub),
        ],
        const SizedBox(height: AppSpace.s24),
      ]);

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _question('주로 쓰는 내비를 골라 주세요', const Text('추천한 주유소를 이 내비로 바로 열어 드려요')),
          ChoiceTiles<Navi>(
            values: Navi.values,
            selected: _navi,
            title: (n) => n.label,
            subtitle: (n) => n.supportsVia ? null : '경유지 전달이 안 돼 주유소만 안내해요',
            onChanged: (v) => setState(() => _navi = v),
          ),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _question('어떤 기름을 넣나요?', null),
          ChoiceTiles<Fuel>(
            values: Fuel.values,
            selected: _fuel,
            title: (f) => f.label,
            onChanged: (v) => setState(() => _fuel = v),
          ),
        ]);
      default:
        return _question(
          '위치 권한이 필요해요',
          Text.rich(TextSpan(children: [
            const TextSpan(text: '현재 위치에서 목적지까지의 경로와 주변 주유소를 찾는 데만 써요. 앱을 사용하는 동안에만 사용하고, 위치는 '),
            TextSpan(text: '서버에 저장하지 않아요', style: TextStyle(fontWeight: AppFont.heavy, color: AppColors.ink)),
          ])),
        );
    }
  }
}
