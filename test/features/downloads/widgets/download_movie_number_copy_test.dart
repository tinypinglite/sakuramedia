import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_resource_card.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_card.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_row.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  testWidgets('MovieSubscriptionRow 正常态可复制番号，骨架态与多选态隐藏', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    final selection = SelectionController<String>(
      orderedIds: () => const <String>['SONE-101'],
    );
    addTearDown(selection.dispose);

    const item = MovieSubscriptionListItemDto(
      movieId: 1,
      movieNumber: 'SONE-101',
      title: '追片测试',
      status: MovieSubscriptionStatus.missing,
    );
    final overrides = [
      movieDownloadTasksProvider(
        'SONE-101',
      ).overrideWith((_) async => const <DownloadTaskDto>[]),
    ];

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      overrides: overrides,
      home: MovieSubscriptionRow(
        item: item,
        mobile: false,
        selection: selection,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('复制番号'));
    await tester.pump();
    expect(copiedTexts, const <String>['SONE-101']);
    await flushToast(tester);

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      overrides: overrides,
      home: const MovieSubscriptionRow(
        item: item,
        mobile: false,
        isSkeleton: true,
      ),
    );
    await tester.pump();
    expect(find.byTooltip('复制番号'), findsNothing);

    selection.enterSelection(initial: 'SONE-101');
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      overrides: overrides,
      home: MovieSubscriptionRow(
        item: item,
        mobile: false,
        selection: selection,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('复制番号'), findsNothing);
  });

  testWidgets('DownloadTaskCard 与 DownloadResourceCard 区分复制番号与链接且多选态隐藏', (
    tester,
  ) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    final selection = SelectionController<int>(orderedIds: () => const [1]);
    addTearDown(selection.dispose);

    final task = DownloadTaskDto(
      id: 1,
      clientId: 1,
      movieNumber: 'JUR-008',
      name: 'JUR-008.mp4',
      remoteId: 'r-1',
      state: 'downloading',
      progress: 0.5,
      importStatus: 'pending',
      importStatusLabel: '',
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );
    final resource = DownloadResourceItemDto(
      recordId: 1,
      resourceKey: 'res-1',
      mediaKind: 'jav',
      movieNumber: 'JUR-009',
      movieTitle: '资源标题',
      title: '资源标题',
      protocol: DownloadResourceProtocol.magnet,
      sourceUri: 'magnet:?xt=urn:btih:123',
      redownloadUri: 'magnet:?xt=urn:btih:123',
      redownloadSourceKind: 'magnet',
      latestClientId: 1,
      latestState: 'submitted',
      availability: DownloadResourceAvailability.missing,
      lastSubmittedAt: DateTime(2026, 10, 1),
    );

    Widget buildCards() => SingleChildScrollView(
      child: Column(
        children: [
          DownloadTaskCard(
            row: DownloadTaskRowState(task: task),
            selection: selection,
          ),
          DownloadResourceCard(
            resource: resource,
            selection: selection,
            clients: const <DownloadResourceClientTarget>[],
          ),
        ],
      ),
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: buildCards(),
    );
    await tester.pump();

    expect(find.byTooltip('复制番号'), findsNWidgets(2));
    expect(find.byTooltip('复制链接'), findsOneWidget);
    await tester.tap(find.byTooltip('复制番号').first);
    await tester.pump();
    await tester.tap(find.byTooltip('复制番号').last);
    await tester.pump();
    expect(copiedTexts, const <String>['JUR-008', 'JUR-009']);
    await flushToast(tester);

    selection.enterSelection(initial: 1);
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: buildCards(),
    );
    await tester.pump();
    expect(find.byTooltip('复制番号'), findsNothing);
  });
}
