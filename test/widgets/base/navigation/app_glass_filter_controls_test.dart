import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AppGlassSegmentedStrip switches value and skips same value', (
    tester,
  ) async {
    final emitted = <String>[];
    var selected = 'a';

    await pumpWithProviders(
      tester,
      mobile: false,
      home: StatefulBuilder(
        builder: (context, setState) => AppGlassSegmentedStrip<String>(
          selected: selected,
          items: const [
            AppSegmentedItem(key: Key('seg-a'), value: 'a', label: '全部'),
            AppSegmentedItem(key: Key('seg-b'), value: 'b', label: '未加入合集'),
          ],
          onChanged: (next) {
            emitted.add(next);
            setState(() => selected = next);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('seg-a')));
    await tester.pumpAndSettle();
    expect(emitted, isEmpty);

    await tester.tap(find.byKey(const Key('seg-b')));
    await tester.pumpAndSettle();
    expect(emitted, const ['b']);
  });

  testWidgets('AppGlassFilterPill renders badge count when positive', (
    tester,
  ) async {
    var tapped = 0;

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppGlassFilterPill(
            label: '更多',
            icon: Icons.tune_rounded,
            active: true,
            badgeCount: 2,
            showChevron: true,
            onTap: () => tapped += 1,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('更多'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more_rounded), findsOneWidget);

    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });

  testWidgets(
    'AppGlassFilterPill and AppGlassHeaderButton show long desktop labels without truncation',
    (tester) async {
      const longBoardLabel = 'JavLibrary 月度 TOP100';
      const longActionLabel = 'Subscription rules & settings';

      await pumpWithProviders(
        tester,
        mobile: false,
        home: AppGlassListHeader(
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppGlassFilterPill(
                label: longBoardLabel,
                showChevron: true,
                onTap: () {},
              ),
            ],
          ),
          trailing: AppGlassHeaderGroup(
            children: [
              AppGlassHeaderButton(
                icon: Icons.tune_rounded,
                label: longActionLabel,
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in const [longBoardLabel, longActionLabel]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: '$label should render completely without ellipsis',
        );
      }
    },
  );

  testWidgets(
    'AppGlassFilterPopoverPill opens compact width popover and closes on action',
    (tester) async {
      await pumpWithProviders(
        tester,
        mobile: false,
        home: AppGlassFilterPopoverPill(
          key: const Key('popover-pill'),
          label: '状态',
          width: AppGlassPopover.compactWidth,
          contentBuilder: (context, close) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(key: Key('compact-content-marker'), height: 40),
              TextButton(onPressed: close, child: const Text('应用')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('popover-pill')));
      await tester.pumpAndSettle();

      final marker = find.byKey(const Key('compact-content-marker'));
      expect(marker, findsOneWidget);
      expect(
        tester.getSize(marker).width,
        lessThanOrEqualTo(AppGlassPopover.compactWidth),
      );

      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
      expect(marker, findsNothing);
    },
  );

  testWidgets(
    'AppGlassActiveFilterBar hides when empty and triggers remove/reset',
    (tester) async {
      final removed = <String>[];
      var resetCount = 0;

      await pumpWithProviders(
        tester,
        mobile: false,
        home: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppGlassActiveFilterBar(chips: []),
            AppGlassActiveFilterBar(
              chips: [
                AppGlassActiveFilterChip(
                  key: const Key('chip-fc2'),
                  label: 'FC2',
                  onRemove: () => removed.add('fc2'),
                ),
              ],
              onResetAll: () => resetCount += 1,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chip-fc2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chip-fc2')));
      await tester.pumpAndSettle();
      expect(removed, const ['fc2']);

      await tester.tap(find.text('重置'));
      await tester.pumpAndSettle();
      expect(resetCount, 1);
    },
  );

  testWidgets(
    'AppGlassInlineSearchField does not autofocus and clears on clear tap',
    (tester) async {
      final changed = <String>[];
      final submitted = <String>[];

      await pumpWithProviders(
        tester,
        mobile: false,
        home: AppGlassInlineSearchField(
          key: const Key('inline-search'),
          value: '',
          hintText: '搜索文件名',
          onChanged: changed.add,
          onSubmitted: submitted.add,
        ),
      );
      await tester.pumpAndSettle();

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isFalse);

      await tester.enterText(find.byType(EditableText), 'ABP-123');
      await tester.pumpAndSettle();
      expect(changed, const ['ABP-123']);

      await tester.tap(find.byTooltip('清空'));
      await tester.pumpAndSettle();
      expect(changed.last, '');
      expect(submitted.last, '');
    },
  );

  testWidgets(
    'AppGlassListHeader places trailingMeta left of trailing and renders secondaryBar',
    (tester) async {
      await pumpWithProviders(
        tester,
        mobile: false,
        home: AppGlassListHeader(
          leading: const Text('左侧筛选'),
          trailingMeta: const AppGlassHeaderMetaText(label: '128 部'),
          trailing: AppGlassHeaderGroup(
            children: [
              AppGlassHeaderButton(
                icon: Icons.check_circle_outline,
                label: '选择',
                onTap: () {},
              ),
            ],
          ),
          secondaryBar: const Text('次级摘要'),
        ),
      );
      await tester.pumpAndSettle();

      final metaRect = tester.getRect(find.text('128 部'));
      final actionRect = tester.getRect(find.text('选择'));
      final leadingRect = tester.getRect(find.text('左侧筛选'));
      final secondaryRect = tester.getRect(find.text('次级摘要'));

      expect(leadingRect.right, lessThan(metaRect.left));
      expect(metaRect.right, lessThan(actionRect.left));
      expect(secondaryRect.top, greaterThan(leadingRect.bottom));
    },
  );

  testWidgets(
    'AppGlassListHeader aligns trailingMeta and trailing to the right when leading is null',
    (tester) async {
      await pumpWithProviders(
        tester,
        mobile: false,
        home: AppGlassListHeader(
          trailingMeta: const AppGlassHeaderMetaText(label: '42 部'),
          trailing: AppGlassHeaderGroup(
            children: [
              AppGlassHeaderButton(
                icon: Icons.sort_rounded,
                label: '排序',
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final metaRect = tester.getRect(find.text('42 部'));
      final actionRect = tester.getRect(find.text('排序'));

      expect(metaRect.left, greaterThan(600));
      expect(metaRect.right, lessThan(actionRect.left));
    },
  );
}
