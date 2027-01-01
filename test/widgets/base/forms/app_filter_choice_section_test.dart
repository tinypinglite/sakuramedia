import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets(
    'renders single-row segmented control when 2-6 items fit container width',
    (tester) async {
      const labels = <String>['JavDB', 'JavBus', 'DMM', 'FC2'];
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 436,
              child: AppFilterChoiceSection<String>(
                title: '来源',
                items: [
                  for (final label in labels)
                    AppSegmentedItem<String>(value: label, label: label),
                ],
                selected: 'JavBus',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 700),
      );

      expect(find.byType(AppSegmentedControl<String>), findsOneWidget);
      expect(find.byType(AppFilterChip), findsNothing);
      expect(find.byType(SingleChildScrollView), findsNothing);
      for (final label in labels) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
      }
    },
  );

  testWidgets(
    'handles single item without horizontal scroll when fitting and wraps when overflowing',
    (tester) async {
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: AppFilterChoiceSection<String>(
                title: '来源',
                items: const [
                  AppSegmentedItem<String>(value: 'a', label: 'JavDB'),
                ],
                selected: 'a',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 700),
      );

      expect(find.byType(AppFilterChip), findsNothing);
      expect(find.byType(SingleChildScrollView), findsNothing);

      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 80,
              child: AppFilterChoiceSection<String>(
                title: '来源',
                items: const [
                  AppSegmentedItem<String>(
                    value: 'a',
                    label: 'VeryLongSingleOptionLabel',
                  ),
                ],
                selected: 'a',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 700),
      );

      expect(find.byType(AppFilterChip), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsNothing);
    },
  );

  testWidgets(
    'wraps into AppFilterChip rows without horizontal scroll when options exceed width',
    (tester) async {
      const labels = <String>['JavDB', 'JavRanking', 'JavLibrary', 'MissAV'];
      final emitted = <String>[];
      var selected = 'JavRanking';

      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 264,
              child: StatefulBuilder(
                builder: (context, setState) => AppFilterChoiceSection<String>(
                  title: '来源',
                  items: [
                    for (final label in labels)
                      AppSegmentedItem<String>(
                        key: Key('source-$label'),
                        value: label,
                        label: label,
                      ),
                  ],
                  selected: selected,
                  onChanged: (next) {
                    emitted.add(next);
                    setState(() => selected = next);
                  },
                ),
              ),
            ),
          ),
        ),
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 700),
      );

      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(AppFilterChip), findsNWidgets(labels.length));

      final rowTops = <double>{};
      for (final label in labels) {
        final textFinder = find.text(label);
        expect(textFinder, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(textFinder);
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: '$label should render completely without ellipsis',
        );
        rowTops.add(tester.getTopLeft(textFinder).dy.roundToDouble());
      }
      expect(rowTops.length, greaterThan(1));

      await tester.tap(find.byKey(const Key('source-JavRanking')));
      await tester.pumpAndSettle();
      expect(emitted, isEmpty);

      await tester.tap(find.byKey(const Key('source-MissAV')));
      await tester.pumpAndSettle();
      expect(emitted, const <String>['MissAV']);
      expect(
        tester
            .widget<AppFilterChip>(find.widgetWithText(AppFilterChip, 'MissAV'))
            .selected,
        isTrue,
      );
    },
  );

  testWidgets('wraps into AppFilterChip rows when option count exceeds 6', (
    tester,
  ) async {
    const labels = <String>['A', 'B', 'C', 'D', 'E', 'F', 'G'];
    await pumpWithProviders(
      tester,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 436,
            child: AppFilterChoiceSection<String>(
              title: '周期',
              items: [
                for (final label in labels)
                  AppSegmentedItem<String>(value: label, label: label),
              ],
              selected: 'A',
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      theme: buildSakuraDesktopThemeData(),
      physicalSize: const Size(1100, 700),
    );

    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.byType(AppFilterChip), findsNWidgets(labels.length));
  });

  testWidgets(
    'disables wrapped chips when enabled is false or isLoading is true',
    (tester) async {
      const labels = <String>['A', 'B', 'C', 'D', 'E', 'F', 'G'];
      final emitted = <String>[];

      for (final (enabled, isLoading) in const [(false, false), (true, true)]) {
        await pumpWithProviders(
          tester,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 436,
                child: AppFilterChoiceSection<String>(
                  title: '周期',
                  items: [
                    for (final label in labels)
                      AppSegmentedItem<String>(value: label, label: label),
                  ],
                  selected: 'A',
                  enabled: enabled,
                  isLoading: isLoading,
                  onChanged: emitted.add,
                ),
              ),
            ),
          ),
          theme: buildSakuraDesktopThemeData(),
          physicalSize: const Size(1100, 700),
        );

        final chips = tester.widgetList<AppFilterChip>(
          find.byType(AppFilterChip),
        );
        expect(chips.every((chip) => !chip.enabled), isTrue);
        await tester.tap(find.text('B'), warnIfMissed: false);
        await tester.pump();
      }
      expect(emitted, isEmpty);
    },
  );
}
