import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/widgets/movie_playlist_pickers.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_glass_search_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

const _initialPlaylists = <MoviePlaylistSummaryDto>[
  MoviePlaylistSummaryDto(
    id: 1,
    name: '稍后再看',
    kind: PlaylistKind.custom,
    isSystem: false,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/playlists',
      body: <Map<String, dynamic>>[
        _playlistJson(
          id: 1,
          name: '稍后再看',
          kind: PlaylistKind.custom,
          movieCount: 3,
        ),
        _playlistJson(
          id: 2,
          name: '最近播放',
          kind: PlaylistKind.recentlyPlayed,
          movieCount: 9,
        ),
        _playlistJson(
          id: 3,
          name: '收藏夹',
          kind: PlaylistKind.favorites,
          movieCount: 5,
        ),
        _playlistJson(
          id: 4,
          name: '我的列表',
          kind: PlaylistKind.custom,
          movieCount: 2,
        ),
      ],
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets('filters system playlists, searches and toggles membership', (
    tester,
  ) async {
    bundle.adapter.setFallbackJson(
      method: 'DELETE',
      path: '/playlists/1/movies/ABC-001',
      statusCode: 204,
    );
    bundle.adapter.setFallbackJson(
      method: 'PUT',
      path: '/playlists/3/movies/ABC-001',
      statusCode: 204,
    );

    await _openPicker(
      tester,
      bundle: bundle,
      mobile: false,
      onOpen: (context) => showMoviePlaylistPickerDialog(
        context,
        movieNumber: 'ABC-001',
        initialPlaylists: _initialPlaylists,
        presentation: AppAdaptiveModalVariant.dialog,
      ),
    );

    expect(find.byType(AppDesktopDialog), findsOneWidget);
    expect(find.text('稍后再看'), findsOneWidget);
    expect(find.text('收藏夹'), findsOneWidget);
    expect(find.text('最近播放'), findsNothing);
    expect(find.text('3 部'), findsOneWidget);
    expect(find.text('已选 1'), findsOneWidget);

    expect(find.byType(AppGlassSearchField), findsNothing);
    await tester.tap(find.widgetWithIcon(AppIconButton, Icons.search_rounded));
    await _pumpFrames(tester);
    expect(find.byType(AppGlassSearchField), findsOneWidget);
    expect(find.text('已选 1'), findsNothing);

    await tester.enterText(find.byType(AppGlassSearchField), '收藏');
    await _pumpFrames(tester);
    expect(find.text('稍后再看'), findsNothing);
    expect(find.text('收藏夹'), findsOneWidget);

    await tester.tap(find.widgetWithIcon(AppIconButton, Icons.search_rounded));
    await _pumpFrames(tester);
    expect(find.byType(AppGlassSearchField), findsNothing);
    expect(find.text('已选 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppPickerIosRow, '稍后再看'));
    await _pumpFrames(tester);
    expect(bundle.adapter.hitCount('DELETE', '/playlists/1/movies/ABC-001'), 1);
    expect(find.text('已选 0'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppPickerIosRow, '收藏夹'));
    await _pumpFrames(tester);
    expect(bundle.adapter.hitCount('PUT', '/playlists/3/movies/ABC-001'), 1);
    expect(find.text('已选 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'bottom drawer uses drawer surface and rolls back failed remove',
    (tester) async {
      bundle.adapter.setFallbackJson(
        method: 'DELETE',
        path: '/playlists/1/movies/ABC-001',
        statusCode: 500,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'playlist_unavailable',
            'message': '播放列表服务不可用',
          },
        },
      );

      await _openPicker(
        tester,
        bundle: bundle,
        mobile: true,
        onOpen: (context) => showMoviePlaylistPickerDialog(
          context,
          movieNumber: 'ABC-001',
          initialPlaylists: _initialPlaylists,
          presentation: AppAdaptiveModalVariant.drawer,
        ),
      );

      expect(find.byType(AppBottomDrawerSurface), findsOneWidget);
      expect(find.byType(AppDesktopDialog), findsNothing);

      await tester.tap(find.widgetWithText(AppPickerIosRow, '稍后再看'));
      await _pumpFrames(tester);
      expect(
        bundle.adapter.hitCount('DELETE', '/playlists/1/movies/ABC-001'),
        1,
      );
      expect(find.text('已选 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'target picker filters targets, searches, and excludes current playlist',
    (tester) async {
      PlaylistDto? picked;
      await _openPicker(
        tester,
        bundle: bundle,
        mobile: false,
        onOpen: (context) async {
          picked = await showMoviePlaylistTargetPicker(
            context,
            excludedPlaylistId: 1,
          );
        },
      );

      expect(find.widgetWithText(AppPickerIosRow, '稍后再看'), findsNothing);
      expect(find.widgetWithText(AppPickerIosRow, '最近播放'), findsNothing);
      expect(find.widgetWithText(AppPickerIosRow, '收藏夹'), findsOneWidget);
      expect(find.widgetWithText(AppPickerIosRow, '我的列表'), findsOneWidget);

      await tester.enterText(find.byType(AppGlassSearchField), '我的');
      await _pumpFrames(tester);
      expect(find.widgetWithText(AppPickerIosRow, '收藏夹'), findsNothing);
      expect(find.widgetWithText(AppPickerIosRow, '我的列表'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppPickerIosRow, '我的列表'));
      await _pumpFrames(tester);

      expect(picked?.id, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'target picker creates a playlist and returns it as the selected target',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/playlists',
        statusCode: 201,
        body: _playlistJson(id: 9, name: '新列表', kind: PlaylistKind.custom),
      );
      PlaylistDto? picked;

      await _openPicker(
        tester,
        bundle: bundle,
        mobile: false,
        onOpen: (context) async {
          picked = await showMoviePlaylistTargetPicker(context);
        },
      );

      await tester.tap(find.widgetWithText(AppPickerIosRow, '新建播放列表并加入'));
      await _pumpFrames(tester);
      await tester.enterText(
        find
            .descendant(
              of: find.byType(CollectionEditorDialog<PlaylistDto>),
              matching: find.byType(AppTextField),
            )
            .first,
        '新列表',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(CollectionEditorDialog<PlaylistDto>),
          matching: find.widgetWithText(AppButton, '创建'),
        ),
      );
      await _pumpFrames(tester);

      expect(picked?.id, 9);
      expect(bundle.adapter.hitCount('POST', '/playlists'), 1);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _openPicker(
  WidgetTester tester, {
  required TestApiBundle bundle,
  required bool mobile,
  required void Function(BuildContext context) onOpen,
}) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: mobile,
    home: Builder(
      builder: (context) => Center(
        child: TextButton(
          key: const Key('open-movie-playlist-picker'),
          onPressed: () => onOpen(context),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-movie-playlist-picker')));
  await _pumpFrames(tester);
}

Map<String, dynamic> _playlistJson({
  required int id,
  required String name,
  required String kind,
  int movieCount = 2,
}) {
  final isSystem = kind != PlaylistKind.custom;
  return <String, dynamic>{
    'id': id,
    'name': name,
    'kind': kind,
    'description': '',
    'is_system': isSystem,
    'is_mutable': !isSystem,
    'is_deletable': !isSystem,
    'movie_count': movieCount,
  };
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 10; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
