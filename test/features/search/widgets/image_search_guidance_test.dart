import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/search/pages/image_search_page.dart';
import 'package:sakuramedia/features/search/widgets/top_bar_search_actions.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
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
    'TopBarSearchActions keeps image-search icon when disabled and navigates to guide page without file picker',
    (tester) async {
      String? pushedLocation;
      final router = GoRouter(
        initialLocation: desktopMoviesPath,
        routes: <RouteBase>[
          GoRoute(
            path: desktopMoviesPath,
            builder: (_, _) => const Scaffold(
              body: Center(
                child: TopBarSearchActions(currentPath: desktopMoviesPath),
              ),
            ),
          ),
          GoRoute(
            path: desktopImageSearchPath,
            builder: (_, state) {
              pushedLocation = state.uri.toString();
              return const Scaffold(body: Text('image-search-guide-dest'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...bundle.riverpodOverrides(),
            imageSearchEnabledProvider.overrideWith((ref) => false),
          ],
          child: AppSurfaceRuntime.wrap(
            brightnessResolver: Theme.maybeBrightnessOf,
            child: AppPlatformScope(
              platform: AppPlatform.desktop,
              child: MaterialApp.router(
                routerConfig: router,
                theme: sakuraDesktopThemeData,
                locale: const Locale('zh'),
                localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.image_search_outlined), findsOneWidget);
      expect(find.byIcon(Icons.text_fields_rounded), findsNothing);

      await tester.tap(find.byIcon(Icons.image_search_outlined));
      await tester.pumpAndSettle();

      expect(pushedLocation, desktopImageSearchPath);
      expect(find.text('image-search-guide-dest'), findsOneWidget);
    },
  );

  testWidgets(
    'ImageSearchContent renders FeatureEmptyGuide in disabled state',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'GET',
        path: '/status/capabilities',
        body: const <String, dynamic>{
          'movie_similarity': true,
          'image_search': false,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const ImageSearchContent(surfaceColor: Colors.transparent),
      );
      await tester.pumpAndSettle();

      final guideFinder = find.byType(FeatureEmptyGuide);
      expect(guideFinder, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(guideFinder));
      expect(find.text(l10n.imageSearchDisabledTitle), findsOneWidget);
      expect(find.textContaining(l10n.imageSearchGuideIntro), findsOneWidget);
      expect(find.text(l10n.imageSearchOpenAdvancedSettings), findsOneWidget);
    },
  );

  testWidgets(
    'ImageSearchContent renders FeatureEmptyGuide in idle state when enabled',
    (tester) async {
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: ImageSearchContent(
          surfaceColor: Colors.transparent,
          imagePicker: (_) async => null,
        ),
      );
      await tester.pumpAndSettle();

      final guideFinder = find.byType(FeatureEmptyGuide);
      expect(guideFinder, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(guideFinder));
      expect(find.text(l10n.imageSearchIdleGuideTitle), findsOneWidget);
      expect(find.text(l10n.imageSearchGuideHighlightImage), findsOneWidget);
    },
  );
}
