import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/widgets/rating_dimensions_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'empty state shows preset chips and tapping one opens prefilled create form',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-rating-dimensions',
        body: const <dynamic>[],
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const SizedBox(
          width: 460,
          child: RatingDimensionsDialog(),
        ),
      );
      await tester.pumpAndSettle();

      final dialogFinder = find.byType(RatingDimensionsDialog);
      final l10n = AppLocalizations.of(tester.element(dialogFinder));

      expect(find.text(l10n.ratingDimensionPresetLooks), findsOneWidget);
      expect(find.text(l10n.ratingDimensionPresetPhysique), findsOneWidget);
      expect(find.text(l10n.ratingDimensionPresetMainScene), findsOneWidget);

      await tester.tap(find.text(l10n.ratingDimensionPresetLooks));
      await tester.pumpAndSettle();

      final field = tester.widget<AppTextField>(find.byType(AppTextField));
      expect(field.controller?.text, l10n.ratingDimensionPresetLooks);
    },
  );

  testWidgets(
    'existing dimension names are filtered from preset chips inside create form',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-rating-dimensions',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': '颜值',
            'min_value': 1,
            'max_value': 5,
            'weight': 1,
            'has_scores': false,
          },
        ],
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const SizedBox(
          width: 460,
          child: RatingDimensionsDialog(),
        ),
      );
      await tester.pumpAndSettle();

      final dialogFinder = find.byType(RatingDimensionsDialog);
      final l10n = AppLocalizations.of(tester.element(dialogFinder));

      await tester.tap(find.text(l10n.movieWidgetAddDimension));
      await tester.pumpAndSettle();

      // 「颜值」已存在于列表行，不应再出现在快捷示例区。
      expect(
        find.descendant(
          of: find.byType(Wrap),
          matching: find.text(l10n.ratingDimensionPresetLooks),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(Wrap),
          matching: find.text(l10n.ratingDimensionPresetPhysique),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(Wrap),
          matching: find.text(l10n.ratingDimensionPresetMainScene),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'deleting the currently edited dimension closes the edit form',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-rating-dimensions',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': '颜值',
            'min_value': 1,
            'max_value': 5,
            'weight': 1,
            'has_scores': false,
          },
        ],
      );
      bundle.adapter.enqueueJson(
        method: 'DELETE',
        path: '/movie-rating-dimensions/1',
        statusCode: 204,
      );
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movie-rating-dimensions',
        body: const <dynamic>[],
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const SizedBox(
          width: 460,
          child: RatingDimensionsDialog(),
        ),
      );
      await tester.pumpAndSettle();

      final dialogFinder = find.byType(RatingDimensionsDialog);
      final l10n = AppLocalizations.of(tester.element(dialogFinder));

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(AppTextField), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.commonDelete));
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('DELETE', '/movie-rating-dimensions/1'), 1);
      expect(find.byType(AppTextField), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
