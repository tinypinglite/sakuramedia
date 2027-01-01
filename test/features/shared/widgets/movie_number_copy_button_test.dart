import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets('copyMovieNumber 去除首尾空白写入剪贴板并弹成功提示，空串忽略', (tester) async {
    final copiedTexts = installClipboardMock();

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Builder(
        builder: (context) => Column(
          children: [
            ElevatedButton(
              onPressed: () => copyMovieNumber(context, '  ABP-991  '),
              child: const Text('copy-valid'),
            ),
            ElevatedButton(
              onPressed: () => copyMovieNumber(context, '   '),
              child: const Text('copy-blank'),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('copy-blank'));
    await tester.pump();
    expect(copiedTexts, isEmpty);
    expect(find.textContaining('已复制'), findsNothing);

    await tester.tap(find.text('copy-valid'));
    await tester.pump();
    expect(copiedTexts, const <String>['ABP-991']);
    expect(find.text('已复制「ABP-991」'), findsOneWidget);
    await flushToast(tester);
  });

  testWidgets('copyMovieNumber 剪贴板写入失败时弹失败提示', (tester) async {
    installClipboardMock(fail: true);

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => copyMovieNumber(context, 'SSIS-321'),
          child: const Text('copy'),
        ),
      ),
    );

    await tester.tap(find.text('copy'));
    await tester.pump();
    expect(find.text('复制失败'), findsOneWidget);
    await flushToast(tester);
  });

  testWidgets('copyMovieNumber 在关闭弹层且禁用动画后仍正常显示提示', (tester) async {
    final copiedTexts = installClipboardMock();

    await pumpWithProviders(
      tester,
      mobile: false,
      wrap: (child) => MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(body: child),
      ),
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    copyMovieNumber(dialogContext, 'PRED-321');
                  },
                  child: const Text('pop-and-copy'),
                ),
              ],
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pop-and-copy'));
    await tester.pump();

    expect(copiedTexts, const <String>['PRED-321']);
    expect(find.text('已复制「PRED-321」'), findsOneWidget);
    await flushToast(tester);
  });

  testWidgets('MovieNumberCopyButton 空串隐藏、正常点击复制、骨架屏下跳过绘制', (tester) async {
    final copiedTexts = installClipboardMock();

    await pumpWithProviders(
      tester,
      mobile: false,
      home: const Column(
        children: [
          MovieNumberCopyButton(movieNumber: '   '),
          MovieNumberCopyButton(movieNumber: 'IPX-777'),
          AppSkeletonizer(
            enabled: true,
            child: MovieNumberCopyButton(movieNumber: 'SKELETON-1'),
          ),
        ],
      ),
    );

    final copyButtons = find.byTooltip('复制番号');
    expect(copyButtons, findsNWidgets(2));
    await tester.tap(copyButtons.first);
    await tester.pump();
    expect(copiedTexts, const <String>['IPX-777']);
    expect(find.text('已复制「IPX-777」'), findsOneWidget);

    final ignoredRender = tester.renderObject<RenderIgnoredSkeleton>(
      find.descendant(
        of: find.byType(AppSkeletonizer),
        matching: find.byWidgetPredicate((widget) => widget is Skeleton),
      ),
    );
    expect(ignoredRender.enabled, isTrue);
    // AppSkeletonizer 持续播放微光动画，不能用 pumpAndSettle。
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
  });
}
