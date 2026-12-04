import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/pages/rated_movies_page.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movie-rating-dimensions',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movies',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 24,
        'total': 0,
      },
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'shows empty guide on unfiltered default state and no-matches message when filtered',
    (tester) async {
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const RatedMoviesPage(mobile: false),
      );
      await tester.pumpAndSettle();

      final pageFinder = find.byType(RatedMoviesPage);
      final l10n = AppLocalizations.of(tester.element(pageFinder));

      expect(find.byType(FeatureEmptyGuide), findsOneWidget);
      expect(find.text(l10n.moviePageEmptyNoMatches), findsNothing);

      await tester.tap(find.text(l10n.filterPillStatus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(MovieStatusFilter.playable.labelWith(l10n)));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.byType(FeatureEmptyGuide), findsNothing);
      expect(find.text(l10n.moviePageEmptyNoMatches), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
