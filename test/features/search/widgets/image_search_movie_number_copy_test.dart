import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_actions.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_card.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

const _sampleItem = ImageSearchResultItemDto(
  thumbnailId: 1,
  mediaId: 1,
  movieId: 1,
  movieNumber: 'STARS-123',
  offsetSeconds: 30,
  score: 0.95,
  image: MovieImageDto(id: 1, origin: ''),
);

void main() {
  testWidgets('ImageSearchResultCard 悬停动作栏复制番号不误触整卡跳转', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    var cardTapped = 0;

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Center(
        child: SizedBox(
          width: 240,
          height: 135,
          child: ImageSearchResultCard(
            item: _sampleItem,
            onTap: () => cardTapped++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.byType(ImageSearchResultCard)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('复制番号'));
    await tester.pump();
    expect(copiedTexts, const <String>['STARS-123']);
    expect(cardTapped, 0);
    await flushToast(tester);
  });

  testWidgets('ImageSearchResultActions 右键菜单支持复制番号', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/1/points',
      body: const <dynamic>[],
    );

    const actions = ImageSearchResultActions(mobile: false);
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Consumer(
        builder: (context, ref, _) => ElevatedButton(
          onPressed: () => actions.showContextMenu(
            context,
            ref,
            _sampleItem,
            const Offset(120, 120),
          ),
          child: const Text('open-menu'),
        ),
      ),
    );

    await tester.tap(find.text('open-menu'));
    await tester.pumpAndSettle();

    expect(find.text('复制番号'), findsOneWidget);
    await tester.tap(find.text('复制番号'));
    await tester.pumpAndSettle();
    expect(copiedTexts, const <String>['STARS-123']);
    await flushToast(tester);
  });
}
