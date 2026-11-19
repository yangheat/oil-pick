import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

/// 온보딩(최초 1회): 주력 내비 → 유종 → 주유량·연비(건너뛰기 가능) → 위치 권한(SPEC 8.1).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _steps = 4;
  int _step = 0;
  Navi _navi = Navi.kakao;
  Fuel _fuel = Fuel.gasoline;
  AmountMode _mode = AmountMode.liters;
  final _amount = TextEditingController(text: '40');
  final _kmpl = TextEditingController();
  String? _amountError;
  String? _kmplError;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _kmpl.dispose();
    super.dispose();
  }

  /// 입력 검사. 문제가 있으면 오류 문구를 돌려준다. 비어 있으면(건너뜀) 기본값을 쓴다.
  bool _validateAmount() {
    final text = _amount.text.trim();
    final kmplText = _kmpl.text.trim();
    String? amountErr;
    String? kmplErr;
    if (text.isNotEmpty) {
      final v = double.tryParse(text);
      if (v == null || (_mode == AmountMode.liters ? (v <= 0 || v > 200) : (v < 1 || v > 1000000))) {
        amountErr = _mode == AmountMode.liters ? '1~200 사이 숫자를 입력해 주세요' : '1~1,000,000 사이 금액을 입력해 주세요';
      }
    }
    if (kmplText.isNotEmpty) {
      final v = double.tryParse(kmplText);
      if (v == null || v <= 0 || v > 100) kmplErr = '0보다 크고 100 이하인 숫자를 입력해 주세요';
    }
    setState(() {
      _amountError = amountErr;
      _kmplError = kmplErr;
    });
    return amountErr == null && kmplErr == null;
  }

  Future<void> _saveAmount({required bool skip}) async {
    await ref.read(settingsProvider.notifier).update((s) {
      if (skip) return s.copyWith(clearKmpl: true);
      final text = _amount.text.trim();
      final v = double.tryParse(text);
      final kmpl = double.tryParse(_kmpl.text.trim());
      var next = s.copyWith(amountMode: _mode);
      if (v != null) {
        next = _mode == AmountMode.liters ? next.copyWith(liters: v) : next.copyWith(amountKrw: v.round());
      }
      return kmpl == null ? next.copyWith(clearKmpl: true) : next.copyWith(kmpl: kmpl);
    });
  }

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingDone: true));
  }

  Future<void> _next() async {
    switch (_step) {
      case 0:
        await ref.read(settingsProvider.notifier).update((s) => s.copyWith(navi: _navi));
      case 1:
        await ref.read(settingsProvider.notifier).update((s) => s.copyWith(fuel: _fuel));
      case 2:
        if (!_validateAmount()) return;
        await _saveAmount(skip: false);
    }
    setState(() => _step++);
  }

  Future<void> _skipAmount() async {
    await _saveAmount(skip: true);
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
    final t = Theme.of(context).textTheme;
    final isLast = _step == _steps - 1;
    return Scaffold(
      appBar: AppBar(
        title: Text('시작하기 ${_step + 1}/$_steps'),
        leading: _step > 0 ? BackButton(onPressed: () => setState(() => _step--)) : null,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: SingleChildScrollView(child: _stepBody(t))),
            if (!isLast) BigButton(label: '다음', onPressed: _next),
            if (_step == 2) ...[
              const SizedBox(height: 8),
              BigButton(label: '건너뛰기', outlined: true, onPressed: _skipAmount),
            ],
            if (isLast) ...[
              BigButton(label: '위치 권한 허용', onPressed: _busy ? null : _allowLocation),
              const SizedBox(height: 8),
              BigButton(label: '나중에', outlined: true, onPressed: _busy ? null : _finish),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _stepBody(TextTheme t) {
    switch (_step) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('주로 쓰는 내비를 골라 주세요', style: t.headlineSmall),
          const SizedBox(height: 8),
          const Text('추천한 주유소를 이 내비로 바로 열어 드려요'),
          const SizedBox(height: 16),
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
          Text('어떤 기름을 넣나요?', style: t.headlineSmall),
          const SizedBox(height: 16),
          ChoiceTiles<Fuel>(
            values: Fuel.values,
            selected: _fuel,
            title: (f) => f.label,
            onChanged: (v) => setState(() => _fuel = v),
          ),
        ]);
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('주유량과 연비를 알려 주세요', style: t.headlineSmall),
          const SizedBox(height: 8),
          const Text('절약 금액 계산에 쓰여요. 건너뛰면 40L, 12km/L로 계산해요'),
          const SizedBox(height: 16),
          SegmentedButton<AmountMode>(
            segments: const [
              ButtonSegment(value: AmountMode.liters, label: Text('리터(L)')),
              ButtonSegment(value: AmountMode.krw, label: Text('금액(원)')),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() {
              _mode = s.first;
              _amount.text = _mode == AmountMode.liters ? '40' : '60000';
              _amountError = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _mode == AmountMode.liters ? '1회 주유량 (L)' : '1회 주유 금액 (원)',
              errorText: _amountError,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _kmpl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: '연비 (km/L, 비워 두면 12)',
              errorText: _kmplError,
              border: const OutlineInputBorder(),
            ),
          ),
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('위치 권한이 필요해요', style: t.headlineSmall),
          const SizedBox(height: 8),
          const Text('현재 위치에서 목적지까지의 경로와 주변 주유소를 찾는 데만 써요. 앱을 사용하는 동안에만 사용하고, 위치는 서버에 저장하지 않아요'),
        ]);
    }
  }
}
