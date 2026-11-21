import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/design/tokens.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../search/search_screen.dart';

/// 설정: 내비·유종 변경, 집·회사 다시 설정, 오피넷 출처(SPEC 8.1, DESIGN 7.6).
/// 광고 제거 구매·복원(M5)과 약관·개인정보처리방침(M6)은 해당 단계에서
/// 오른쪽 화살표 행(`SettingsLinkRow`)으로 같은 목록에 추가한다.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final fav = ref.watch(favoritesProvider);
    final notifier = ref.read(settingsProvider.notifier);
    void openSearch(SearchPurpose p) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchScreen(purpose: p)));
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.s8, AppSpace.gutter, AppSpace.s32),
        children: [
          const _GroupTitle('주력 내비'),
          ChoiceTiles<Navi>(
            rowHeight: AppSize.button,
            values: Navi.values,
            selected: s.navi,
            title: (n) => n.label,
            subtitle: (n) => n.supportsVia ? null : '경유지 전달이 안 돼 주유소만 안내해요',
            onChanged: (v) => notifier.update((c) => c.copyWith(navi: v)),
          ),
          const _GroupGap(),
          const _GroupTitle('유종'),
          ChoiceTiles<Fuel>(
            rowHeight: AppSize.button,
            values: Fuel.values,
            selected: s.fuel,
            title: (f) => f.label,
            onChanged: (v) => notifier.update((c) => c.copyWith(fuel: v)),
          ),
          const _GroupGap(),
          const _GroupTitle('자주 가는 곳'),
          SettingsLinkRow(
            label: '집',
            value: fav.home?.name ?? '설정 안 함',
            isSet: fav.home != null,
            onTap: () => openSearch(SearchPurpose.home),
          ),
          const Divider(),
          SettingsLinkRow(
            label: '회사',
            value: fav.work?.name ?? '설정 안 함',
            isSet: fav.work != null,
            onTap: () => openSearch(SearchPurpose.work),
          ),
          const _GroupGap(),
          Text(defaultSourceNotice, style: AppText.caption.copyWith(color: AppColors.inkSub)),
        ],
      ),
    );
  }
}

/// 묶음 제목: `label` `inkSub`(DESIGN 7.6).
class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s8),
        child: Semantics(header: true, child: Text(text, style: AppText.label.copyWith(color: AppColors.inkSub))),
      );
}

/// 묶음 사이: 여백 24 + `line` 선 + 여백 16으로 덩어리를 나눈다.
class _GroupGap extends StatelessWidget {
  const _GroupGap();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s8),
        child: Divider(),
      );
}

/// 오른쪽에 값과 화살표가 붙은 설정 행(높이 56, DESIGN 7.6). 선 구분 목록의 한 행이다.
class SettingsLinkRow extends StatelessWidget {
  const SettingsLinkRow({super.key, required this.label, required this.onTap, this.value, this.isSet = true});
  final String label;
  final String? value;

  /// false면 값(예: "설정 안 함")을 `inkSub`로 낮춘다.
  final bool isSet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: value == null ? label : '$label, $value',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.button),
            child: Row(children: [
              Text(label, style: AppText.body),
              const SizedBox(width: AppSpace.s16),
              if (value != null)
                Expanded(
                  child: Text(
                    value!,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(color: isSet ? AppColors.ink : AppColors.inkSub),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: AppSpace.s8),
              const Icon(Icons.chevron_right, size: 24, color: AppColors.inkSub),
            ]),
          ),
        ),
      );
}
