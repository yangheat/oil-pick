import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../core/design/tokens.dart';
import '../../core/models.dart';
import '../../core/widgets.dart';
import 'result_logic.dart';

/// 주유소 후보(SPEC 8.1 결과 카드, DESIGN 6·7.1). 두 숫자(가격 → 우회)를 왼쪽 위에 두고
/// 그 아래 주유소명·브랜드·갱신 시각, 버튼 순서로 쌓는다.
///
/// - [boxed]: 1위 상자(`ink` 2 테두리 + "최적 가성비" 딱지, 가격 `figureXL`). 추천순일 때의 1위만.
/// - 그 밖에는 상자 없는 행(가격 `figureL`). [isBest]면 가격 위에 작은 딱지만 붙는다.
/// - [primaryFilled]: 주 버튼을 먹색으로 채운다(화면 맨 위 후보 하나). 아니면 테두리 버튼.
/// - 홈 주변 목록은 [showActions]=false로 버튼 없이 쓴다.
class CandidateCard extends StatelessWidget {
  const CandidateCard({
    super.key,
    required this.candidate,
    required this.now,
    required this.navi,
    required this.isBest,
    required this.onTap,
    this.boxed = false,
    this.primaryFilled = false,
    this.topLine = false,
    this.showActions = true,
    this.rank,
    this.from,
    this.onOtherNavi,
    this.onLaunch,
  });

  final Candidate candidate;
  final DateTime now;
  final Navi navi;
  final bool isBest;
  final VoidCallback onTap;
  final bool boxed;
  final bool primaryFilled;

  /// 행 위에 `line` 구분선을 긋는다(목록의 두 번째 행부터).
  final bool topLine;
  final bool showActions;

  /// 홈 주변 목록의 순위 숫자(DESIGN 7.2). 왼쪽에 `figureL` `inkSub`로 둔다.
  final int? rank;

  /// 우회 문장 대신 "현위치에서 약 2.3km"(홈 주변 목록)를 보일 때의 현위치.
  final LatLng? from;
  final VoidCallback? onOtherNavi;
  final VoidCallback? onLaunch;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final launch = onLaunch;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (isBest && !boxed) const Padding(padding: EdgeInsets.only(bottom: AppSpace.s8), child: BestTag(small: true)),
      PriceText(c.price, large: boxed),
      const SizedBox(height: AppSpace.s4),
      DetourText(c, from: from),
      SizedBox(height: boxed ? AppSpace.s16 : AppSpace.s12),
      Text(c.name, style: AppText.bodyStrong),
      Text(brandUpdatedText(c, now), style: AppText.caption.copyWith(color: AppColors.inkSub)),
      if (showActions) ...[
        const SizedBox(height: AppSpace.s16),
        BigButton(
          label: naviButtonLabel(navi, viaStation: true),
          outlined: !primaryFilled,
          onPressed: launch == null
              ? null
              : () {
                  HapticFeedback.lightImpact(); // 내비 실행 버튼에만(DESIGN 8.3)
                  launch();
                },
        ),
        SizedBox(width: double.infinity, child: TextButton(onPressed: onOtherNavi, child: const Text('다른 내비'))),
      ],
    ]);

    if (boxed) {
      return Container(
        key: const ValueKey('best-box'),
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: AppRadius.boxAll,
          border: Border.all(color: AppColors.ink, width: AppStroke.strong),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const BestTag(),
            Padding(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0), child: content),
          ]),
        ),
      );
    }
    final r = rank;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(border: topLine ? const Border(top: BorderSide(color: AppColors.line)) : null),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.only(top: AppSpace.s16, bottom: showActions ? 0 : AppSpace.s16),
          child: r == null
              ? content
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // 딱지가 가격 위에 붙으면 순위 숫자도 같이 내려 가격 줄에 맞춘다.
                  Padding(
                    padding: EdgeInsets.only(top: isBest ? _tagHeight(context) + AppSpace.s8 : 0),
                    child: Semantics(
                      label: '$r위',
                      excludeSemantics: true,
                      child: Text('$r', style: AppText.figureL.copyWith(color: AppColors.inkSub)),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s16),
                  Expanded(child: content),
                ]),
        ),
      ),
    );
  }
}

/// 작은 딱지([BestTag] small)의 높이: caption 한 줄 + 위아래 4.
double _tagHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(AppText.caption.fontSize! * AppText.caption.height!) + AppSpace.s8;

/// "최적 가성비" 딱지: `mark` 바탕, 글자 `ink` 800, 반경 없음(DESIGN 5.1·7.1). 별 아이콘 없음.
/// 1위 상자에서는 상자 왼쪽 위 모서리에 붙고, 행에서는 [small]로 가격 위에 붙는다.
class BestTag extends StatelessWidget {
  const BestTag({super.key, this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
        color: AppColors.mark,
        padding: EdgeInsets.symmetric(horizontal: small ? AppSpace.s8 : AppSpace.s12, vertical: AppSpace.s4),
        child: Text('최적 가성비', style: AppText.caption.copyWith(fontWeight: AppFont.heavy)),
      );
}

/// 가격 "1,615원/L"(DESIGN 6.1). 숫자만 figure 크기, 단위는 작게. 1위 상자의 큰 숫자는
/// 좁은 화면·큰 글자에서 줄어들 수 있다(10장).
class PriceText extends StatelessWidget {
  const PriceText(this.price, {super.key, this.large = false});
  final int price;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final text = Text.rich(TextSpan(children: [
      TextSpan(text: formatWon(price).replaceAll('원', ''), style: large ? AppText.figureXL : AppText.figureL),
      TextSpan(text: '원/L', style: large ? AppText.body : AppText.label),
    ]));
    return large ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text) : text;
  }
}

/// 우회 문장(DESIGN 6.2). SPEC 8.1 문구 그대로, 거리만 800. 미검증은 줄 전체 `inkSub`.
///
/// [from]이 있으면 "현위치에서 약 2.3km"(홈 주변 목록): 줄 전체 `inkSub`, 거리만 800.
class DetourText extends StatelessWidget {
  const DetourText(this.candidate, {super.key, this.from});
  final Candidate candidate;
  final LatLng? from;

  @override
  Widget build(BuildContext context) {
    final origin = from;
    final String full;
    final String dist;
    if (origin != null) {
      full = distanceFromText(origin, candidate);
      dist = formatDistance(straightDistanceM(origin, LatLng(candidate.lat, candidate.lng)));
    } else {
      full = detourText(candidate);
      dist = '+${formatDistance(candidate.detourM)}';
    }
    final i = full.indexOf(dist);
    final style = AppText.label.copyWith(color: origin != null || !candidate.detourVerified ? AppColors.inkSub : AppColors.ink);
    if (i < 0) return Text(full, style: style);
    return Text.rich(TextSpan(style: style, children: [
      TextSpan(text: full.substring(0, i)),
      TextSpan(text: dist, style: const TextStyle(fontWeight: AppFont.heavy)),
      TextSpan(text: full.substring(i + dist.length)),
    ]));
  }
}
