import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/widgets.dart';
import 'result_logic.dart';

/// 주유소 후보 카드(SPEC 8.1 결과 카드). 홈 주변 목록은 [showActions]=false로 간략하게 쓴다.
class CandidateCard extends StatelessWidget {
  const CandidateCard({
    super.key,
    required this.candidate,
    required this.now,
    required this.navi,
    required this.isBest,
    required this.onTap,
    this.showActions = true,
    this.onOtherNavi,
    this.onLaunch,
  });

  final Candidate candidate;
  final DateTime now;
  final Navi navi;
  final bool isBest;
  final VoidCallback onTap;
  final bool showActions;
  final VoidCallback? onOtherNavi;
  final VoidCallback? onLaunch;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final saving = savingText(candidate);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (isBest)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Chip(
                  label: const Text('최적 가성비'),
                  avatar: const Icon(Icons.star, size: 18),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: cs.tertiaryContainer,
                ),
              ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(candidate.name, style: t.titleMedium),
                  Text('${candidate.brand} · ${updatedText(candidate.priceUpdatedAt, now)}', style: t.bodySmall),
                ]),
              ),
              Text('${formatWon(candidate.price).replaceAll('원', '')}원/L', style: t.titleLarge),
            ]),
            if (saving != null) ...[
              const SizedBox(height: 10),
              Text(
                saving,
                style: t.bodyLarge?.copyWith(
                  color: (candidate.netSaving ?? 0) > 0 ? cs.primary : null,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(detourText(candidate), style: t.bodyMedium),
            if (showActions) ...[
              const SizedBox(height: 12),
              BigButton(
                label: naviButtonLabel(navi, viaStation: true),
                onPressed: onLaunch ?? () => showNaviPending(context),
              ),
              const SizedBox(height: 8),
              BigButton(label: '다른 내비', outlined: true, onPressed: onOtherNavi ?? () => showNaviPending(context)),
            ],
          ]),
        ),
      ),
    );
  }
}
