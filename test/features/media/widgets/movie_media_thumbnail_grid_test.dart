import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_grid.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  Future<void> pumpEmptyGrid(
    WidgetTester tester, {
    required MediaThumbnailGenerationState generationState,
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
        ),
        columns: 3,
        onThumbnailTap: (_) {},
        onRetry: () {},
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
  });
}
