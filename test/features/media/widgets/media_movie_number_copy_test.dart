import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/widgets/media_file_group_card.dart';
import 'package:sakuramedia/features/media/widgets/media_list_item_card.dart';
import 'package:sakuramedia/features/media/widgets/media_preview_dialog.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

MediaListItemDto _buildMediaItem({
  int id = 1,
  MediaListItemKind kind = MediaListItemKind.jav,
  String? movieNumber = 'IPX-777',
  String? title = '媒体测试影片',
}) => MediaListItemDto(
  id: id,
  kind: kind,
  movieNumber: movieNumber,
  videoItemId: kind == MediaListItemKind.video ? 99 : null,
  title: title,
  fileName: 'IPX-777.mp4',
  fileSizeBytes: 1024 * 1024 * 1024,
  durationSeconds: 3600,
  valid: true,
  createdAt: DateTime(2026, 10, 1),
  updatedAt: DateTime(2026, 10, 2),
);

void main() {
  testWidgets('MediaListItemCard 与 MediaFileGroupCard 仅对 JAV 显示且多选态隐藏', (
    tester,
  ) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    var cardTapped = 0;
    final javItem = _buildMediaItem(id: 1, movieNumber: 'IPX-777');
    final videoItem = _buildMediaItem(
      id: 2,
      kind: MediaListItemKind.video,
      movieNumber: null,
      title: '视频标题',
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: SingleChildScrollView(
        child: Column(
          children: [
            MediaListItemCard(
              item: javItem,
              mobile: false,
              onTap: () => cardTapped++,
            ),
            MediaListItemCard(item: videoItem, mobile: false),
            MediaFileGroupCard(
              items: <MediaListItemDto>[javItem],
              countLabel: '2 个版本',
              deleteLabel: '删除',
              mobile: false,
              onOpen: () => cardTapped++,
              onDelete: (_) {},
              selectedIds: null,
              onToggle: (_) {},
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('复制番号'), findsNWidgets(2));
    await tester.tap(find.byTooltip('复制番号').first);
    await tester.pump();
    expect(copiedTexts, const <String>['IPX-777']);
    expect(cardTapped, 0);
    await flushToast(tester);

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: SingleChildScrollView(
        child: Column(
          children: [
            MediaListItemCard(
              item: javItem,
              mobile: false,
              selectionMode: true,
            ),
            MediaFileGroupCard(
              items: <MediaListItemDto>[javItem],
              countLabel: '2 个版本',
              deleteLabel: '删除',
              mobile: false,
              onDelete: (_) {},
              selectedIds: const <int>{1},
              onToggle: (_) {},
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.byTooltip('复制番号'), findsNothing);
  });

  testWidgets('MediaPreviewDialog 仅对 JAV 项展示复制番号按钮', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/MIDV-444',
      body: const <String, dynamic>{
        'movie_number': 'MIDV-444',
        'title': '预览测试影片',
      },
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: const MediaPreviewDialog(
        item: MediaPreviewItem(
          imageUrl: '',
          fileName: 'frame.jpg',
          mediaId: 1,
          movieNumber: 'MIDV-444',
          thumbnailId: 1,
          offsetSeconds: 60,
          pointId: 10,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('复制番号'));
    await tester.pump();
    expect(copiedTexts, const <String>['MIDV-444']);
    await flushToast(tester);

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: const MediaPreviewDialog(
        item: MediaPreviewItem(
          imageUrl: '',
          fileName: 'frame.jpg',
          mediaId: 1,
          movieNumber: null,
          videoItemId: 12,
          thumbnailId: 1,
          offsetSeconds: 60,
          pointId: 11,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('复制番号'), findsNothing);
  });
}
