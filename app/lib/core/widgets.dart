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
  const ErrorRetry({super.key, required this.message, this.onRetry, this.inList = false});
  final String message;

  /// null이면 버튼 없이 문장만 보인다(검색 결과 없음 같은 안내, DESIGN 8.2).
  final VoidCallback? onRetry;

  /// 이미 좌우 여백이 있는 목록 안에서 쓴다: 위 여백 없이, 좌우 여백도 더하지 않는다.
  final bool inList;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: inList
              ? const EdgeInsets.only(bottom: AppSpace.s24)
              : const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.s48, AppSpace.gutter, AppSpace.s24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(message, style: AppText.title),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpace.s24),
              BigButton(label: '다시 시도', onPressed: onRetry),
            ],
          ]),
        ),
      );
}

/// 로딩 스켈레톤: 실제 후보 배치와 같은 위치·크기의 `paperSunk` 막대(DESIGN 8.1).
/// 첫 항목은 1위 상자, 나머지는 선으로 나눈 행 모양이다. 후보와 같은 순서(가격 → 우회 →
/// 주유소명·브랜드 → 버튼)로 그린다. 반짝이는 효과 없이 투명도만 1.2초 주기로 오르내리고,
/// 모션 줄이기 설정이면 멈춘다.
class CardSkeleton extends StatefulWidget {
  const CardSkeleton({super.key, this.count = 3, this.boxFirst = true, this.actions = true, this.ranked = false, this.priceRows = false, this.placeRows = false});

  /// 검색 결과 행 모양(DESIGN 7.5): 장소명 한 줄, 주소 한 줄.
  const CardSkeleton.placeRows({super.key, this.count = 5})
      : boxFirst = false,
        actions = false,
        ranked = false,
        priceRows = false,
        placeRows = true;

  final bool placeRows;

  /// 상세 시트의 유종별 가격 행 모양(DESIGN 7.3): 왼쪽에 유종·갱신 시각, 오른쪽에 가격.
  const CardSkeleton.priceRows({super.key})
      : count = 3,
        boxFirst = false,
        actions = false,
        ranked = false,
        placeRows = false,
        priceRows = true;

  final int count;
  final bool priceRows;

  /// 첫 항목을 1위 상자 모양으로 그린다.
  final bool boxFirst;

  /// 내비 버튼 자리를 그린다(홈 주변 목록은 버튼이 없다).
  final bool actions;

  /// 왼쪽에 순위 숫자 자리를 그린다(홈 주변 목록).
  final bool ranked;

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

  Widget _content(bool boxed) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _bar(boxed ? 168 : 120, boxed ? 44 : 28), // 가격
        const SizedBox(height: AppSpace.s4),
        _bar(150, 18), // 우회
        SizedBox(height: boxed ? AppSpace.s16 : AppSpace.s12),
        _bar(170, 20), // 주유소명
        const SizedBox(height: AppSpace.s4),
        _bar(130, 14), // 브랜드·갱신
        if (widget.actions) ...[
          const SizedBox(height: AppSpace.s16),
          _bar(double.infinity, AppSize.button),
          SizedBox(height: AppSize.touch, child: Center(child: _bar(64, 16))),
        ],
      ]);

  Widget _priceRow(int i) => Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
        decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: AppColors.line)) : null),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _bar(72, 20),
            const SizedBox(height: AppSpace.s4),
            _bar(96, 14),
          ]),
          _bar(104, 28),
        ]),
      );

  Widget _placeRow(int i) => Container(
        constraints: const BoxConstraints(minHeight: AppSize.button),
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
        decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: AppColors.line)) : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _bar(i.isEven ? 120 : 160, 20),
          const SizedBox(height: AppSpace.s4),
          _bar(i.isEven ? 220 : 190, 14),
        ]),
      );

  Widget _item(int i) {
    if (widget.placeRows) return _placeRow(i);
    if (widget.priceRows) return _priceRow(i);
    final boxed = widget.boxFirst && i == 0;
    if (boxed) {
      return Container(
        margin: const EdgeInsets.only(bottom: AppSpace.s8),
        decoration: BoxDecoration(
          borderRadius: AppRadius.boxAll,
          border: Border.all(color: AppColors.paperSunk, width: AppStroke.strong),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(width: 88, height: 24, child: ColoredBox(color: AppColors.paperSunk)), // 딱지
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0),
            child: _content(true),
          ),
        ]),
      );
    }
    final topLine = i > 0 && !(widget.boxFirst && i == 1);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: topLine ? const Border(top: BorderSide(color: AppColors.line)) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s16),
        child: widget.ranked
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _bar(16, 28),
                const SizedBox(width: AppSpace.s16),
                Expanded(child: _content(false)),
              ])
            : _content(false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween<double>(begin: 0.5, end: 1).animate(_pulse),
        child: Column(
          key: const ValueKey('skeleton'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (var i = 0; i < widget.count; i++) _item(i)],
        ),
      );
}

/// 밑줄 탭: 하나만 고르는 글자 줄(DESIGN 7.1 경로 옵션·정렬). 선택된 것은 800 굵기와
/// `ink` 2 밑줄, 나머지는 `inkSub`. 알약 모양·칩을 쓰지 않는다. 각 항목의 터치 영역은 48dp.
/// [divider]면 줄 전체 아래에 `line` 1 선을 긋고 밑줄이 그 선 위에 놓인다(경로 탭).
/// 넘치면 줄바꿈하지 않고 가로로 민다.
class UnderlineTabs<T> extends StatelessWidget {
  const UnderlineTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.divider = false,
    this.small = false,
    this.enabled = true,
    this.padding = EdgeInsets.zero,
  });
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  final bool divider;

  /// 글자 크기를 `label`(14)로. 아니면 `body`(16).
  final bool small;

  /// false면 누를 수 없고 모두 `inkSub`(로딩 중 정렬 줄, DESIGN 8.1).
  final bool enabled;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < values.length; i++) ...[
        if (i > 0) SizedBox(width: small ? AppSpace.s16 : AppSpace.s24),
        _item(values[i]),
      ],
    ]);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: AppColors.line)) : null,
      ),
      child: SingleChildScrollView(scrollDirection: Axis.horizontal, padding: padding, child: row),
    );
  }

  Widget _item(T v) {
    final on = v == selected;
    final base = small ? AppText.label : AppText.body;
    final color = enabled && on ? AppColors.ink : AppColors.inkSub;
    final style = base.copyWith(color: color, fontWeight: on ? AppFont.heavy : AppFont.regular);
    final underline = Border(
      bottom: BorderSide(
        color: on ? (enabled ? AppColors.ink : AppColors.inkSub) : Colors.transparent,
        width: AppStroke.strong,
      ),
    );
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: on,
      enabled: enabled,
      child: InkWell(
        onTap: enabled ? () => onChanged(v) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.touch),
          child: Align(
            heightFactor: 1,
            alignment: divider ? Alignment.bottomCenter : Alignment.center,
            child: DecoratedBox(
              decoration: BoxDecoration(border: underline),
              child: Padding(
                padding: EdgeInsets.only(top: divider ? AppSpace.s12 : 0, bottom: divider ? AppSpace.s12 : AppSpace.s4),
                child: Text(label(v), style: style),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
