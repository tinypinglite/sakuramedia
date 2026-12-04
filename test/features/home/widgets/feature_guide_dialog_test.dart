import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/home/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/home/widgets/feature_guide_dialog.dart';
import 'package:sakuramedia/features/movies/widgets/rating_dimensions_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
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
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movie-rating-dimensions',
      body: const <dynamic>[],
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'renders all 7 cards, shows enabled badge, and opens RatingDimensionsDialog safely',
    (tester) async {
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [
          imageSearchEnabledProvider.overrideWith((ref) => true),
        ],
        home: Builder(
          builder: (context) => Center(
            child: AppButton(
              label: 'open-guide',
              onPressed: () => showFeatureGuideDialog(context, mobile: false),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-guide'));
      await tester.pumpAndSettle();

      final modalFinder = find.byKey(const Key('feature-guide-modal'));
      expect(modalFinder, findsOneWidget);

      final l10n = AppLocalizations.of(tester.element(modalFinder));
      expect(
        find.byKey(const Key('feature-guide-card-image-search')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('feature-guide-card-moments')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('feature-guide-card-clips')), findsOneWidget);
      expect(
        find.byKey(const Key('feature-guide-card-subscriptions')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('feature-guide-card-playlists')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('feature-guide-card-ratings')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('feature-guide-card-videos')),
        findsOneWidget,
      );

      expect(find.text(l10n.featureGuideStatusEnabled), findsOneWidget);
      expect(find.text(l10n.featureGuideActionTryNow), findsOneWidget);

      await tester.tap(find.text(l10n.moviePageDimensionManage));
      await tester.pumpAndSettle();

      expect(modalFinder, findsNothing);
      expect(find.byType(RatingDimensionsDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shows not-configured state when image search disabled and localizes wiki URL',
    (tester) async {
      final openedUris = <Uri>[];

      Future<void> verifyLocale(Locale locale, String expectedUrl) async {
        await pumpWithProviders(
          tester,
          bundle: bundle,
          mobile: false,
          locale: locale,
          overrides: [
            imageSearchEnabledProvider.overrideWith((ref) => false),
            externalUrlOpenerProvider.overrideWithValue((uri) async {
              openedUris.add(uri);
              return true;
            }),
          ],
          home: Builder(
            builder: (context) => Center(
              child: AppButton(
                label: 'open-guide',
                onPressed: () => showFeatureGuideDialog(context, mobile: false),
              ),
            ),
          ),
        );

        await tester.tap(find.text('open-guide'));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(
          tester.element(find.byKey(const Key('feature-guide-modal'))),
        );
        expect(find.text(l10n.featureGuideStatusNotConfigured), findsOneWidget);
        expect(find.text(l10n.imageSearchOpenAdvancedSettings), findsOneWidget);

        await tester.tap(find.byKey(const Key('feature-guide-full-wiki-button')));
        await tester.pumpAndSettle();
        expect(openedUris.last.toString(), expectedUrl);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }

      await verifyLocale(
        const Locale('zh'),
        'https://tinypinglite.github.io/sakuramedia/zh-CN/manual/',
      );
      await verifyLocale(
        const Locale('en'),
        'https://tinypinglite.github.io/sakuramedia/manual/',
      );
    },
  );

  testWidgets(
    'moments docs links to manual/collections and mobile cards request overview tabs',
    (tester) async {
      final openedUris = <Uri>[];
      final container = ProviderContainer(
        overrides: [
          ...bundle.riverpodOverrides(),
          externalUrlOpenerProvider.overrideWithValue((uri) async {
            openedUris.add(uri);
            return true;
          }),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/launcher',
        routes: [
          GoRoute(
            path: '/launcher',
            builder: (context, _) => Scaffold(
              body: Center(
                child: AppButton(
                  label: 'open-guide',
                  onPressed: () => showFeatureGuideDialog(context, mobile: true),
                ),
              ),
            ),
          ),
          GoRoute(
            path: mobileOverviewPath,
            builder: (_, _) => const Scaffold(body: Text('overview-target')),
          ),
        ],
      );
      addTearDown(router.dispose);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        AppSurfaceRuntime.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          child: UncontrolledProviderScope(
            container: container,
            child: AppPlatformScope(
              platform: AppPlatform.mobile,
              child: MaterialApp.router(
                theme: sakuraMobileThemeData,
                locale: const Locale('zh'),
                localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
                routerConfig: router,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> verifyOverviewCardTap({
        required Key cardKey,
        required String buttonText,
        required int expectedTab,
      }) async {
        router.go('/launcher');
        await tester.pumpAndSettle();
        await tester.tap(find.text('open-guide'));
        await tester.pumpAndSettle();

        final button = find.descendant(
          of: find.byKey(cardKey),
          matching: find.text(buttonText),
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(router.routeInformationProvider.value.uri.path, mobileOverviewPath);
        expect(container.read(mobileOverviewTabRequestProvider), expectedTab);
      }

      await tester.tap(find.text('open-guide'));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byKey(const Key('feature-guide-modal'))),
      );
      final momentsDocs = find.descendant(
        of: find.byKey(const Key('feature-guide-card-moments')),
        matching: find.text(l10n.featureGuideDocsAction),
      );
      await tester.ensureVisible(momentsDocs);
      await tester.pumpAndSettle();
      await tester.tap(momentsDocs);
      await tester.pumpAndSettle();
      expect(
        openedUris.last.toString(),
        'https://tinypinglite.github.io/sakuramedia/zh-CN/manual/collections',
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await verifyOverviewCardTap(
        cardKey: const Key('feature-guide-card-playlists'),
        buttonText: l10n.featureGuideActionOpenPlaylists,
        expectedTab: kMobileOverviewTabPlaylists,
      );
      await verifyOverviewCardTap(
        cardKey: const Key('feature-guide-card-moments'),
        buttonText: l10n.featureGuideActionOpenMoments,
        expectedTab: kMobileOverviewTabMoments,
      );
      await verifyOverviewCardTap(
        cardKey: const Key('feature-guide-card-clips'),
        buttonText: l10n.featureGuideActionOpenClips,
        expectedTab: kMobileOverviewTabClips,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
