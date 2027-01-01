import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_info_block.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';

import '../../../support/clipboard_test_helper.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

MovieDetailDto _buildMovieDetail({String movieNumber = 'ABP-991'}) =>
    MovieDetailDto(
      movieNumber: movieNumber,
      title: '测试影片标题',
      coverImage: null,
      releaseDate: DateTime(2026, 10, 1),
      durationMinutes: 120,
      heat: 100,
      isCollection: false,
      isSubscribed: false,
      canPlay: false,
      seriesName: '',
      makerName: '',
      directorName: '',
      summary: '',
      actors: const <MovieActorDto>[],
      tags: const <MovieTagDto>[],
      thinCoverImage: null,
      plotImages: const <MovieImageDto>[],
      mediaItems: const <MovieMediaItemDto>[],
      playlists: const <MoviePlaylistSummaryDto>[],
    );

void main() {
  testWidgets('MovieDetailInfoBlock 展示复制按钮并写入剪贴板，骨架态隐藏', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);

    final overrides = [
      statsFeaturesEnabledProvider.overrideWithValue(false),
      reviewFeaturesEnabledProvider.overrideWithValue(false),
    ];

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      overrides: overrides,
      home: MovieDetailInfoBlock(
        movieNumber: 'ABP-991',
        mobile: false,
        movie: _buildMovieDetail(movieNumber: 'ABP-991'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('复制番号'));
    await tester.pump();
    expect(copiedTexts, const <String>['ABP-991']);
    expect(find.text('已复制「ABP-991」'), findsOneWidget);
    await flushToast(tester);

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      overrides: overrides,
      home: MovieDetailInfoBlock(
        movieNumber: 'ABP-991',
        mobile: false,
        movie: _buildMovieDetail(movieNumber: 'ABP-991'),
        isPlaceholder: true,
      ),
    );
    await tester.pump();
    expect(find.byTooltip('复制番号'), findsNothing);
  });

  testWidgets('MovieSummaryCard 桌面悬停复制番号不误触整卡跳转', (tester) async {
    final copiedTexts = installClipboardMock();
    var cardTapped = 0;

    await pumpWithProviders(
      tester,
      mobile: false,
      overrides: [statsFeaturesEnabledProvider.overrideWithValue(false)],
      home: Center(
        child: SizedBox(
          width: 196,
          child: MovieSummaryCard(
            movie: MovieListItemDto(
              id: 1,
              movieNumber: 'SSIS-321',
              title: '卡片测试影片',
              coverImage: null,
              releaseDate: DateTime(2026, 10, 1),
              durationMinutes: 120,
              heat: 1000,
              isSubscribed: false,
              canPlay: false,
            ),
            onTap: () => cardTapped++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.byType(MovieSummaryCard)));
    await tester.pumpAndSettle();

    final hoverCopy = find.descendant(
      of: find.byType(AppCoverHoverActionBar),
      matching: find.byTooltip('复制番号'),
    );
    await tester.tap(hoverCopy);
    await tester.pump();
    expect(copiedTexts, const <String>['SSIS-321']);
    expect(cardTapped, 0);
    await flushToast(tester);
  });

  testWidgets('影片右键菜单支持复制番号', (tester) async {
    final copiedTexts = installClipboardMock();
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies/MIDE-555/collection-status',
      body: const <String, dynamic>{
        'movie_number': 'MIDE-555',
        'is_collection': false,
      },
    );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => requestMovieCollectionMenu(
            context,
            'MIDE-555',
            const Offset(100, 100),
            isSubscribed: false,
            mobile: false,
          ),
          child: const Text('open-menu'),
        ),
      ),
    );

    await tester.tap(find.text('open-menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制番号'));
    await tester.pumpAndSettle();
    expect(copiedTexts, const <String>['MIDE-555']);
    await flushToast(tester);
  });
}
