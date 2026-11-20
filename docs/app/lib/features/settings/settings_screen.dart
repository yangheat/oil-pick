import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

/// 설정: 내비·유종 변경, 오피넷 출처(SPEC 8.1).
/// 광고 제거 구매·복원(M5)과 약관·개인정보처리방침(M6)은 해당 단계에서 추가한다.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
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
        const Divider(height: 32),
        Text('정보', style: t.titleMedium),
        const ListTile(contentPadding: EdgeInsets.zero, title: Text(defaultSourceNotice)),
      ]),
    );
  }
}
