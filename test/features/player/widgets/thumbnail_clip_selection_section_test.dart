import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/player/widgets/thumbnail_clip_selection_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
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

  ThumbnailSectionState nonEmptyState() => const ThumbnailSectionState(
    thumbnails: <MovieMediaThumbnailDto>[
      MovieMediaThumbnailDto(
        thumbnailId: 1,
        mediaId: 10,
        offsetSeconds: 5,
        image: MovieImageDto(id: 1, origin: ''),
      ),
    ],
    isLoading: false,
    errorMessage: null,
    columns: 3,
  );

  testWidgets(
    'shows desktop clip hint when enabled and persists dismissal on close tap',
    (tester) async {
      final store = InMemoryOnboardingStore();

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [onboardingStoreProvider.overrideWithValue(store)],
        home: SizedBox(
          width: 480,
          height: 500,
          child: ThumbnailClipSelectionSection(
            showUsageHint: true,
            state: nonEmptyState(),
            onThumbnailTap: (_) {},
            onRetry: () {},
            onColumnsChanged: (_) {},
            clipSelection: ThumbnailClipSelection(
              active: false,
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final hintFinder = find.byKey(const Key('player-thumbnail-usage-hint'));
      expect(hintFinder, findsOneWidget);

      final l10n = AppLocalizations.of(tester.element(hintFinder));
      expect(
        find.text(l10n.playerThumbnailUsageHintDesktopWithClip),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('player-thumbnail-usage-hint-close')),
      );
      await tester.pumpAndSettle();

      expect(hintFinder, findsNothing);
      expect(store.hasSeenPlayerThumbnailHint, isTrue);
    },
  );

  testWidgets(
    'shows mobile non-clip hint and persists dismissal when toggling clip mode',
    (tester) async {
      final nonClipStore = InMemoryOnboardingStore();

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: true,
        overrides: [onboardingStoreProvider.overrideWithValue(nonClipStore)],
        home: SizedBox(
          width: 360,
          height: 500,
          child: ThumbnailClipSelectionSection(
            showUsageHint: true,
            state: nonEmptyState(),
            onThumbnailTap: (_) {},
            onRetry: () {},
            onColumnsChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final hintFinder = find.byKey(const Key('player-thumbnail-usage-hint'));
      expect(hintFinder, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(hintFinder));
      expect(find.text(l10n.playerThumbnailUsageHintMobile), findsOneWidget);

      final clipStore = InMemoryOnboardingStore();
      var toggledCount = 0;

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [onboardingStoreProvider.overrideWithValue(clipStore)],
        home: SizedBox(
          width: 480,
          height: 500,
          child: ThumbnailClipSelectionSection(
            showUsageHint: true,
            state: nonEmptyState(),
            onThumbnailTap: (_) {},
            onRetry: () {},
            onColumnsChanged: (_) {},
            clipSelection: ThumbnailClipSelection(
              active: false,
              onToggleMode: () => toggledCount += 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(hintFinder, findsOneWidget);
      await tester.tap(find.byIcon(Icons.content_cut_rounded));
      await tester.pumpAndSettle();

      expect(toggledCount, 1);
      expect(hintFinder, findsNothing);
      expect(clipStore.hasSeenPlayerThumbnailHint, isTrue);
    },
  );

  testWidgets(
    'renders safely without ProviderScope when showUsageHint is false',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: sakuraDesktopThemeData,
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: SizedBox(
              width: 480,
              height: 500,
              child: ThumbnailClipSelectionSection(
                state: const ThumbnailSectionState(
                  thumbnails: <MovieMediaThumbnailDto>[],
                  isLoading: false,
                  errorMessage: null,
                  columns: 3,
                ),
                onThumbnailTap: (_) {},
                onRetry: () {},
                onColumnsChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('player-thumbnail-usage-hint')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('hides usage hint while thumbnails are still loading', (
    tester,
  ) async {
    final store = InMemoryOnboardingStore();

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      overrides: [onboardingStoreProvider.overrideWithValue(store)],
      home: SizedBox(
        width: 480,
        height: 500,
        child: ThumbnailClipSelectionSection(
          showUsageHint: true,
          state: ThumbnailSectionState(
            thumbnails: nonEmptyState().thumbnails,
            isLoading: true,
            errorMessage: null,
            columns: 3,
          ),
          onThumbnailTap: (_) {},
          onRetry: () {},
          onColumnsChanged: (_) {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('player-thumbnail-usage-hint')), findsNothing);
    expect(store.hasSeenPlayerThumbnailHint, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'renders neutral empty state without reload button when onRetry is omitted',
    (tester) async {
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: SizedBox(
          width: 480,
          height: 500,
          child: ThumbnailClipSelectionSection(
            state: const ThumbnailSectionState(
              thumbnails: <MovieMediaThumbnailDto>[],
              isLoading: false,
              errorMessage: null,
              columns: 3,
            ),
            onThumbnailTap: (_) {},
            onColumnsChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('暂无缩略图'), findsOneWidget);
      expect(find.text('重新加载'), findsNothing);
      expect(find.textContaining('任务中心'), findsNothing);
    },
  );
}
