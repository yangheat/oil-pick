import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/design/tokens.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../navi/navi_actions.dart';
import '../result/candidate_card.dart' show DetourText;
import '../result/result_logic.dart';

/// 주유소 상세 바텀시트: 전 유종 가격, 주소 복사, 경유지 안내 / 주유소만 안내(SPEC 8.1).
/// [destination]이 null이면(홈 주변 목록) 경유지 안내 버튼이 없고 우회 문장 대신 [from](현위치)에서의 직선거리를 보인다.
Future<void> showStationSheet(
  BuildContext context, {
  required Candidate candidate,
  Place? destination,
  LatLng? from,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => StationSheet(candidate: candidate, destination: destination, from: from),
  );
}

class StationSheet extends ConsumerWidget {
  const StationSheet({super.key, required this.candidate, this.destination, this.from});
  final Candidate candidate;
  final Place? destination;
  final LatLng? from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(stationDetailProvider(candidate.stationId));
    final settings = ref.watch(settingsProvider);
    final navi = settings.navi;
    final now = DateTime.now();

    final viaLabel = naviButtonLabel(navi, viaStation: true);
    final onlyLabel = naviButtonLabel(navi, viaStation: false);
    // 경유지를 못 넘기는 내비는 두 버튼이 같아지므로 하나만 둔다.
    final showVia = destination != null && navi.supportsVia;
    final brand = brandName(candidate.brand);
    final extras = extrasText(candidate);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(candidate.name, style: AppText.title),
          if (brand != null) Text(brand, style: AppText.label.copyWith(color: AppColors.inkSub)),
          if (extras != null) Text(extras, style: AppText.label.copyWith(color: AppColors.inkSub)),
          const SizedBox(height: AppSpace.s4),
          // 홈에서 연 시트는 목적지가 없어 "우회"가 뜻이 통하지 않아 현위치에서의 거리를 보인다.
          DetourText(candidate, from: destination == null ? from : null),
          const SizedBox(height: AppSpace.s16),
          detail.when(
            loading: () => const CardSkeleton.priceRows(),
            error: (e, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('상세 정보를 불러오지 못했어요', style: AppText.body),
              const SizedBox(height: AppSpace.s16),
              BigButton(label: '다시 시도', outlined: true, onPressed: () => ref.invalidate(stationDetailProvider(candidate.stationId))),
            ]),
            data: (d) => _DetailBody(detail: d, now: now, fuelApi: settings.fuel.api),
          ),
          const SizedBox(height: AppSpace.s16),
          if (showVia) ...[
            BigButton(label: viaLabel, onPressed: () => runNavi(context, ref, navi, station: candidate, destination: destination, viaStation: true)),
            const SizedBox(height: AppSpace.s8),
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
  const _DetailBody({required this.detail, required this.now, required this.fuelApi});
  final StationDetail detail;
  final DateTime now;

  /// 검색에 쓴 유종. 이 행만 800 굵기(DESIGN 7.3).
  final String fuelApi;

  @override
  Widget build(BuildContext context) {
    final address = detail.address;
    final hasAddress = address != null && address.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _AddressRow(address: hasAddress ? address : null),
      const SizedBox(height: AppSpace.s8),
      if (detail.prices.isEmpty) Text('가격 정보가 없어요', style: AppText.body),
      for (var i = 0; i < detail.prices.length; i++) ...[
        if (i > 0) const _DottedLine(),
        _PriceRow(price: detail.prices[i], now: now, selected: detail.prices[i].fuel == fuelApi),
      ],
      SourceNotice(detail.sourceNotice.isEmpty ? defaultSourceNotice : detail.sourceNotice),
    ]);
  }
}

/// 주소 줄: 글자 전체가 눌려 복사된다(터치 영역 48dp 이상). 시트가 스낵바를 가리므로
/// 복사했다는 알림은 줄 오른쪽 아이콘 자리에 잠깐 글자로 보인다.
class _AddressRow extends StatefulWidget {
  const _AddressRow({required this.address});
  final String? address;

  @override
  State<_AddressRow> createState() => _AddressRowState();
}

class _AddressRowState extends State<_AddressRow> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy(String address) async {
    await Clipboard.setData(ClipboardData(text: address));
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final address = widget.address;
    return InkWell(
      onTap: address == null ? null : () => _copy(address),
      child: Semantics(
        button: address != null,
        label: address != null ? '주소 복사' : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.touch),
          child: Row(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                child: Text(address ?? '주소 정보가 아직 없어요', style: AppText.body),
              ),
            ),
            if (address != null) ...[
              const SizedBox(width: AppSpace.s12),
              if (_copied) Text('복사했어요', style: AppText.labelStrong) else const Icon(Icons.copy, size: 20),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 영수증 같은 유종별 가격 행: 왼쪽에 유종·갱신 시각, 오른쪽에 가격(오른쪽 정렬, 고정폭 숫자).
class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.price, required this.now, required this.selected});
  final FuelPrice price;
  final DateTime now;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final figure = selected ? AppText.figureL : AppText.figureL.copyWith(fontWeight: AppFont.regular);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fuelLabel(price.fuel), style: selected ? AppText.bodyStrong : AppText.body),
            Text(updatedText(price.updatedAt, now), style: AppText.caption.copyWith(color: AppColors.inkSub)),
          ]),
        ),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: formatWon(price.price).replaceAll('원', ''), style: figure),
            TextSpan(text: '원/L', style: AppText.label),
          ]),
          textAlign: TextAlign.right,
        ),
      ]),
    );
  }
}

/// 가격 행 사이의 점선(`line` 1).
class _DottedLine extends StatelessWidget {
  const _DottedLine();

  @override
  Widget build(BuildContext context) => const SizedBox(
        height: AppStroke.thin,
        width: double.infinity,
        child: CustomPaint(painter: _DottedPainter()),
      );
}

class _DottedPainter extends CustomPainter {
  const _DottedPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.line
      ..strokeWidth = AppStroke.thin;
    const dash = 4.0;
    for (var x = 0.0; x < size.width; x += dash * 2) {
      canvas.drawLine(Offset(x, 0), Offset((x + dash).clamp(0, size.width), 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DottedPainter old) => false;
}
