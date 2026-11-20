import 'package:material_ui/material_ui.dart';

import 'design/tokens.dart';

/// 주요 버튼 최소 높이 56dp(SPEC 8.1 공통).
const kButtonHeight = AppSize.button;

/// 전체 너비 56dp 버튼. 기본은 먹색 채움, [outlined]면 테두리 버튼(DESIGN 5.1·7.1).
/// 모양은 테마(`buildAppTheme`)가 정한다.
class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.onPressed, this.outlined = false});
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    const size = Size.fromHeight(kButtonHeight);
    final child = Text(label, textAlign: TextAlign.center);
    return outlined
        ? OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: size), onPressed: onPressed, child: child)
        : FilledButton(style: FilledButton.styleFrom(minimumSize: size), onPressed: onPressed, child: child);
  }
}

/// 안내 문장: 색 상자 대신 왼쪽에 `warn` 3 굵기 세로선이 붙은 문장(DESIGN 7.1). 아이콘 없음.
class InfoBanner extends StatelessWidget {
  const InfoBanner(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(width: 3, child: ColoredBox(color: AppColors.warn)),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Text(text, style: AppText.label.copyWith(color: AppColors.warn))),
        ]),
      );
}

/// 오피넷 출처 문구(결과 화면 하단 등).
class SourceNotice extends StatelessWidget {
  const SourceNotice(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s16),
        child: Center(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      );
}

/// 오류·빈 결과·권한 안내의 공통 형식(DESIGN 8.2): 아이콘 없이 왼쪽 정렬, 문장 다음에 버튼.
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.s48, AppSpace.gutter, AppSpace.s24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(message, style: AppText.title),
            const SizedBox(height: AppSpace.s24),
            BigButton(label: '다시 시도', onPressed: onRetry),
          ]),
        ),
      );
}

/// 로딩 스켈레톤: 실제 후보 배치와 같은 위치·크기의 `paperSunk` 막대(DESIGN 8.1).
/// 첫 항목은 1위 상자, 나머지는 선으로 나눈 행 모양이다. 반짝이는 효과 없이 투명도만
/// 1.2초 주기로 오르내리고, 모션 줄이기 설정이면 멈춘다.
class CardSkeleton extends StatefulWidget {
  const CardSkeleton({super.key, this.count = 3, this.boxFirst = true});
  final int count;

  /// 첫 항목을 1위 상자 모양으로 그린다.
  final bool boxFirst;

  @override
  State<CardSkeleton> createState() => _CardSkeletonState();
}

class _CardSkeletonState extends State<CardSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce && (_running || _pulse.value == 0)) {
      _pulse.stop();
      _pulse.value = 1;
      _running = false;
    } else if (!reduce && !_running) {
      _pulse.repeat(reverse: true);
      _running = true;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _bar(double w, double h) => Container(
        width: w,
        height: h,
        decoration: const BoxDecoration(color: AppColors.paperSunk, borderRadius: AppRadius.boxAll),
      );

  Widget _item(bool boxed) {
    final content = Padding(
      padding: const EdgeInsets.all(AppSpace.s16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _bar(96, 12),
        const SizedBox(height: AppSpace.s8),
        _bar(boxed ? 200 : 140, boxed ? 40 : 24),
        const SizedBox(height: AppSpace.s8),
        _bar(220, 14),
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Expanded(child: _bar(160, 16)),
          _bar(72, 24),
        ]),
        const SizedBox(height: AppSpace.s12),
        _bar(double.infinity, AppSize.button),
      ]),
    );
    if (boxed) {
      return Container(
        margin: const EdgeInsets.only(bottom: AppSpace.s16),
        decoration: BoxDecoration(
          borderRadius: AppRadius.boxAll,
          border: Border.all(color: AppColors.line, width: AppStroke.strong),
        ),
        child: content,
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween<double>(begin: 0.5, end: 1).animate(_pulse),
        child: Column(
          key: const ValueKey('skeleton'),
          children: [
            for (var i = 0; i < widget.count; i++) _item(widget.boxFirst && i == 0),
          ],
        ),
      );
}

/// 선택 행 목록. 한 값만 고른다(DESIGN 7.4): 높이 [rowHeight], 반경 8, `line` 테두리,
/// 선택되면 `ink` 2 테두리와 오른쪽 체크.
class ChoiceTiles<T> extends StatelessWidget {
  const ChoiceTiles({
    super.key,
    required this.values,
    required this.selected,
    required this.title,
    required this.onChanged,
    this.subtitle,
    this.rowHeight = 64,
  });
  final List<T> values;
  final T selected;
  final String Function(T) title;
  final String? Function(T)? subtitle;
  final ValueChanged<T> onChanged;
  final double rowHeight;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final v in values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: _row(v),
          ),
      ]);

  Widget _row(T v) {
    final isSelected = v == selected;
    final sub = subtitle?.call(v);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: isSelected,
      child: InkWell(
        borderRadius: AppRadius.boxAll,
        onTap: () => onChanged(v),
        child: Container(
          constraints: BoxConstraints(minHeight: rowHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            borderRadius: AppRadius.boxAll,
            border: Border.all(
              color: isSelected ? AppColors.ink : AppColors.line,
              width: isSelected ? AppStroke.strong : AppStroke.thin,
            ),
          ),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title(v), style: isSelected ? AppText.bodyStrong : AppText.body),
                if (sub != null) Text(sub, style: AppText.caption.copyWith(color: AppColors.inkSub)),
              ]),
            ),
            if (isSelected) const Icon(Icons.check, size: 24),
          ]),
        ),
      ),
    );
  }
}
