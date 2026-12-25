import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/widgets/clip_collection_dialogs.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_dialogs.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/logged_in_session_store.dart';
import '../../../support/preview_helpers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore sessionStore;
  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sessionStore = await buildLoggedInSessionStore();
    bundle = await createTestApiBundle(sessionStore);
  });

  tearDown(() {
    bundle.dispose();
    sessionStore.dispose();
  });

  testWidgets('桌面合集创建弹窗提交名称', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/clip-collections',
      body: _clipCollectionBody(id: 30, name: 'My clips'),
    );
    ClipCollectionDto? result;

    await _pumpAndOpen(
      tester,
      bundle,
      _Host(
        label: '打开创建合集',
        onPressed: (context) async {
          result = await showClipCollectionEditor(context);
        },
      ),
    );
    await tester.enterText(
      find
          .descendant(
            of: find.byType(CollectionEditorDialog<ClipCollectionDto>),
            matching: find.byType(AppTextField),
          )
          .first,
      'My clips',
    );
    await tester.tap(find.widgetWithText(AppButton, '创建'));
    await _pumpFrames(tester);

    expect(result?.id, 30);
    expect(bundle.adapter.requests.single.method, 'POST');
    expect(bundle.adapter.requests.single.path, '/clip-collections');
    expect(bundle.adapter.requests.single.body['name'], 'My clips');
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('播放列表编辑弹窗回填并提交', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/playlists/8',
      body: _playlistBody(id: 8, name: 'Updated'),
    );
    PlaylistDto? result;
    final playlist = PlaylistDto.fromJson(_playlistBody(id: 8, name: 'Old'));

    await _pumpAndOpen(
      tester,
      bundle,
      _Host(
        label: '打开编辑播放列表',
        onPressed: (context) async {
          result = await showPlaylistEditor(context, playlist: playlist);
        },
      ),
    );
    expect(find.text('Old'), findsOneWidget);
    await tester.enterText(
      find
          .descendant(
            of: find.byType(CollectionEditorDialog<PlaylistDto>),
            matching: find.byType(AppTextField),
          )
          .first,
      'Updated',
    );
    await tester.tap(find.widgetWithText(AppButton, '保存'));
    await _pumpFrames(tester);

    expect(result?.name, 'Updated');
    expect(bundle.adapter.requests.single.method, 'PATCH');
    expect(bundle.adapter.requests.single.path, '/playlists/8');
    expect(bundle.adapter.requests.single.body['name'], 'Updated');
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('移动视频合集 bottom form sheet 提交名称', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/video-collections',
      body: _videoCollectionBody(id: 40, name: 'New videos'),
    );
    VideoCollectionDto? result;

    await _pumpAndOpen(
      tester,
      bundle,
      _Host(
        label: '打开视频合集',
        onPressed: (context) async {
          result = await showVideoCollectionDialog(context);
        },
      ),
      appPlatform: AppPlatform.mobile,
      theme: buildSakuraMobileThemeData(),
    );
    await tester.enterText(
      find
          .descendant(
            of: find.byType(CollectionEditorDialog<VideoCollectionDto>),
            matching: find.byType(AppTextField),
          )
          .first,
      'New videos',
    );
    await tester.tap(find.widgetWithText(AppButton, '创建'));
    await _pumpFrames(tester);

    expect(result?.id, 40);
    expect(bundle.adapter.requests.single.method, 'POST');
    expect(bundle.adapter.requests.single.path, '/video-collections');
    expect(bundle.adapter.requests.single.body['name'], 'New videos');
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });
}

class _Host extends StatelessWidget {
  const _Host({required this.label, required this.onPressed});

  final String label;
  final Future<void> Function(BuildContext context) onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => onPressed(context),
        child: Text(label),
      ),
    );
  }
}

Future<void> _pumpAndOpen(
  WidgetTester tester,
  TestApiBundle bundle,
  Widget host, {
  AppPlatform appPlatform = AppPlatform.desktop,
  ThemeData? theme,
}) async {
  await pumpPreviewApp(
    tester,
    home: host,
    size: appPlatform == AppPlatform.mobile
        ? const Size(390, 844)
        : const Size(1100, 760),
    theme: theme ?? buildSakuraDesktopThemeData(),
    platform: appPlatform == AppPlatform.mobile
        ? TargetPlatform.iOS
        : TargetPlatform.macOS,
    appPlatform: appPlatform,
    bundle: bundle,
    settle: false,
  );
  await _pumpFrames(tester);
  await tester.tap(find.textContaining('打开'));
  await _pumpFrames(tester);
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 12; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Map<String, dynamic> _clipCollectionBody({
  required int id,
  required String name,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'description': '',
    'clip_count': 0,
    'cover_image': null,
    'created_at': null,
    'updated_at': null,
  };
}

Map<String, dynamic> _playlistBody({required int id, required String name}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'kind': 'custom',
    'description': '',
    'is_system': false,
    'is_mutable': true,
    'is_deletable': true,
    'movie_count': 0,
    'created_at': null,
    'updated_at': null,
  };
}

Map<String, dynamic> _videoCollectionBody({
  required int id,
  required String name,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'description': '',
    'item_count': 0,
    'cover_image': null,
    'created_at': null,
    'updated_at': null,
  };
}
