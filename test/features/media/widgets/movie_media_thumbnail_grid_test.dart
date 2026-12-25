import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/media/widgets/media_thumbnail_tab.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_grid.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  Future<void> pumpEmptyGrid(
    WidgetTester tester, {
    required MediaThumbnailGenerationState generationState,
    bool isMediaValid = true,
    bool allowRetry = true,
  }) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: MovieMediaThumbnailGrid(
        state: ThumbnailSectionState(
          thumbnails: const <MovieMediaThumbnailDto>[],
          isLoading: false,
          errorMessage: null,
          columns: 3,
          thumbnailGenerationState: generationState,
          isMediaValid: isMediaValid,
        ),
        columns: 3,
        onThumbnailTap: (_) {},
        onRetry: allowRetry ? () {} : null,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('pending 状态显示后台生成与任务中心引导文案', (tester) async {
    await pumpEmptyGrid(
      tester,
      generationState: MediaThumbnailGenerationState.pending,
    );
    expect(
      find.text('缩略图由后台定时生成，暂未就绪。可等待自动处理，或前往「任务中心」手动运行「媒体缩略图生成」后重新加载。'),
      findsOneWidget,
    );
    expect(find.text('重新加载'), findsOneWidget);
  });

  testWidgets('retryWait 状态显示后台自动重试引导文案', (tester) async {
    await pumpEmptyGrid(
      tester,
      generationState: MediaThumbnailGenerationState.retryWait,
    );
    expect(
      find.text('缩略图上次生成未成功，系统将在后台自动重试；也可前往「任务中心」手动运行「媒体缩略图生成」后重新加载。'),
      findsOneWidget,
    );
    expect(find.text('重新加载'), findsOneWidget);
  });

  testWidgets('terminal 状态显示前往媒体列表重试引导文案', (tester) async {
    await pumpEmptyGrid(
      tester,
      generationState: MediaThumbnailGenerationState.terminal,
    );
    expect(
      find.text('该媒体的缩略图生成失败，请前往「媒体管理 → 媒体列表」筛选「生成失败」后重试或重新生成。'),
      findsOneWidget,
    );
    expect(find.text('重新加载'), findsOneWidget);
  });

  testWidgets('unknown 与 succeeded 状态空列表仅显示暂无缩略图且不引导任务中心', (tester) async {
    for (final state in <MediaThumbnailGenerationState>[
      MediaThumbnailGenerationState.unknown,
      MediaThumbnailGenerationState.succeeded,
    ]) {
      await pumpEmptyGrid(tester, generationState: state);
      expect(find.text('暂无缩略图'), findsOneWidget);
      expect(find.textContaining('任务中心'), findsNothing);
    }
  });

  testWidgets('onRetry 为 null 时不渲染重新加载按钮', (tester) async {
    await pumpEmptyGrid(
      tester,
      generationState: MediaThumbnailGenerationState.unknown,
      allowRetry: false,
    );
    expect(find.text('暂无缩略图'), findsOneWidget);
    expect(find.text('重新加载'), findsNothing);
  });

  testWidgets('失效媒体无缩略图时显示失效提示并隐藏重新加载按钮', (tester) async {
    await pumpEmptyGrid(
      tester,
      generationState: MediaThumbnailGenerationState.pending,
      isMediaValid: false,
    );
    expect(find.text('该媒体文件已失效且暂无缩略图，无法生成'), findsOneWidget);
    expect(find.textContaining('任务中心'), findsNothing);
    expect(find.text('重新加载'), findsNothing);
  });

  testWidgets('MediaThumbnailTab 在 mediaId 为 null 时隐藏工具栏并展示无媒体提示', (
    tester,
  ) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: const MediaThumbnailTab(
        mediaId: null,
        thumbnailPreviewPresentation: AppAdaptiveModalVariant.dialog,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('暂无媒体资源，无法加载缩略图'), findsOneWidget);
    expect(find.text('重新加载'), findsNothing);
    expect(find.byIcon(Icons.schedule_rounded), findsNothing);
    expect(find.byIcon(Icons.grid_view_rounded), findsNothing);
    expect(find.byIcon(Icons.content_cut_rounded), findsNothing);
  });

  testWidgets('锁定跟随时仍允许手动滚轮浏览并在静置窗口后自动恢复跟随', (tester) async {
    final sessionStore = SessionStore.inMemory();
    final items = List<MovieMediaThumbnailDto>.generate(
      90,
      (index) => MovieMediaThumbnailDto(
        thumbnailId: index + 1,
        mediaId: 10,
        offsetSeconds: index * 10,
        image: const MovieImageDto(id: 1, origin: ''),
        width: 320,
        height: 180,
      ),
    );

    Widget buildGrid(int activeIndex) {
      return SizedBox(
        width: 360,
        height: 240,
        child: MovieMediaThumbnailGrid(
          state: ThumbnailSectionState(
            thumbnails: items,
            isLoading: false,
            errorMessage: null,
            columns: 3,
            activeIndex: activeIndex,
            isScrollLocked: true,
          ),
          columns: 3,
          onThumbnailTap: (_) {},
        ),
      );
    }

    await pumpWithProviders(
      tester,
      mobile: false,
      overrides: [sessionStoreProvider.overrideWithValue(sessionStore)],
      home: Center(child: buildGrid(0)),
    );
    await tester.pumpAndSettle();

    final scrollableFinder = find.byType(Scrollable);
    double currentOffset() =>
        tester.state<ScrollableState>(scrollableFinder).position.pixels;

    expect(currentOffset(), 0);

    // 锁定态下直接滚轮向下浏览：不再被 NeverScrollableScrollPhysics 锁死。
    final center = tester.getCenter(scrollableFinder);
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 260)),
    );
    await tester.pump();
    final manualOffset = currentOffset();
    expect(manualOffset, greaterThan(200));

    // 手动滚动后的 4s 浏览保护期内，播放进度推进不会立刻把滚动条拽回。
    await pumpWithProviders(
      tester,
      mobile: false,
      overrides: [sessionStoreProvider.overrideWithValue(sessionStore)],
      home: Center(child: buildGrid(45)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(currentOffset(), manualOffset);

    // 超过 4s 无手动滚动后，自动平滑滚回当前播放进度位置。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(currentOffset(), isNot(manualOffset));
    expect(currentOffset(), greaterThan(300));
  });

  testWidgets('markedThumbnailIds 中的缩略图显示已标记角标', (tester) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      overrides: [
        sessionStoreProvider.overrideWithValue(SessionStore.inMemory()),
      ],
      home: MovieMediaThumbnailGrid(
        state: ThumbnailSectionState(
          thumbnails: [
            for (final id in [1, 2])
              MovieMediaThumbnailDto(
                thumbnailId: id,
                mediaId: 10,
                offsetSeconds: id * 10,
                image: const MovieImageDto(id: 1, origin: ''),
              ),
          ],
          isLoading: false,
          errorMessage: null,
          columns: 2,
          markedThumbnailIds: const {2},
        ),
        columns: 2,
        onThumbnailTap: (_) {},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
  });
}
