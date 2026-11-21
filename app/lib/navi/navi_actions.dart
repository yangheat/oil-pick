import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/tokens.dart';
import '../core/models.dart';
import '../core/widgets.dart';
import '../core/providers.dart';
import '../features/result/result_logic.dart';
import 'navi_service.dart';

class _Busy {
  bool value = false;
}

/// 내비 실행 중 표시(앱 컨테이너마다 하나).
final _naviBusyProvider = Provider<_Busy>((ref) => _Busy());

/// 내비를 연다. 미설치면 스토어로 보내기 전에 안내 시트로 먼저 묻고(DESIGN 7.7),
/// 열지 못했으면 안내 문구를 보여준다. 실행을 기다리는 동안 다시 눌려도 무시한다.
Future<void> runNavi(
  BuildContext context,
  WidgetRef ref,
  Navi navi, {
  required Candidate station,
  Place? destination,
  required bool viaStation,
}) async {
  final busy = ref.read(_naviBusyProvider);
  if (busy.value) return;
  busy.value = true;
  try {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(naviServiceProvider);
    var outcome = await service.launch(navi, station: station, destination: destination, viaStation: viaStation);
    if (outcome == NaviOutcome.notInstalled) {
      if (!context.mounted) return;
      final choice = await showNotInstalledSheet(context, navi);
      switch (choice) {
        case NotInstalledChoice.store:
          outcome = await service.openStore(navi);
        case NotInstalledChoice.other:
          // 기다리지 않는다: 시트에서 고른 실행은 새 `runNavi`라 자기 진행 표시를 따로 갖는다.
          if (context.mounted) {
            unawaited(showOtherNaviSheet(context, ref, current: navi, station: station, destination: destination));
          }
          return;
        case null:
          return;
      }
    }
    final msg = naviOutcomeMessage(navi, outcome);
    if (msg.isNotEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }
  } finally {
    busy.value = false;
  }
}

enum NotInstalledChoice { store, other }

/// 내비 미설치 안내(DESIGN 7.7): "{내비}가 설치되어 있지 않아요" / `스토어에서 설치` / `다른 내비로 열기`.
Future<NotInstalledChoice?> showNotInstalledSheet(BuildContext context, Navi navi) {
  return showModalBottomSheet<NotInstalledChoice>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.s24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${navi.withGa} 설치되어 있지 않아요', style: AppText.title),
          const SizedBox(height: AppSpace.s24),
          BigButton(label: '스토어에서 설치', onPressed: () => Navigator.of(sheetContext).pop(NotInstalledChoice.store)),
          const SizedBox(height: AppSpace.s8),
          SizedBox(
            height: AppSize.touch,
            child: TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(NotInstalledChoice.other),
              child: const Text('다른 내비로 열기'),
            ),
          ),
        ]),
      ),
    ),
  );
}

/// "다른 내비" 선택 시트: 주력 내비를 뺀 나머지로 같은 안내를 연다.
Future<void> showOtherNaviSheet(
  BuildContext context,
  WidgetRef ref, {
  required Navi current,
  required Candidate station,
  Place? destination,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.s24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('다른 내비로 열기', style: AppText.title),
          const SizedBox(height: AppSpace.s12),
          for (final n in Navi.values.where((n) => n != current))
            ListTile(
              minTileHeight: 56,
              contentPadding: EdgeInsets.zero,
              title: Text(naviButtonLabel(n, viaStation: destination != null)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(sheetContext).pop();
                runNavi(context, ref, n, station: station, destination: destination, viaStation: destination != null);
              },
            ),
        ]),
      ),
    ),
  );
}
