import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_merge_playback_candidates.dart';
import 'package:sakuramedia/features/movies/widgets/movie_merge_playback_selector.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  final movie = _buildMovie();

  Future<void> pumpSelector(
    WidgetTester tester, {
    required Future<MovieMergePlaybackSubmission> Function(
      MovieMergePlaybackSelection selection,
    )
    onSubmit,
  }) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      physicalSize: const Size(720, 900),
      home: SizedBox(
        width: 640,
        height: 800,
        child: MovieMergePlaybackSelector(
          movie: movie,
          modeDescription: '将在应用内连续播放',
          onSubmit: onSubmit,
        ),
      ),
    );
  }

  test('只把同库至少两个可播放文件算作合并候选', () {
    expect(movieMergePlaybackLibraryIds(movie), <int>[1, 2]);
    expect(
      movieMergePlaybackLibraryIds(movie, supportedLibraryIds: const <int>{2}),
      <int>[2],
    );
  });

  testWidgets('按点击顺序编号、阻止跨媒体库选择并支持取消重排', (tester) async {
    await pumpSelector(
      tester,
      onSubmit: (selection) async =>
          MovieMergePlaybackSubmission.inApp(selection: selection),
    );

    expect(find.text('主媒体库'), findsOneWidget);
    expect(find.text('备用库'), findsOneWidget);

    await _tapKey(tester, 'movie-merge-playback-file-11');
    await _tapKey(tester, 'movie-merge-playback-file-12');
    _expectOrder(11, '1');
    _expectOrder(12, '2');

    // 跨库阻断
    await _tapKey(tester, 'movie-merge-playback-file-21');
    expect(
      find.byKey(const Key('movie-merge-playback-order-21')),
      findsNothing,
    );

    // 取消首个后剩余项重排为 1
    await _tapKey(tester, 'movie-merge-playback-file-11');
    expect(
      find.byKey(const Key('movie-merge-playback-order-11')),
      findsNothing,
    );
    _expectOrder(12, '1');

    // 清空后单文件库依然不可选
    await _tapKey(tester, 'movie-merge-playback-clear');
    await _tapKey(tester, 'movie-merge-playback-file-31');
    expect(
      find.byKey(const Key('movie-merge-playback-order-31')),
      findsNothing,
    );
  });

  testWidgets('提交选中媒体 ID 的顺序', (tester) async {
    List<int>? submitted;
    await pumpSelector(
      tester,
      onSubmit: (selection) async {
        submitted = selection.mediaIds;
        return MovieMergePlaybackSubmission.inApp(selection: selection);
      },
    );

    await _tapKey(tester, 'movie-merge-playback-file-12');
    await _tapKey(tester, 'movie-merge-playback-file-11');
    await _tapKey(tester, 'movie-merge-playback-submit');

    expect(submitted, <int>[12, 11]);
  });

  testWidgets('提交失败时保留选择并显示内联错误', (tester) async {
    await pumpSelector(
      tester,
      onSubmit: (_) async =>
          throw const MovieMergePlaybackSubmitException('分段规格不一致，无法合并'),
    );

    await _tapKey(tester, 'movie-merge-playback-file-11');
    await _tapKey(tester, 'movie-merge-playback-file-12');
    await _tapKey(tester, 'movie-merge-playback-submit');

    expect(find.text('分段规格不一致，无法合并'), findsOneWidget);
    expect(
      find.byKey(const Key('movie-merge-playback-order-11')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('movie-merge-playback-order-12')),
      findsOneWidget,
    );
  });
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void _expectOrder(int mediaId, String order) {
  expect(
    find.descendant(
      of: find.byKey(Key('movie-merge-playback-order-$mediaId')),
      matching: find.text(order),
    ),
    findsOneWidget,
  );
}

MovieDetailDto _buildMovie() {
  return MovieDetailDto(
    movieNumber: 'TEST-001',
    title: '多版本影片',
    seriesName: '',
    makerName: '',
    directorName: '',
    coverImage: null,
    releaseDate: null,
    durationMinutes: 120,
    heat: 0,
    isCollection: false,
    isSubscribed: false,
    canPlay: true,
    summary: '',
    thinCoverImage: null,
    plotImages: const <MovieImageDto>[],
    actors: const <MovieActorDto>[],
    tags: const <MovieTagDto>[],
    mediaItems: <MovieMediaItemDto>[
      _media(11, 1, '主媒体库', 'TEST-001-4K-CD1.mp4', resolution: '2160x3840'),
      _media(12, 1, '主媒体库', 'TEST-001-1080P-CD1.mp4'),
      _media(21, 2, '备用库', 'TEST-001-1080P-CD2.mp4'),
      _media(22, 2, '备用库', 'TEST-001-1080P-CD3.mp4'),
      _media(31, 3, '单文件库', 'TEST-001-only.mp4'),
    ],
    playlists: const <MoviePlaylistSummaryDto>[],
  );
}

MovieMediaItemDto _media(
  int mediaId,
  int libraryId,
  String libraryName,
  String fileName, {
  String resolution = '1080x1920',
}) {
  return MovieMediaItemDto(
    mediaId: mediaId,
    libraryId: libraryId,
    libraryName: libraryName,
    providerKey: 'local',
    playUrl: '/media/$mediaId/play/$fileName',
    resolution: resolution,
    fileName: fileName,
    fileSizeBytes: 800,
    durationSeconds: 600,
    valid: true,
    progress: null,
    points: const <MovieMediaPointDto>[],
  );
}
