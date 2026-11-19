import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

/// 설정: 내비·유종·주유량·연비 변경, 오피넷 출처(SPEC 8.1).
/// 광고 제거 구매·복원(M5)과 약관·개인정보처리방침(M6)은 해당 단계에서 추가한다.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _amount;
  late final TextEditingController _kmpl;
  String? _amountError;
  String? _kmplError;
  final _amountFocus = FocusNode();
  final _kmplFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // 한 글자마다 저장하면 홈 주변 조회가 매번 다시 나가므로, 입력을 마칠 때(포커스 해제·제출) 저장한다.
    _amountFocus.addListener(() {
      if (!_amountFocus.hasFocus) _onAmount(_amount.text);
    });
    _kmplFocus.addListener(() {
      if (!_kmplFocus.hasFocus) _onKmpl(_kmpl.text);
    });
    final s = ref.read(settingsProvider);
    _amount = TextEditingController(text: _amountText(s));
    _kmpl = TextEditingController(text: s.kmpl == null ? '' : _num(s.kmpl!));
  }

  @override
  void dispose() {
    _amountFocus.dispose();
    _kmplFocus.dispose();
    _amount.dispose();
    _kmpl.dispose();
    super.dispose();
  }

  static String _num(double v) => v == v.roundToDouble() ? v.round().toString() : v.toString();
  String _amountText(UserSettings s) => s.amountMode == AmountMode.liters ? _num(s.liters) : s.amountKrw.toString();

  void _onAmount(String text) {
    final s = ref.read(settingsProvider);
    final v = double.tryParse(text.trim());
    final max = s.amountMode == AmountMode.liters ? 200 : 1000000;
    if (v == null || (s.amountMode == AmountMode.liters ? v <= 0 : v < 1) || v > max) {
      setState(() => _amountError = s.amountMode == AmountMode.liters ? '1~200 사이 숫자' : '1~1,000,000 사이 금액');
      return;
    }
    setState(() => _amountError = null);
    ref.read(settingsProvider.notifier).update(
          (c) => c.amountMode == AmountMode.liters ? c.copyWith(liters: v) : c.copyWith(amountKrw: v.round()),
        );
  }

  void _onKmpl(String text) {
    final raw = text.trim();
    if (raw.isEmpty) {
      setState(() => _kmplError = null);
      ref.read(settingsProvider.notifier).update((c) => c.copyWith(clearKmpl: true));
      return;
    }
    final v = double.tryParse(raw);
    if (v == null || v <= 0 || v > 100) {
      setState(() => _kmplError = '0보다 크고 100 이하');
      return;
    }
    setState(() => _kmplError = null);
    ref.read(settingsProvider.notifier).update((c) => c.copyWith(kmpl: v));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('주력 내비', style: t.titleMedium),
        ChoiceTiles<Navi>(
          values: Navi.values,
          selected: s.navi,
          title: (n) => n.label,
          subtitle: (n) => n.supportsVia ? null : '경유지 전달이 안 돼 주유소만 안내해요',
          onChanged: (v) => notifier.update((c) => c.copyWith(navi: v)),
        ),
        const Divider(),
        Text('유종', style: t.titleMedium),
        ChoiceTiles<Fuel>(
          values: Fuel.values,
          selected: s.fuel,
          title: (f) => f.label,
          onChanged: (v) => notifier.update((c) => c.copyWith(fuel: v)),
        ),
        const Divider(),
        Text('주유량·연비', style: t.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<AmountMode>(
          segments: const [
            ButtonSegment(value: AmountMode.liters, label: Text('리터(L)')),
            ButtonSegment(value: AmountMode.krw, label: Text('금액(원)')),
          ],
          selected: {s.amountMode},
          onSelectionChanged: (sel) async {
            await notifier.update((c) => c.copyWith(amountMode: sel.first));
            setState(() {
              _amount.text = _amountText(ref.read(settingsProvider));
              _amountError = null;
            });
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          focusNode: _amountFocus,
          onSubmitted: _onAmount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: s.amountMode == AmountMode.liters ? '1회 주유량 (L)' : '1회 주유 금액 (원)',
            errorText: _amountError,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _kmpl,
          focusNode: _kmplFocus,
          onSubmitted: _onKmpl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '연비 (km/L, 비워 두면 12)',
            errorText: _kmplError,
            border: const OutlineInputBorder(),
          ),
        ),
        const Divider(height: 32),
        Text('정보', style: t.titleMedium),
        const ListTile(contentPadding: EdgeInsets.zero, title: Text(defaultSourceNotice)),
      ]),
    );
  }
}
