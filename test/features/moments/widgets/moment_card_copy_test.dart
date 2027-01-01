import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/features/moments/widgets/moment_cards.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

const _sampleMoment = MomentListItem(
  pointId: 1,
  mediaId: 1,
  movieNumber: 'CAWD-888',
  thumbnailId: 1,
  offsetSeconds: 120,
  image: null,
);

void main() {
  testWidgets('MomentCard 悬停与右键菜单均可复制番号，无动作回调时不挂菜单', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    var cardTapped = 0;

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 240,
            height: 135,
            child: MomentCard(
              key: const Key('interactive-moment'),
              item: _sampleMoment,
              onTap: () => cardTapped++,
              onPlay: () {},
            ),
          ),
          const SizedBox(width: 24),
          const SizedBox(
            width: 240,
            height: 135,
            child: MomentCard(key: Key('readonly-moment'), item: _sampleMoment),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('readonly-moment')),
        matching: find.byType(AppContextMenuTrigger),
      ),
      findsNothing,
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(
      tester.getCenter(find.byKey(const Key('interactive-moment'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('复制番号'));
    await tester.pump();
    expect(copiedTexts, const <String>['CAWD-888']);
    expect(cardTapped, 0);

    await tester.tap(
      find.byKey(const Key('interactive-moment')),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制番号'));
    await tester.pumpAndSettle();
    expect(copiedTexts, const <String>['CAWD-888', 'CAWD-888']);
    await flushToast(tester);
  });
}
