import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';

const _sampleMediaInfo = MoviePlayerMediaInfo(
  movieNumber: 'FSDSS-666',
  sourceLabel: 'local',
  libraryLabel: '默认库',
  fileSizeLabel: '4.2 GB',
  durationLabel: '02:00:00',
  resolutionLabel: '1920x1080',
);

void main() {
  testWidgets('MoviePlayerPlaybackInfoPanel 展示番号行并可复制', (tester) async {
    final copiedTexts = installClipboardMock();
    final infoNotifier = ValueNotifier<MoviePlayerPlaybackInfoSnapshot>(
      moviePlayerPlaybackInfoSnapshotEmpty,
    );
    addTearDown(infoNotifier.dispose);

    await pumpWithProviders(
      tester,
      mobile: false,
      home: SizedBox(
        width: 360,
        height: 600,
        child: MoviePlayerPlaybackInfoPanel(
          infoListenable: infoNotifier,
          mediaInfo: _sampleMediaInfo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('番号'), findsOneWidget);
    expect(find.text('FSDSS-666'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('movie-player-info-copy-media-movie-number')),
    );
    await tester.pump();
    expect(copiedTexts, const <String>['FSDSS-666']);
    expect(find.text('已复制'), findsOneWidget);
    await flushToast(tester);
  });

  testWidgets('MoviePlayerPlaybackInfoPanel 剪贴板写入失败时弹失败提示', (tester) async {
    installClipboardMock(fail: true);
    final infoNotifier = ValueNotifier<MoviePlayerPlaybackInfoSnapshot>(
      moviePlayerPlaybackInfoSnapshotEmpty,
    );
    addTearDown(infoNotifier.dispose);

    await pumpWithProviders(
      tester,
      mobile: false,
      home: SizedBox(
        width: 360,
        height: 600,
        child: MoviePlayerPlaybackInfoPanel(
          infoListenable: infoNotifier,
          mediaInfo: _sampleMediaInfo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('movie-player-info-copy-media-movie-number')),
    );
    await tester.pump();
    expect(find.text('复制失败'), findsOneWidget);
    await flushToast(tester);
  });
}
