import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/widgets/clip_actions_panel.dart';
import 'package:sakuramedia/features/clips/widgets/clip_grid_card.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';

MediaClipDto _buildClip({String? movieNumber = 'PRED-321'}) => MediaClipDto(
  clipId: 1,
  mediaId: 1,
  movieNumber: movieNumber,
  title: '精彩片段',
  startOffsetSeconds: 10,
  endOffsetSeconds: 30,
  durationSeconds: 20,
  fileSizeBytes: 1024,
  coverImage: null,
  streamUrl: '/clips/1.mp4',
  createdAt: DateTime(2026, 10, 1),
);

void main() {
  testWidgets('ClipActionsPanel 关闭弹层后仍正常写入剪贴板并弹提示', (tester) async {
    final copiedTexts = installClipboardMock();

    await pumpWithProviders(
      tester,
      mobile: true,
      wrap: (child) => MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(body: child),
      ),
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => showClipActions(
            context,
            clip: _buildClip(movieNumber: 'PRED-321'),
            onPlay: () {},
          ),
          child: const Text('open-clip'),
        ),
      ),
    );

    await tester.tap(find.text('open-clip'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('复制番号'));
    await tester.pump();
    expect(copiedTexts, const <String>['PRED-321']);
    expect(find.text('已复制「PRED-321」'), findsOneWidget);
    await flushToast(tester);
  });

  testWidgets('ClipGridCard 右键菜单可复制番号，无动作回调时不挂上下文菜单', (tester) async {
    final copiedTexts = installClipboardMock();

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 240,
            height: 135,
            child: ClipGridCard(
              key: const Key('interactive-clip'),
              clip: _buildClip(movieNumber: 'CLIP-001'),
              onTap: () {},
              onPlay: () {},
            ),
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 240,
            height: 135,
            child: ClipGridCard(
              key: const Key('readonly-clip'),
              clip: _buildClip(movieNumber: 'CLIP-002'),
              onTap: () {},
            ),
          ),
        ],
      ),
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('readonly-clip')),
        matching: find.byType(AppContextMenuTrigger),
      ),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const Key('interactive-clip')),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    expect(find.text('复制番号'), findsOneWidget);
    await tester.tap(find.text('复制番号'));
    await tester.pumpAndSettle();
    expect(copiedTexts, const <String>['CLIP-001']);
    await flushToast(tester);
  });
}
