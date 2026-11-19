import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/providers.dart';
import '../features/result/result_logic.dart';
import 'navi_service.dart';

/// 내비를 열고, 미설치·실패면 안내 문구를 보여준다.
Future<void> runNavi(
  BuildContext context,
  WidgetRef ref,
  Navi navi, {
  required Candidate station,
  Place? destination,
  required bool viaStation,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final outcome = await ref.read(naviServiceProvider).launch(
        navi,
        station: station,
        destination: destination,
        viaStation: viaStation,
      );
  final msg = naviOutcomeMessage(navi, outcome);
  if (msg.isNotEmpty) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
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
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('다른 내비로 열기', style: Theme.of(sheetContext).textTheme.titleLarge),
          const SizedBox(height: 12),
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
