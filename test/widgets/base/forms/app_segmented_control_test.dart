import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets(
    'auto layout keeps equal widths when all 2-6 items fit equal slots',
    (tester) async {
      const labels = <String>['AA', 'BB', 'CC'];
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: AppSegmentedControl<int>(
                items: <AppSegmentedItem<int>>[
                  for (var index = 0; index < labels.length; index++)
                    AppSegmentedItem<int>(value: index, label: labels[index]),
                ],
                selected: 0,
                layout: AppSegmentedLayout.auto,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
        theme: sakuraMobileThemeData,
        physicalSize: const Size(390, 844),
      );

      expect(find.byType(SingleChildScrollView), findsNothing);
      final segmentBoxes = <double>[
        for (var index = 0; index < labels.length; index++)
          tester.getSize(find.byKey(ValueKey<Object>(index))).width,
      ];
      expect(segmentBoxes[0], closeTo(segmentBoxes[1], 0.5));
      expect(segmentBoxes[1], closeTo(segmentBoxes[2], 0.5));
    },
  );

  testWidgets(
    'auto layout uses proportional widths when unequal 2-6 items fit in total',
    (tester) async {
      const labels = <String>['A', 'B', 'LongLabel123'];
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: AppSegmentedControl<int>(
                items: <AppSegmentedItem<int>>[
                  for (var index = 0; index < labels.length; index++)
                    AppSegmentedItem<int>(value: index, label: labels[index]),
                ],
                selected: 2,
                layout: AppSegmentedLayout.auto,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
        theme: sakuraMobileThemeData,
        physicalSize: const Size(390, 844),
      );

      expect(find.byType(SingleChildScrollView), findsNothing);
      for (final label in labels) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: '$label should fit without ellipsis',
        );
      }
      expect(
        tester.getSize(find.byKey(const ValueKey<Object>(2))).width,
        greaterThan(
          tester.getSize(find.byKey(const ValueKey<Object>(0))).width,
        ),
      );
    },
  );

  testWidgets(
    'auto layout falls back to horizontal scroll when 2-6 items exceed container width',
    (tester) async {
      const labels = <String>[
        'All',
        'Subscribed',
        'Not subscribed',
        'Playable',
      ];
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 358,
              child: AppSegmentedControl<int>(
                items: <AppSegmentedItem<int>>[
                  for (var index = 0; index < labels.length; index++)
                    AppSegmentedItem<int>(value: index, label: labels[index]),
                ],
                selected: 2,
                layout: AppSegmentedLayout.auto,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
        theme: sakuraMobileThemeData,
        physicalSize: const Size(390, 844),
      );

      expect(find.byType(SingleChildScrollView), findsOneWidget);
      for (final label in labels) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: '$label should not truncate inside scrollable fallback',
        );
      }
    },
  );
}
