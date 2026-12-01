import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/clips/widgets/add_clips_to_collection_dialog.dart';
import 'package:sakuramedia/features/moments/widgets/add_moments_to_collection_dialog.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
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

  testWidgets('切片选择器回显成员并即时移出/加入', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-clips',
      body: _clipsPage(),
    );
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/clip-collections/10/clips/1',
      statusCode: 204,
    );
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/clip-collections/10/clips/1',
      statusCode: 204,
    );

    await _pumpAndOpen(tester, bundle, _OpenClipPickerHost());

    expect(find.byType(AppPickerIosSection), findsOneWidget);
    await tester.tap(find.widgetWithText(AppPickerIosRow, 'Preview clip'));
    await _pumpFrames(tester);
    expect(
      bundle.adapter.hitCount('DELETE', '/clip-collections/10/clips/1'),
      1,
    );

    await tester.tap(find.widgetWithText(AppPickerIosRow, 'Preview clip'));
    await _pumpFrames(tester);
    expect(bundle.adapter.hitCount('PUT', '/clip-collections/10/clips/1'), 1);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('时刻选择器切换类型后重载并即时移出/加入', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-points',
      body: _pointsPage(),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-points',
      body: _pointsPage(),
    );
    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/moment-collections/20/points/55',
      statusCode: 204,
    );
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/moment-collections/20/points/55',
      statusCode: 204,
    );

    await _pumpAndOpen(tester, bundle, _OpenMomentPickerHost());

    await tester.tap(find.widgetWithText(AppPickerIosChip, 'JAV'));
    await _pumpFrames(tester);
    expect(bundle.adapter.hitCount('GET', '/media-points'), 2);

    await tester.tap(find.widgetWithText(AppPickerIosRow, 'ABC-001'));
    await _pumpFrames(tester);
    expect(
      bundle.adapter.hitCount('DELETE', '/moment-collections/20/points/55'),
      1,
    );

    await tester.tap(find.widgetWithText(AppPickerIosRow, 'ABC-001'));
    await _pumpFrames(tester);
    expect(
      bundle.adapter.hitCount('PUT', '/moment-collections/20/points/55'),
      1,
    );
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('切片选择器空态可通过查看全部切换只看未加入筛选', (tester) async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-clips',
      body: _emptyClipsPage(),
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-clips',
      body: _clipsPage(),
    );

    await _pumpAndOpen(tester, bundle, _OpenClipPickerHost());

    expect(find.byType(AppPickerIosState), findsOneWidget);
    expect(find.text('可添加的都已加入'), findsOneWidget);
    expect(find.widgetWithText(AppPickerIosChip, '仅看未加入'), findsOneWidget);

    await tester.tap(find.text('查看全部'));
    await _pumpFrames(tester);

    expect(bundle.adapter.hitCount('GET', '/media-clips'), 2);
    expect(find.widgetWithText(AppPickerIosRow, 'Preview clip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _OpenClipPickerHost extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => showAddClipsToCollectionDialog(
          context,
          collectionId: 10,
          memberClipIds: const <int>{1},
        ),
        child: const Text('打开切片选择器'),
      ),
    );
  }
}

class _OpenMomentPickerHost extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => showAddMomentsToCollectionDialog(
          context,
          collectionId: 20,
          memberPointIds: const <int>{55},
        ),
        child: const Text('打开时刻选择器'),
      ),
    );
  }
}

Future<void> _pumpAndOpen(
  WidgetTester tester,
  TestApiBundle bundle,
  Widget host,
) async {
  await pumpPreviewApp(
    tester,
    home: host,
    size: const Size(1100, 760),
    theme: buildSakuraDesktopThemeData(),
    platform: TargetPlatform.macOS,
    appPlatform: AppPlatform.desktop,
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

Map<String, dynamic> _clipsPage() {
  return <String, dynamic>{
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'clip_id': 1,
        'media_id': 100,
        'movie_number': 'ABC-001',
        'start_offset_seconds': 0,
        'end_offset_seconds': 10,
        'title': 'Preview clip',
        'duration_seconds': 10,
        'file_size_bytes': 0,
        'cover_image': null,
        'stream_url': '',
        'created_at': null,
        'preview_frames': <dynamic>[],
        'collections': <dynamic>[],
      },
    ],
    'page': 1,
    'page_size': 24,
    'total': 1,
  };
}

Map<String, dynamic> _emptyClipsPage() {
  return <String, dynamic>{
    'items': <Map<String, dynamic>>[],
    'page': 1,
    'page_size': 24,
    'total': 0,
  };
}

Map<String, dynamic> _pointsPage() {
  return <String, dynamic>{
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'point_id': 55,
        'media_id': 100,
        'movie_number': 'ABC-001',
        'thumbnail_id': 1,
        'offset_seconds': 10,
        'image': null,
        'created_at': null,
      },
    ],
    'page': 1,
    'page_size': 24,
    'total': 1,
  };
}
