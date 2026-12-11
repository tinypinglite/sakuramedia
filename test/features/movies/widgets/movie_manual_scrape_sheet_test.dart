import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_manual_scrape_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_manual_scrape_field_row.dart';
import 'package:sakuramedia/features/movies/widgets/movie_manual_scrape_sheet.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;

  setUp(() async {
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  Future<void> pumpSheet(
    WidgetTester tester, {
    required MovieDetailDto movie,
  }) async {
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      physicalSize: const Size(900, 800),
      home: Center(
        child: SizedBox(
          width: 680,
          height: 600,
          child: MovieManualScrapeSheet(movie: movie),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('加载所有启用源并按匹配优先排序，刮削后默认仅勾选缺失字段并支持留在弹窗内应用', (tester) async {
    final movie = _buildMovie(title: '原标题', summary: '');
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'fc2_src',
          'display_name': 'FC2',
          'matches_movie_number': false,
          'provided_fields': <String>['title'],
        },
        <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
          'matches_movie_number': true,
          'provided_fields': <String>['title', 'summary', 'tags'],
        },
      ],
    );

    await pumpSheet(tester, movie: movie);

    expect(find.text('DMM · 推荐'), findsOneWidget);
    expect(find.text('FC2'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      body: const <String, dynamic>{
        'preview_id': '11111111111111111111111111111111',
        'expires_at': '2026-12-13T13:00:00Z',
        'movie_number': 'SSIS-001',
        'queried_movie_number': 'SSIS-001',
        'source': <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
        },
        'available_fields': <String>['title', 'summary', 'tags'],
        'title': '新标题',
        'summary': '补全的简介内容',
        'tags': <String>['单体作品'],
        'actors': <Map<String, dynamic>>[],
        'plot_image_urls': <String>[],
        'cover_image_warning': '命中已知占位图',
        'failed_plot_image_count': 2,
      },
    );

    await tester.tap(find.byKey(const Key('manual-scrape-start-button')));
    await tester.pumpAndSettle();

    // 默认选中缺失的 summary 和 tags，不覆盖已有 title。
    expect(find.text('来源：DMM · 已选 2/3'), findsOneWidget);
    expect(find.text('应用所选字段（2）'), findsOneWidget);
    expect(find.textContaining('封面图未采用：命中已知占位图'), findsOneWidget);
    expect(find.textContaining('另有 2 张剧照'), findsOneWidget);

    // 勾选 title 变成 3 项，再取消 tags 变成 2 项（title + summary）。
    await tester.tap(find.byKey(const Key('manual-scrape-field-title')));
    await tester.pump();
    expect(find.text('应用所选字段（3）'), findsOneWidget);

    await tester.tap(find.byKey(const Key('manual-scrape-field-tags')));
    await tester.pump();
    expect(find.text('应用所选字段（2）'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/apply',
      body: const <String, dynamic>{
        'id': 1,
        'movie_number': 'SSIS-001',
        'title': '新标题',
        'summary': '补全的简介内容',
        'duration_minutes': 120,
        'is_collection': false,
        'is_subscribed': false,
        'can_play': false,
        'actors': <Map<String, dynamic>>[],
        'tags': <Map<String, dynamic>>[],
        'plot_images': <Map<String, dynamic>>[],
        'media_items': <Map<String, dynamic>>[],
        'playlists': <Map<String, dynamic>>[],
      },
    );

    await tester.tap(find.text('应用所选字段（2）'));
    await tester.pumpAndSettle();

    final applyRequest = bundle.adapter.requests.firstWhere(
      (request) => request.path == '/movies/SSIS-001/manual-scrape/apply',
    );
    expect(applyRequest.body, const <String, dynamic>{
      'preview_id': '11111111111111111111111111111111',
      'fields': <String>['title', 'summary'],
    });

    // 应用后留在弹窗中，可继续切换其他源刮削。
    expect(find.byType(MovieManualScrapeSheet), findsOneWidget);
    expect(
      find.byKey(const Key('manual-scrape-source-fc2_src')),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('未应用的预览在重新刮削与关闭时主动通知后端清理', (tester) async {
    final movie = _buildMovie(title: '原标题', summary: '原简介');
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'src_a',
          'display_name': 'Source A',
          'matches_movie_number': true,
          'provided_fields': <String>['title'],
        },
        <String, dynamic>{
          'plugin_id': 'src_b',
          'display_name': 'Source B',
          'matches_movie_number': true,
          'provided_fields': <String>['title'],
        },
      ],
    );

    await pumpSheet(tester, movie: movie);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      body: const <String, dynamic>{
        'preview_id': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        'expires_at': '2026-12-13T13:00:00Z',
        'movie_number': 'SSIS-001',
        'queried_movie_number': 'SSIS-001',
        'source': <String, dynamic>{
          'plugin_id': 'src_a',
          'display_name': 'Source A',
        },
        'available_fields': <String>['title'],
        'title': 'Title A',
        'actors': <Map<String, dynamic>>[],
        'tags': <String>[],
        'plot_image_urls': <String>[],
      },
    );
    await tester.tap(find.byKey(const Key('manual-scrape-start-button')));
    await tester.pumpAndSettle();

    // 切到 Source B 再搜，应丢弃 Source A 的预览。
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path:
          '/movies/SSIS-001/manual-scrape/previews/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      statusCode: 204,
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      body: const <String, dynamic>{
        'preview_id': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        'expires_at': '2026-12-13T13:00:00Z',
        'movie_number': 'SSIS-001',
        'queried_movie_number': 'SSIS-001',
        'source': <String, dynamic>{
          'plugin_id': 'src_b',
          'display_name': 'Source B',
        },
        'available_fields': <String>['title'],
        'title': 'Title B',
        'actors': <Map<String, dynamic>>[],
        'tags': <String>[],
        'plot_image_urls': <String>[],
      },
    );
    await tester.tap(find.byKey(const Key('manual-scrape-source-src_b')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('manual-scrape-start-button')));
    await tester.pumpAndSettle();

    expect(
      bundle.adapter.requests.any(
        (request) =>
            request.method == 'DELETE' &&
            request.path ==
                '/movies/SSIS-001/manual-scrape/previews/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      ),
      isTrue,
    );

    // 卸载弹窗时应丢弃未应用的 Source B 预览。
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path:
          '/movies/SSIS-001/manual-scrape/previews/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      statusCode: 204,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    expect(
      bundle.adapter.requests.any(
        (request) =>
            request.method == 'DELETE' &&
            request.path ==
                '/movies/SSIS-001/manual-scrape/previews/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      ),
      isTrue,
    );
  });

  testWidgets('支持自定义查询番号并展示预览失败重试', (tester) async {
    final movie = _buildMovie(title: '原标题', summary: '');
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
          'matches_movie_number': true,
          'provided_fields': <String>['title'],
        },
      ],
    );

    await pumpSheet(tester, movie: movie);

    await tester.enterText(find.byType(EditableText), 'SSIS-001-CUSTOM');
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      statusCode: 404,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'movie_metadata_not_found',
          'message': '该元数据来源未找到此影片',
        },
      },
    );

    await tester.tap(find.byKey(const Key('manual-scrape-start-button')));
    await tester.pumpAndSettle();

    expect(find.text('该元数据来源未找到此影片'), findsOneWidget);
    final previewReq = bundle.adapter.requests.firstWhere(
      (request) => request.path == '/movies/SSIS-001/manual-scrape/preview',
    );
    expect(previewReq.body, const <String, dynamic>{
      'plugin_id': 'dmm_src',
      'query_movie_number': 'SSIS-001-CUSTOM',
    });
  });

  testWidgets('无启用元数据插件时展示空态提示', (tester) async {
    final movie = _buildMovie(title: '原标题', summary: '');
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[],
    );

    await pumpSheet(tester, movie: movie);

    expect(find.textContaining('未启用任何元数据插件'), findsOneWidget);
  });

  testWidgets('移动端抽屉可正常打开并展示封面与剧照对比', (tester) async {
    final movie = _buildMovie(title: '原标题', summary: '原简介');
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
          'matches_movie_number': true,
          'provided_fields': <String>['cover_image', 'plot_images'],
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      body: const <String, dynamic>{
        'preview_id': 'cccccccccccccccccccccccccccccccc',
        'expires_at': '2026-12-13T13:00:00Z',
        'movie_number': 'SSIS-001',
        'queried_movie_number': 'SSIS-001',
        'source': <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
        },
        'available_fields': <String>['cover_image', 'plot_images'],
        'cover_image_url': '/files/images/manual_scrape_previews/c/cover.jpg',
        'plot_image_urls': <String>[
          '/files/images/manual_scrape_previews/c/plot-0.jpg',
          '/files/images/manual_scrape_previews/c/plot-1.jpg',
        ],
        'actors': <Map<String, dynamic>>[],
        'tags': <String>[],
      },
    );
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path:
          '/movies/SSIS-001/manual-scrape/previews/cccccccccccccccccccccccccccccccc',
      statusCode: 204,
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: true,
      physicalSize: const Size(390, 844),
      home: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => showMovieManualScrapeModal(
              context: context,
              movie: movie,
              mobile: true,
            ),
            child: const Text('打开手动刮削'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('打开手动刮削'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('movie-manual-scrape-drawer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('manual-scrape-start-button')));
    await tester.pumpAndSettle();

    expect(find.text('封面图'), findsOneWidget);
    expect(find.text('剧照'), findsOneWidget);
    expect(find.text('当前 0 张  →  刮削 2 张'), findsOneWidget);
    expect(find.text('应用所选字段（2）'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test('演员按主名与别名一对一匹配且发行日期不受 UTC 零点时区偏移影响', () {
    final movie = MovieDetailDto(
      id: 1,
      movieNumber: 'SSIS-001',
      title: '原标题',
      seriesName: '',
      makerName: '',
      directorName: '',
      coverImage: null,
      releaseDate: DateTime.utc(2025, 6, 15),
      durationMinutes: 120,
      heat: 0,
      isCollection: false,
      isSubscribed: false,
      canPlay: false,
      summary: '',
      thinCoverImage: null,
      plotImages: const <MovieImageDto>[],
      actors: const <MovieActorDto>[
        MovieActorDto(
          id: 10,
          name: '三上悠亜',
          aliasName: '三上悠亜 / 三上悠亚',
          apiDisplayName: '三上悠亚',
          gender: 1,
          isSubscribed: false,
          profileImage: null,
        ),
      ],
      tags: const <MovieTagDto>[],
      mediaItems: const <MovieMediaItemDto>[],
      playlists: const <MoviePlaylistSummaryDto>[],
    );
    const preview = MovieManualScrapePreviewDto(
      previewId: 'dddddddddddddddddddddddddddddddd',
      sourcePluginId: 'dmm_src',
      sourceDisplayName: 'DMM',
      availableFields: <MovieManualScrapeField>[
        MovieManualScrapeField.releaseDate,
        MovieManualScrapeField.actors,
      ],
      releaseDateText: '2025-06-15',
      actors: <MovieManualScrapeActorDto>[
        MovieManualScrapeActorDto(name: '三上悠亚'),
      ],
    );

    expect(
      resolveManualScrapeDiffStatus(
        field: MovieManualScrapeField.releaseDate,
        movie: movie,
        preview: preview,
      ),
      MovieManualScrapeDiffStatus.same,
    );
    expect(
      resolveManualScrapeDiffStatus(
        field: MovieManualScrapeField.actors,
        movie: movie,
        preview: preview,
      ),
      MovieManualScrapeDiffStatus.same,
    );
  });

  testWidgets('应用遇到预览过期 404 时清空失效预览且关闭不再重复发 DELETE', (tester) async {
    final movie = _buildMovie(title: '原标题', summary: '');
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/SSIS-001/manual-scrape/sources',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
          'matches_movie_number': true,
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/preview',
      body: const <String, dynamic>{
        'preview_id': 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee',
        'source': <String, dynamic>{
          'plugin_id': 'dmm_src',
          'display_name': 'DMM',
        },
        'available_fields': <String>['summary'],
        'summary': '新简介',
        'actors': <Map<String, dynamic>>[],
        'tags': <String>[],
        'plot_image_urls': <String>[],
      },
    );

    await pumpSheet(tester, movie: movie);
    await tester.tap(find.byKey(const Key('manual-scrape-start-button')));
    await tester.pumpAndSettle();
    expect(find.text('应用所选字段（1）'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/movies/SSIS-001/manual-scrape/apply',
      statusCode: 404,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'movie_manual_scrape_preview_not_found',
          'message': '手动刮削预览不存在或已过期',
        },
      },
    );
    await tester.tap(find.text('应用所选字段（1）'));
    await tester.pumpAndSettle();

    expect(find.text('应用所选字段（1）'), findsNothing);
    await tester.pump(const Duration(seconds: 4));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(
      bundle.adapter.requests.any((request) => request.method == 'DELETE'),
      isFalse,
    );
  });
}

MovieDetailDto _buildMovie({required String title, required String summary}) {
  return MovieDetailDto(
    id: 1,
    movieNumber: 'SSIS-001',
    title: title,
    seriesName: '',
    makerName: '',
    directorName: '',
    coverImage: null,
    releaseDate: DateTime(2025, 1, 1),
    durationMinutes: 120,
    heat: 0,
    isCollection: false,
    isSubscribed: false,
    canPlay: false,
    summary: summary,
    thinCoverImage: null,
    plotImages: const <MovieImageDto>[],
    actors: const <MovieActorDto>[],
    tags: const <MovieTagDto>[],
    mediaItems: const <MovieMediaItemDto>[],
    playlists: const <MoviePlaylistSummaryDto>[],
  );
}
