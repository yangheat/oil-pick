import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../navi/navi_actions.dart';
import '../result/result_logic.dart';

/// 주유소 상세 바텀시트: 전 유종 가격, 주소 복사, 경유지 안내 / 주유소만 안내(SPEC 8.1).
/// [destination]이 null이면(홈 주변 목록) 경유지 안내 버튼은 없다.
Future<void> showStationSheet(
  BuildContext context, {
  required Candidate candidate,
  Place? destination,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => StationSheet(candidate: candidate, destination: destination),
  );
}

class StationSheet extends ConsumerWidget {
  const StationSheet({super.key, required this.candidate, this.destination});
  final Candidate candidate;
  final Place? destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(stationDetailProvider(candidate.stationId));
    final navi = ref.watch(settingsProvider.select((s) => s.navi));
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();

    final viaLabel = naviButtonLabel(navi, viaStation: true);
    final onlyLabel = naviButtonLabel(navi, viaStation: false);
    // TMAP은 경유지를 못 넘겨 두 버튼이 같아지므로 하나만 둔다.
    final showVia = destination != null && navi.supportsVia;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(candidate.name, style: t.titleLarge),
          Text(candidate.brand, style: t.bodyMedium),
          const SizedBox(height: 16),
          detail.when(
            loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Column(children: [
              Text(e is Exception ? e.toString() : '상세 정보를 불러오지 못했어요'),
              const SizedBox(height: 8),
              BigButton(label: '다시 시도', outlined: true, onPressed: () => ref.invalidate(stationDetailProvider(candidate.stationId))),
            ]),
            data: (d) => _DetailBody(detail: d, now: now),
          ),
          const SizedBox(height: 16),
          if (showVia) ...[
            BigButton(label: viaLabel, onPressed: () => runNavi(context, ref, navi, station: candidate, destination: destination, viaStation: true)),
            const SizedBox(height: 8),
          ],
          BigButton(
            label: onlyLabel,
            outlined: showVia,
            onPressed: () => runNavi(context, ref, navi, station: candidate, destination: destination, viaStation: false),
          ),
        ]),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail, required this.now});
  final StationDetail detail;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final address = detail.address;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.place_outlined),
        const SizedBox(width: 8),
        Expanded(child: Text(address == null || address.isEmpty ? '주소 정보가 아직 없어요' : address)),
        if (address != null && address.isNotEmpty)
          IconButton(
            tooltip: '주소 복사',
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: address));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(const SnackBar(content: Text('주소를 복사했어요')));
              }
            },
          ),
      ]),
      const SizedBox(height: 12),
      Text('유종별 가격', style: t.titleSmall),
      const SizedBox(height: 4),
      if (detail.prices.isEmpty) const Text('가격 정보가 없어요'),
      for (final p in detail.prices)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(fuelLabel(p.fuel)),
          subtitle: Text(updatedText(p.updatedAt, now)),
          trailing: Text('${formatWon(p.price).replaceAll('원', '')}원/L', style: t.titleMedium),
        ),
      SourceNotice(detail.sourceNotice.isEmpty ? defaultSourceNotice : detail.sourceNotice),
    ]);
  }
}
