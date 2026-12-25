import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_progress_bar.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  MovieListItemDto buildMovie({
    String movieNumber = 'ABP-991',
    String title = '测试影片标题',
    int heat = 18500,
    bool isSubscribed = false,
    bool canPlay = false,
    int maxMediaWidth = 0,
    MovieWatchProgressDto? watchProgress,
    List<String> actorNames = const <String>[],
  }) {
    return MovieListItemDto(
      id: 1,
      movieNumber: movieNumber,
      title: title,
      coverImage: null,
      releaseDate: DateTime(2026, 10, 1),
      durationMinutes: 120,
      heat: heat,
      isSubscribed: isSubscribed,
      canPlay: canPlay,
      maxMediaWidth: maxMediaWidth,
      watchProgress: watchProgress,
      actorNames: actorNames,
    );
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    required MovieSummaryCard card,
    double width = 196,
    bool statsEnabled = true,
    bool settle = true,
    ThemeData? theme,
    AppPlatform platform = AppPlatform.desktop,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          statsFeaturesEnabledProvider.overrideWithValue(statsEnabled),
        ],
        child: AppPlatformScope(
          platform: platform,
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            theme: theme ?? buildSakuraDesktopThemeData(),
            home: Scaffold(
              body: Center(
                child: SizedBox(width: width, child: card),
              ),
            ),
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  group('MovieSummaryCard 状态压缩与展示', () {
    testWidgets('默认未订阅未入库未看时左上角无状态胶囊，右下角展示订阅按钮', (tester) async {
      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(),
          onTap: () {},
          subscription: (onTap: () {}, updating: false),
        ),
      );

      expect(find.byType(MovieStatusPill), findsNothing);
      expect(find.byType(MovieHeatBadge), findsOneWidget);
      expect(find.byType(MovieCardSubscribeButton), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(find.byType(AppCoverProgressBar), findsNothing);
    });

    testWidgets('普通可播与观看中：左上显示播放三角，底部显示进度条，不显示已看勾', (tester) async {
      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(
            canPlay: true,
            maxMediaWidth: 1920,
            watchProgress: MovieWatchProgressDto(
              mediaId: 1,
              positionSeconds: 3600,
              durationSeconds: 7200,
              lastWatchedAt: DateTime(2026, 12, 1),
              finished: false,
            ),
          ),
          onTap: () {},
          subscription: (onTap: () {}, updating: false),
        ),
      );

      expect(find.byType(MovieStatusPill), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(MovieStatusPill),
          matching: find.byIcon(Icons.play_arrow_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(MovieStatusPill),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsNothing,
      );
      expect(find.byType(AppCoverProgressBar), findsOneWidget);
    });

    testWidgets('4K/8K 与可播放三角、已看完合并在左上单颗胶囊中，且不再显示进度条', (tester) async {
      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(
            canPlay: true,
            maxMediaWidth: 3840,
            isSubscribed: true,
            watchProgress: MovieWatchProgressDto(
              mediaId: 2,
              positionSeconds: 7200,
              durationSeconds: 7200,
              lastWatchedAt: DateTime(2026, 12, 1),
              finished: true,
            ),
          ),
          onTap: () {},
          subscription: (onTap: () {}, updating: false),
        ),
      );

      final pill = find.byType(MovieStatusPill);
      expect(pill, findsOneWidget);
      expect(
        find.descendant(of: pill, matching: find.text('4K')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pill, matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: pill,
          matching: find.byIcon(Icons.play_arrow_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byType(AppCoverProgressBar), findsNothing);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    });

    testWidgets('左上状态胶囊与右上热度胶囊共用一致的深色光学玻璃外观与珊瑚红高亮图标色，仅已看不可播只显示对勾', (
      tester,
    ) async {
      AppMediaBadgeSurface surfaceOf(Finder parent) =>
          tester.widget<AppMediaBadgeSurface>(
            find.descendant(
              of: parent,
              matching: find.byType(AppMediaBadgeSurface),
            ),
          );
      Icon iconOf(Finder parent, IconData icon) => tester.widget<Icon>(
        find.descendant(of: parent, matching: find.byIcon(icon)),
      );

      final playableMovie = buildMovie(canPlay: true, maxMediaWidth: 1920);
      await pumpCard(
        tester,
        theme: buildSakuraDesktopThemeData(brightness: Brightness.light),
        card: MovieSummaryCard(movie: playableMovie, onTap: () {}),
      );
      final leftLight = surfaceOf(find.byType(MovieStatusPill));
      final rightLight = surfaceOf(find.byType(MovieHeatBadge));
      expect(leftLight.height, rightLight.height);
      expect(leftLight.rimColor, rightLight.rimColor);
      expect(leftLight.subtle, rightLight.subtle);
      final lightPlayColor = iconOf(
        find.byType(MovieStatusPill),
        Icons.play_arrow_rounded,
      ).color;
      final lightHeatColor = iconOf(
        find.byType(MovieHeatBadge),
        Icons.local_fire_department_rounded,
      ).color;
      expect(lightPlayColor, isNotNull);
      expect(lightPlayColor, lightHeatColor);

      await pumpCard(
        tester,
        theme: buildSakuraDesktopThemeData(brightness: Brightness.dark),
        card: MovieSummaryCard(movie: playableMovie, onTap: () {}),
      );
      final darkPlayColor = iconOf(
        find.byType(MovieStatusPill),
        Icons.play_arrow_rounded,
      ).color;
      final darkHeatColor = iconOf(
        find.byType(MovieHeatBadge),
        Icons.local_fire_department_rounded,
      ).color;
      expect(darkPlayColor, darkHeatColor);
      expect(darkPlayColor, isNot(lightPlayColor));

      await pumpCard(
        tester,
        theme: buildSakuraDesktopThemeData(brightness: Brightness.light),
        card: MovieSummaryCard(
          movie: buildMovie(
            canPlay: false,
            watchProgress: MovieWatchProgressDto(
              mediaId: 9,
              positionSeconds: 7200,
              durationSeconds: 7200,
              lastWatchedAt: DateTime(2026, 12, 1),
              finished: true,
            ),
          ),
          onTap: () {},
        ),
      );
      final leftWatchedOnly = surfaceOf(find.byType(MovieStatusPill));
      final rightWatchedOnly = surfaceOf(find.byType(MovieHeatBadge));
      expect(leftWatchedOnly.height, rightWatchedOnly.height);
      expect(leftWatchedOnly.rimColor, rightWatchedOnly.rimColor);
      expect(
        find.descendant(
          of: find.byType(MovieStatusPill),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(MovieStatusPill),
          matching: find.byIcon(Icons.play_arrow_rounded),
        ),
        findsNothing,
      );
    });

    testWidgets('移动端双列宽（172px）满载（8K + 已看 + 热度）顶部保持单行，极窄（110px）优雅折行不重叠', (
      tester,
    ) async {
      final fullMovie = buildMovie(
        canPlay: true,
        maxMediaWidth: 7680,
        heat: 96200,
        watchProgress: MovieWatchProgressDto(
          mediaId: 3,
          positionSeconds: 7200,
          durationSeconds: 7200,
          lastWatchedAt: DateTime(2026, 12, 1),
          finished: true,
        ),
      );
      await pumpCard(
        tester,
        width: 172,
        card: MovieSummaryCard(
          movie: fullMovie,
          rank: 1,
          trailingLabel: '总分 4.5',
          onTap: () {},
          subscription: (onTap: () {}, updating: false),
        ),
      );

      final statusTop = tester.getTopLeft(find.byType(MovieStatusPill)).dy;
      final heatTop = tester.getTopLeft(find.byType(MovieHeatBadge)).dy;
      expect(heatTop, statusTop);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('总分 4.5'), findsOneWidget);

      await pumpCard(
        tester,
        width: 110,
        card: MovieSummaryCard(
          movie: fullMovie,
          onTap: () {},
          subscription: (onTap: () {}, updating: false),
        ),
      );

      final narrowStatusBottom = tester
          .getBottomLeft(find.byType(MovieStatusPill))
          .dy;
      final narrowHeatTop = tester.getTopLeft(find.byType(MovieHeatBadge)).dy;
      expect(narrowHeatTop, greaterThan(narrowStatusBottom));
    });
  });

  group('MovieSummaryCard 交互与手势分流', () {
    testWidgets('点击右下角订阅按钮只触发订阅回调，不误触整卡打开详情', (tester) async {
      var cardTapped = 0;
      var subscribeTapped = 0;

      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(),
          onTap: () => cardTapped++,
          subscription: (onTap: () => subscribeTapped++, updating: false),
        ),
      );

      await tester.tap(find.byType(MovieCardSubscribeButton));
      await tester.pumpAndSettle();
      expect(subscribeTapped, 1);
      expect(cardTapped, 0);

      // 点击卡片上半部正常触发整卡点击，不误触订阅。
      final cardTopCenter =
          tester.getTopLeft(find.byType(MovieSummaryCard)) +
          const Offset(90, 80);
      await tester.tapAt(cardTopCenter);
      await tester.pumpAndSettle();
      expect(cardTapped, 1);
      expect(subscribeTapped, 1);
    });

    testWidgets('订阅更新中展示转圈并吸收点击，既不重复提交也不穿透进详情', (tester) async {
      var cardTapped = 0;
      var subscribeTapped = 0;

      await pumpCard(
        tester,
        settle: false,
        card: MovieSummaryCard(
          movie: buildMovie(),
          onTap: () => cardTapped++,
          subscription: (onTap: () => subscribeTapped++, updating: true),
        ),
      );

      expect(find.byType(AppInlineSpinner), findsOneWidget);
      await tester.tap(find.byType(MovieCardSubscribeButton));
      await tester.pump();
      expect(subscribeTapped, 0);
      expect(cardTapped, 0);
    });

    testWidgets('桌面悬停保持右下订阅按钮原位不动，悬停动作栏不再重复订阅按钮，且进度条保持可见', (tester) async {
      var cardTapped = 0;
      var subscribeTapped = 0;

      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(
            title: '仅悬停可见的动作栏测试标题',
            canPlay: true,
            isSubscribed: true,
            watchProgress: MovieWatchProgressDto(
              mediaId: 4,
              positionSeconds: 2000,
              durationSeconds: 7200,
              lastWatchedAt: DateTime(2026, 12, 1),
              finished: false,
            ),
          ),
          onTap: () => cardTapped++,
          subscription: (onTap: () => subscribeTapped++, updating: false),
          enableFeatureActions: true,
        ),
      );

      final beforeSubscribeRect = tester.getRect(
        find.byType(MovieCardSubscribeButton),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.byType(MovieSummaryCard)));
      await tester.pumpAndSettle();

      // 右下角订阅按钮保持原位不动，悬停动作栏不再出现重复心形，进度条仍可见。
      expect(find.byType(MovieCardSubscribeButton), findsOneWidget);
      expect(
        tester.getRect(find.byType(MovieCardSubscribeButton)),
        beforeSubscribeRect,
      );
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppCoverHoverActionBar),
          matching: find.byIcon(Icons.favorite_rounded),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AppCoverHoverActionBar),
          matching: find.byIcon(Icons.play_arrow_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byType(AppCoverProgressBar), findsOneWidget);

      // 指针直接移到右下角订阅按钮上，悬停面板仍保持展开，点击只触发订阅。
      await gesture.moveTo(
        tester.getCenter(find.byType(MovieCardSubscribeButton)),
      );
      await tester.pumpAndSettle();
      expect(find.text('仅悬停可见的动作栏测试标题'), findsOneWidget);
      expect(find.byType(AppCoverHoverActionBar), findsOneWidget);

      await tester.tap(find.byType(MovieCardSubscribeButton));
      await tester.pumpAndSettle();
      expect(subscribeTapped, 1);
      expect(cardTapped, 0);
    });

    testWidgets('多选模式隐藏左上状态胶囊与右下订阅按钮，点击整卡切换选中', (tester) async {
      var toggled = 0;
      var cardTapped = 0;
      var subscribeTapped = 0;

      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(canPlay: true, isSubscribed: true),
          onTap: () => cardTapped++,
          subscription: (onTap: () => subscribeTapped++, updating: false),
          selection: (selected: false, onToggle: () => toggled++),
        ),
      );

      expect(find.byType(MovieStatusPill), findsNothing);
      expect(find.byType(MovieCardSubscribeButton), findsNothing);

      await tester.tap(find.byType(MovieSummaryCard));
      await tester.pumpAndSettle();
      expect(toggled, 1);
      expect(cardTapped, 0);
      expect(subscribeTapped, 0);
    });

    testWidgets('收起态不预构造悬停面板文字，悬停展开后才按需构造', (tester) async {
      await pumpCard(
        tester,
        card: MovieSummaryCard(
          movie: buildMovie(title: '仅悬停可见的长标题'),
          onTap: () {},
        ),
      );

      expect(find.text('仅悬停可见的长标题'), findsNothing);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.byType(MovieSummaryCard)));
      await tester.pumpAndSettle();
      expect(find.text('仅悬停可见的长标题'), findsOneWidget);
    });
  });

  group('MovieSummarySliver 列表切换', () {
    late SessionStore sessionStore;

    setUp(() async {
      imageCache.clear();
      imageCache.clearLiveImages();
      debugRemoteImageOverrides.clear();
      sessionStore = SessionStore.inMemory();
      await sessionStore.saveBaseUrl('https://api.example.com');
    });

    tearDown(() {
      debugRemoteImageOverrides.clear();
      imageCache.clear();
      imageCache.clearLiveImages();
    });

    MovieListItemDto buildMovieWithCover({
      required String movieNumber,
      required String coverPath,
      bool isSubscribed = false,
    }) {
      return MovieListItemDto(
        id: movieNumber.hashCode,
        movieNumber: movieNumber,
        title: 'Title $movieNumber',
        coverImage: null,
        thinCoverImage: MovieImageDto(id: 1, origin: coverPath),
        releaseDate: DateTime(2026, 10, 1),
        durationMinutes: 120,
        heat: 100,
        isSubscribed: isSubscribed,
        canPlay: false,
      );
    }

    Future<void> pumpSliver(
      WidgetTester tester,
      List<MovieListItemDto> items,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            statsFeaturesEnabledProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            theme: buildSakuraDesktopThemeData(),
            home: Scaffold(
              body: SizedBox(
                width: 600,
                height: 600,
                child: CustomScrollView(
                  slivers: [MovieSummarySliver(items: items)],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('切换列表条目时新卡片先显示图片占位再加载封面，不残留上一部影片封面', (tester) async {
      final imageA = (await tester.runAsync(
        () => createTestImage(width: 4, height: 4),
      ))!;
      final imageB = (await tester.runAsync(
        () => createTestImage(width: 6, height: 6),
      ))!;
      final providerA = _TestCompletableImageProvider();
      final providerB = _TestCompletableImageProvider();
      debugRemoteImageOverrides['https://api.example.com/covers/a.jpg'] =
          providerA;
      debugRemoteImageOverrides['https://api.example.com/covers/b.jpg'] =
          providerB;

      await pumpSliver(tester, [
        buildMovieWithCover(movieNumber: 'ABP-001', coverPath: '/covers/a.jpg'),
      ]);
      providerA.complete(imageA);
      await tester.pumpAndSettle();

      expect(find.text('ABP-001'), findsOneWidget);
      expect(
        tester.widget<RawImage>(find.byType(RawImage)).image?.width,
        imageA.width,
      );

      // 切换成新影片 B（封面尚未返回）：应立刻切为占位，不展示 A 的封面。
      await pumpSliver(tester, [
        buildMovieWithCover(
          movieNumber: 'SSIS-002',
          coverPath: '/covers/b.jpg',
        ),
      ]);
      expect(find.text('SSIS-002'), findsOneWidget);
      expect(find.text('ABP-001'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('previous-image')),
        findsNothing,
      );
      expect(find.byType(RawImage), findsNothing);
      expect(find.byKey(const ValueKey<String>('placeholder')), findsOneWidget);

      providerB.complete(imageB);
      await tester.pumpAndSettle();
      expect(
        tester.widget<RawImage>(find.byType(RawImage)).image?.width,
        imageB.width,
      );
    });

    testWidgets('同槽位保持同一部影片仅更新状态时复用卡片且不闪回占位', (tester) async {
      final imageA = (await tester.runAsync(
        () => createTestImage(width: 4, height: 4),
      ))!;
      final providerA = _TestCompletableImageProvider();
      debugRemoteImageOverrides['https://api.example.com/covers/a.jpg'] =
          providerA;

      await pumpSliver(tester, [
        buildMovieWithCover(
          movieNumber: 'ABP-001',
          coverPath: '/covers/a.jpg',
          isSubscribed: false,
        ),
      ]);
      providerA.complete(imageA);
      await tester.pumpAndSettle();

      await pumpSliver(tester, [
        buildMovieWithCover(
          movieNumber: 'ABP-001',
          coverPath: '/covers/a.jpg',
          isSubscribed: true,
        ),
      ]);
      expect(find.byKey(const ValueKey<String>('placeholder')), findsNothing);
      expect(
        tester.widget<RawImage>(find.byType(RawImage)).image?.width,
        imageA.width,
      );
    });
  });

  group('MovieSummaryCard actorNames 与右键操作菜单', () {
    test(
      'MovieListItemDto.fromJson 解析 actor_names 且 clearWatchProgress 可清空进度',
      () {
        final parsed = MovieListItemDto.fromJson(const <String, dynamic>{
          'id': 1,
          'movie_number': 'ACT-001',
          'title': 'Actor Test',
          'actor_names': <String>[' 女优A ', '女优B'],
          'watch_progress': <String, dynamic>{
            'media_id': 1,
            'position_seconds': 60,
            'duration_seconds': 120,
            'finished': true,
          },
        });
        expect(parsed.actorNames, <String>['女优A', '女优B']);
        expect(parsed.watchProgress?.finished, isTrue);
        expect(parsed.copyWith(clearWatchProgress: true).watchProgress, isNull);
      },
    );

    testWidgets(
      '桌面端收起态不展示演员名、悬停后展示；移动端收起态展示且受 secondaryLabel 与 showActorNames 约束',
      (tester) async {
        final movie = buildMovie(actorNames: const <String>['女优甲', '女优乙']);

        await pumpCard(
          tester,
          platform: AppPlatform.desktop,
          card: MovieSummaryCard(movie: movie, onTap: () {}),
        );
        expect(find.text('女优甲、女优乙'), findsNothing);

        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await gesture.moveTo(tester.getCenter(find.byType(MovieSummaryCard)));
        await tester.pumpAndSettle();
        expect(find.text('女优甲、女优乙'), findsOneWidget);

        await pumpCard(
          tester,
          platform: AppPlatform.mobile,
          card: MovieSummaryCard(movie: movie, onTap: () {}),
        );
        expect(find.text('女优甲、女优乙'), findsOneWidget);

        await pumpCard(
          tester,
          platform: AppPlatform.mobile,
          card: MovieSummaryCard(
            movie: movie,
            secondaryLabel: '自定义副文案',
            onTap: () {},
          ),
        );
        expect(find.text('女优甲、女优乙'), findsNothing);
        expect(find.text('自定义副文案'), findsOneWidget);

        await pumpCard(
          tester,
          platform: AppPlatform.mobile,
          card: MovieSummaryCard(
            movie: movie,
            showActorNames: false,
            onTap: () {},
          ),
        );
        expect(find.text('女优甲、女优乙'), findsNothing);
      },
    );

    testWidgets('右键操作菜单展示片单/已看/磁力并保持订阅心形与已看事件广播', (tester) async {
      final bundle = await createTestApiBundle();
      addTearDown(bundle.dispose);
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/movies/ABP-991/collection-status',
        body: const <String, dynamic>{
          'movie_number': 'ABP-991',
          'is_collection': false,
        },
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/movies/ABP-991/watch-state',
        statusCode: 200,
        body: const <String, dynamic>{
          'movie_number': 'ABP-991',
          'state': 'watched',
        },
      );

      final receivedWatchEvents = <MovieWatchStateChange>[];
      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: Builder(
          builder: (context) {
            return Consumer(
              builder: (context, ref, _) {
                ref.listen(movieWatchStateEventsProvider, (_, next) {
                  if (next.value case final change?) {
                    receivedWatchEvents.add(change);
                  }
                });
                return ElevatedButton(
                  onPressed: () => requestMovieCollectionMenu(
                    context,
                    'ABP-991',
                    const Offset(100, 100),
                    isSubscribed: false,
                    isBlacklisted: false,
                    isWatched: false,
                    movieTitle: '测试影片',
                    mobile: false,
                  ),
                  child: const Text('open-menu'),
                );
              },
            );
          },
        ),
      );

      await tester.tap(find.text('open-menu'));
      await tester.pumpAndSettle();

      expect(find.text('订阅影片'), findsOneWidget);
      expect(find.text('加入片单'), findsOneWidget);
      expect(find.text('标记为已看'), findsOneWidget);
      expect(find.text('搜索资源'), findsOneWidget);

      await tester.tap(find.text('标记为已看'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('PUT', '/movies/ABP-991/watch-state'), 1);
      expect(receivedWatchEvents, hasLength(1));
      expect(receivedWatchEvents.single.movieNumber, 'ABP-991');
      expect(receivedWatchEvents.single.isWatched, isTrue);
    });

    testWidgets('桌面滚轮滚动卡片掠过静止指针时不触发悬停展开，停滚后移动指针立即展开', (tester) async {
      final movies = List<MovieListItemDto>.generate(
        12,
        (index) => buildMovie(
          movieNumber: 'SSIS-${100 + index}',
          title: '滚动测试标题-$index',
        ),
      );

      await pumpWithProviders(
        tester,
        mobile: false,
        home: Scaffold(
          body: SizedBox(
            width: 240,
            height: 320,
            child: ListView.builder(
              itemCount: movies.length,
              itemBuilder: (context, index) => SizedBox(
                height: 260,
                child: MovieSummaryCard(movie: movies[index], onTap: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: const Offset(10, 10));
      await tester.pump();

      // 先把鼠标放到列表外侧再移入第 0 张卡外空白，再放进列表并让滚轮把新卡推到静止指针下。
      final listCenter = tester.getCenter(find.byType(ListView));
      await gesture.moveTo(listCenter);
      await tester.pumpAndSettle();
      expect(find.text('滚动测试标题-0'), findsOneWidget);

      // 滚轮大幅下滚，使第 1 张卡片滑入静止指针位置：旧卡退出收起，新卡在滚动帧内不自动展开。
      tester.binding.handlePointerEvent(
        PointerScrollEvent(
          position: listCenter,
          scrollDelta: const Offset(0, 260),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('滚动测试标题-1'), findsNothing);

      // 停滚后用户微移鼠标，指针下的卡片立即正常展开悬停信息。
      await gesture.moveBy(const Offset(2, 0));
      await tester.pumpAndSettle();
      expect(find.text('滚动测试标题-1'), findsOneWidget);
    });
  });
}

class _TestCompletableImageProvider
    extends ImageProvider<_TestCompletableImageProvider> {
  final Completer<ImageInfo> _completer = Completer<ImageInfo>();

  void complete(ui.Image image) {
    if (!_completer.isCompleted) {
      _completer.complete(ImageInfo(image: image));
    }
  }

  @override
  Future<_TestCompletableImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<_TestCompletableImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _TestCompletableImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(_completer.future);
  }

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}
