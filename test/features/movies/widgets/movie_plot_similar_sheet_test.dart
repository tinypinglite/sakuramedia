import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_gallery.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_similar_sheet.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

const _similarPath = '/media/101/plot-similar-thumbnails';

Map<String, dynamic> _hit(
  int thumbnailId,
  int offset,
  double score, {
  int mediaId = 101,
}) => {
  'thumbnail_id': thumbnailId,
  'media_id': mediaId,
  'movie_id': 1,
  'movie_number': 'SSIS-001',
  'offset_seconds': offset,
  'score': score,
  'image': {'id': thumbnailId, 'origin': '/files/images/thumb-$offset.webp'},
};

Map<String, Object> _media(
  int id, {
  bool valid = true,
  int fileSizeBytes = 0,
}) => {
  'media_id': id,
  'play_url': valid ? '/media/$id/play/video.mp4' : '',
  'file_name': 'SSIS-001-$id.mp4',
  'file_size_bytes': fileSizeBytes,
  'valid': valid,
};

MovieDetailDto _movie(List<Map<String, Object>> media, {int plotId = 301}) =>
    MovieDetailDto.fromJson({
      'movie_number': 'SSIS-001',
      'plot_images': [
        {'id': plotId, 'origin': '/files/images/plot.jpg'},
      ],
      'media_items': media,
    });

void main() {
  late TestApiBundle bundle;

  setUp(() async => bundle = await createTestApiBundle());
  tearDown(() => bundle.dispose());

  Future<void> pumpGallery(
    WidgetTester tester,
    MovieDetailDto movie, {
    bool imageSearchEnabled = true,
  }) async {
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      physicalSize: const Size(1280, 860),
      overrides: [
        imageSearchEnabledProvider.overrideWithValue(imageSearchEnabled),
      ],
      home: MoviePlotGallery(
        movieNumber: movie.movieNumber,
        mobile: false,
        movie: movie,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpSheet(
    WidgetTester tester,
    MovieDetailDto movie,
    ValueChanged<({int mediaId, int offsetSeconds})?> onResult,
  ) async {
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: true,
      physicalSize: const Size(360, 800),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => onResult(
            await showMoviePlotSimilarThumbnailsSheet(
              context: context,
              movie: movie,
              plotImage: movie.plotImages.first,
              mobile: true,
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('从剧照预览打开相似画面，展示时间与相似度并可标记/取消标记', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _similarPath,
      body: [_hit(501, 625, 0.92)],
    );
    await pumpGallery(tester, _movie([_media(101)]));
    await tester.tap(find.byType(MoviePlotGallery));
    await tester.pumpAndSettle();
    await tester.tap(find.text('查找正片相似画面'));
    await tester.pumpAndSettle();

    expect(find.text('10:25'), findsOneWidget);
    expect(find.text('92.0%'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/media-points',
      statusCode: 201,
      body: const {'point_id': 77, 'media_id': 101, 'thumbnail_id': 501},
    );
    await tester.tap(find.byTooltip('添加标记'));
    await tester.pumpAndSettle();
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media-points/77',
      statusCode: 204,
      body: null,
    );
    await tester.tap(find.byTooltip('删除标记'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('添加标记'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('跳过失效媒体，失败可重试，点播放返回目标时间点', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _similarPath,
      statusCode: 500,
      body: const {
        'error': {'code': 'internal_error', 'message': '服务异常'},
      },
    );
    ({int mediaId, int offsetSeconds})? result;
    await pumpSheet(
      tester,
      _movie([_media(99, valid: false), _media(101)]),
      (value) => result = value,
    );
    expect(find.text('服务异常'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _similarPath,
      body: [_hit(808, 125, 0.88)],
    );
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppCoverCard));
    await tester.pumpAndSettle();
    expect(result, (mediaId: 101, offsetSeconds: 125));
  });

  testWidgets('多版本有效媒体支持切换并重新检索', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/101/plot-similar-thumbnails',
      body: [_hit(501, 60, 0.90, mediaId: 101)],
    );
    await pumpSheet(
      tester,
      _movie([
        _media(101, fileSizeBytes: 1024 * 1024 * 1024),
        _media(102, fileSizeBytes: 2 * 1024 * 1024 * 1024),
      ]),
      (_) {},
    );
    expect(find.text('01:00'), findsOneWidget);

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media/102/plot-similar-thumbnails',
      body: [_hit(601, 180, 0.95, mediaId: 102)],
    );
    await tester.tap(find.text('2 GB'));
    await tester.pumpAndSettle();
    expect(find.text('03:00'), findsOneWidget);
    expect(find.text('95.0%'), findsOneWidget);
  });

  testWidgets('无命中时展示空态', (tester) async {
    bundle.adapter.enqueueJson(method: 'GET', path: _similarPath, body: []);
    await pumpSheet(tester, _movie([_media(101)]), (_) {});
    expect(find.textContaining('未在当前媒体中找到相似画面'), findsOneWidget);
  });

  testWidgets('无有效媒体、关闭图搜或剧照无 ID 时菜单不提供查找正片相似画面', (tester) async {
    for (final (movie, imageSearchEnabled) in [
      (_movie([_media(101, valid: false)]), true),
      (_movie([_media(101)]), false),
      (_movie([_media(101)], plotId: 0), true),
    ]) {
      await pumpGallery(tester, movie, imageSearchEnabled: imageSearchEnabled);
      await tester.tapAt(
        tester.getCenter(find.byType(MoviePlotGallery)),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('查找正片相似画面'), findsNothing);
      expect(find.text('保存到本地'), findsOneWidget);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('桌面相似画面卡片底部角标置于收起层不遮挡悬停面板，且不可播放媒体仍展示角标与书签', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _similarPath,
      body: [_hit(501, 625, 0.92)],
    );
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      physicalSize: const Size(1280, 860),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showMoviePlotSimilarThumbnailsSheet(
            context: context,
            movie: _movie([_media(101)]),
            plotImage: _movie([_media(101)]).plotImages.first,
            mobile: false,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final card = tester.widget<AppCoverCard>(find.byType(AppCoverCard));
    expect(card.hoverEnabled, isTrue);
    expect(card.collapsedOverlay, isNotNull);
    expect(card.overlays, hasLength(1));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(AppCoverCard)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('播放'), findsOneWidget);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: _similarPath,
      body: [_hit(502, 125, 0.85)],
    );
    await pumpSheet(tester, _movie([_media(101, valid: true)].map((m) {
      return {...m, 'play_url': ''};
    }).toList()), (_) {});

    final nonPlayableCard = tester.widget<AppCoverCard>(
      find.byType(AppCoverCard),
    );
    expect(nonPlayableCard.hoverEnabled, isFalse);
    expect(find.text('02:05'), findsOneWidget);
    expect(find.text('85.0%'), findsOneWidget);
    expect(find.byTooltip('添加标记'), findsOneWidget);
  });
}
