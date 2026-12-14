import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sakuramedia/app/app.dart';
import 'package:sakuramedia/app/appearance_store.dart';
import 'package:sakuramedia/app/demo/demo_banner.dart';
import 'package:sakuramedia/app/demo/demo_http_client_adapter.dart';
import 'package:sakuramedia/app/demo/demo_state.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/language_store.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/app_update_check_provider.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/clips/data/clips_api.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_api.dart';
import 'package:sakuramedia/features/media/data/media_api.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/playlists/data/playlists_api.dart';
import 'package:sakuramedia/features/search/data/image_search_api.dart';
import 'package:sakuramedia/features/videos/data/video_collections_api.dart';
import 'package:sakuramedia/theme/app_theme_color.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

class _NoOpUpdateCheck extends AppUpdateCheck {
  @override
  AppUpdateCheckState build() => AppUpdateCheckState.initial;
}

void main() {
  late DemoState state;
  late SessionStore sessionStore;
  late ApiClient apiClient;
  late String currentLang;

  setUp(() async {
    currentLang = 'zh-CN';
    state = DemoState();
    sessionStore = SessionStore.inMemory();
    await sessionStore.saveBaseUrl('https://tinypinglite.github.io/sakuramedia/demo');
    await sessionStore.saveTokens(
      accessToken: 'demo-token',
      refreshToken: 'demo-refresh',
      expiresAt: DateTime.utc(2035),
    );
    apiClient = ApiClient(
      sessionStore: sessionStore,
      languageProvider: () => currentLang,
    );
    final adapter = DemoHttpClientAdapter(
      state: state,
      basePathPrefix: '/sakuramedia/demo',
    );
    apiClient.rawDio.httpClientAdapter = adapter;
    apiClient.rawRefreshDio.httpClientAdapter = adapter;
  });

  tearDown(() {
    apiClient.dispose();
    sessionStore.dispose();
  });

  test('serves bilingual movies, playable external URLs and real thumbnails', () async {
    final moviesApi = MoviesApi(apiClient: apiClient);
    final mediaApi = MediaApi(apiClient: apiClient);

    final zhDetail = await moviesApi.getMovieDetail(movieNumber: 'SKR-042');
    expect(zhDetail.title, '海街夏夜');
    expect(zhDetail.canPlay, isTrue);
    expect(zhDetail.mediaItems, isNotEmpty);
    expect(
      zhDetail.mediaItems.first.playUrl,
      startsWith('https://archive.org/download/Tears-of-Steel/'),
    );

    final thumbs = await mediaApi.getMediaThumbnails(
      mediaId: zhDetail.mediaItems.first.mediaId,
    );
    expect(thumbs.length, 48);
    expect(thumbs.first.offsetSeconds, 15);
    expect(thumbs.first.image.origin, '/demo-assets/thumbs/tos/15.webp');

    currentLang = 'en';
    final enDetail = await moviesApi.getMovieDetail(movieNumber: 'SKR-042');
    expect(enDetail.title, 'Summer Night by the Sea');
  });

  test('supports live Moment creation, Clip creation, progress update and reset', () async {
    final mediaApi = MediaApi(apiClient: apiClient);
    final clipsApi = ClipsApi(apiClient: apiClient);

    final thumbs = await mediaApi.getMediaThumbnails(mediaId: 101);
    final created = await mediaApi.createMediaPointWithStatus(
      mediaId: 101,
      thumbnailId: thumbs[3].thumbnailId,
    );
    expect(created.created, isTrue);
    expect(created.point.offsetSeconds, 60);

    final duplicate = await mediaApi.createMediaPointWithStatus(
      mediaId: 101,
      thumbnailId: thumbs[3].thumbnailId,
    );
    expect(duplicate.created, isFalse);
    expect(duplicate.point.pointId, created.point.pointId);

    final clip = await clipsApi.createClip(
      mediaId: 101,
      startThumbnailId: thumbs[3].thumbnailId,
      endThumbnailId: thumbs[7].thumbnailId,
      title: 'Live Demo Clip',
    );
    expect(clip.title, 'Live Demo Clip');
    expect(clip.startOffsetSeconds, 60);
    expect(clip.endOffsetSeconds, 120);
    expect(clip.durationSeconds, 60);

    final progress = await mediaApi.updateMediaProgress(
      mediaId: 101,
      positionSeconds: 300,
    );
    expect(progress.lastPositionSeconds, 300);

    state.reset();
    final pointsAfterReset = await mediaApi.getMediaPoints(mediaId: 101);
    expect(
      pointsAfterReset.any((p) => p.pointId == created.point.pointId),
      isFalse,
    );
  });

  test('evaluates download selection policy dry-run preview live', () async {
    final policyApi = DownloadSelectionPolicyApi(apiClient: apiClient);
    final initial = await policyApi.getPolicy();
    expect(initial.version, 3);

    final preview = await policyApi.preview(
      movieNumber: 'SKR-042',
      rules: initial.rules.copyWith(
        minSeeders: 30,
        excludedTerms: const <String>['VR', 'Uncensored'],
      ),
    );
    expect(preview.rawCandidateCount, 6);
    expect(preview.eligibleCandidateCount, 2);
    expect(preview.selectedSourceUri, isNotNull);
    expect(preview.candidates.first.title, contains('4K'));
  });

  test('streams SSE online movie import and serves playlists, videos & image search', () async {
    final moviesApi = MoviesApi(apiClient: apiClient);
    final playlistsApi = PlaylistsApi(apiClient: apiClient);
    final videoCollectionsApi = VideoCollectionsApi(apiClient: apiClient);
    final imageSearchApi = ImageSearchApi(apiClient: apiClient);

    final updates = await moviesApi
        .searchOnlineMoviesStream(movieNumber: 'DEMO-777')
        .toList();
    expect(updates.last.isComplete, isTrue);
    expect(updates.last.results.single.movieNumber, 'DEMO-777');

    final playlists = await playlistsApi.getPlaylists();
    expect(playlists.length, greaterThanOrEqualTo(4));
    final smartMovies = await playlistsApi.getPlaylistMovies(playlistId: 12);
    expect(smartMovies.items, isNotEmpty);

    final collectionVideos = await videoCollectionsApi.getCollectionItems(
      collectionId: 1,
      includePlayUrl: true,
    );
    expect(collectionVideos.items.length, 4);
    expect(collectionVideos.items.first.playUrl, startsWith('https://'));

    final searchSession = await imageSearchApi.createTextSession(text: 'bridge');
    expect(searchSession.items, isNotEmpty);
    expect(searchSession.items.first.image.origin, startsWith('/demo-assets/thumbs/'));
  });

  testWidgets('boots MyApp with DemoModeOverlay onto overview without layout errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final onboarding = InMemoryOnboardingStore()
      ..markPerformanceHintSeen()
      ..markMovieSubscriptionHintSeen()
      ..markActorSubscriptionHintSeen()
      ..markPlayerThumbnailHintSeen();

    await tester.pumpWidget(
      MyApp(
        platformOverride: AppPlatform.desktop,
        sessionStore: sessionStore,
        appearanceStore: InMemoryAppearanceStore(
          const AppearanceSettings(
            themeMode: ThemeMode.light,
            themeColor: AppThemeColor.crimson,
            surfaceStyle: AppSurfaceStyle.flat,
            windowVibrancy: false,
          ),
        ),
        languageStore: InMemoryLanguageStore(AppLanguage.zhCN),
        onboardingStore: onboarding,
        providerOverrides: <Override>[
          apiClientProvider.overrideWithValue(apiClient),
          appUpdateCheckProvider.overrideWith(_NoOpUpdateCheck.new),
          appPackageInfoLoaderProvider.overrideWithValue(
            () async => PackageInfo(
              appName: 'SakuraMedia',
              packageName: 'sakuramedia.demo',
              version: '0.18.0-demo',
              buildNumber: '180',
              buildSignature: '',
            ),
          ),
        ],
        appOverlayBuilder: (context, child) =>
            DemoModeOverlay(onReset: state.reset, child: child),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('在线体验'), findsOneWidget);
  });
}
