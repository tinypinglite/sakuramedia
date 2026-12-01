import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const channel = MethodChannel('sakuramedia/external_player');

  Future<Map<dynamic, dynamic>?> runAndroidLaunch(
    WidgetTester tester, {
    required Map<String, Object> prefs,
    required Future<void> Function(BuildContext context) launch,
  }) async {
    final previous = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final session = SessionStore.inMemory();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    try {
      await session.saveBaseUrl('http://nas:8000');
      SharedPreferences.setMockInitialValues(prefs);
      Map<dynamic, dynamic>? args;
      messenger.setMockMethodCallHandler(channel, (call) async {
        args = call.arguments as Map<dynamic, dynamic>;
        return true;
      });
      late BuildContext context;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionStoreProvider.overrideWithValue(session)],
          child: MaterialApp(
            home: Builder(
              builder: (innerContext) {
                context = innerContext;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await launch(context);
      return args;
    } finally {
      await tester.pumpWidget(const SizedBox());
      messenger.setMockMethodCallHandler(channel, null);
      session.dispose();
      debugDefaultTargetPlatformOverride = previous;
    }
  }

  for (final mode in ['proxy', 'redirect']) {
    testWidgets('影片入口传递 $mode 偏好，不按 provider 类型筛选', (tester) async {
      // 冷启动不预加载偏好，确保 launchMoviePlayback 等待持久化配置。
      final args = await runAndroidLaunch(
        tester,
        prefs: {
          'android.external_player.package_name': 'player',
          'external_player.playback_mode': mode,
        },
        launch: (context) => launchMoviePlayback(
          context,
          movieNumber: 'TEST-001',
          positionSeconds: 30,
          movie: MovieDetailDto.fromJson({
            'movie_number': 'TEST-001',
            'media_items': [
              {
                'media_id': 1,
                'library_id': 2,
                'provider_key': 'future-provider',
                'play_url':
                    '/media/1/play/?expires=1&signature=sig&delivery=redirect',
              },
            ],
          }),
        ),
      );

      expect(args, isNotNull);
      expect(
        Uri.parse(args!['url'] as String).queryParameters['delivery'],
        mode,
      );
      expect(args['positionMs'], 30000);
      expect(args['playerId'], 'player');
    });
  }

  testWidgets('影片入口可用显式选择的外部播放器覆盖默认应用内播放', (tester) async {
    final args = await runAndroidLaunch(
      tester,
      prefs: const <String, Object>{},
      launch: (context) => launchMoviePlayback(
        context,
        movieNumber: 'TEST-001',
        target: MoviePlaybackTarget.external,
        externalPlayer: const ExternalPlayerApp(
          id: 'org.videolan.vlc',
          label: 'VLC',
        ),
        movie: MovieDetailDto.fromJson({
          'movie_number': 'TEST-001',
          'media_items': [
            {
              'media_id': 1,
              'library_id': 2,
              'provider_key': 'filesystem',
              'play_url': '/media/1/play/file.mp4?expires=1&signature=sig',
            },
          ],
        }),
      ),
    );

    expect(args, isNotNull);
    expect(args!['playerId'], 'org.videolan.vlc');
    expect(
      Uri.parse(args['url'] as String).queryParameters['delivery'],
      isNull,
    );
  });

  test('parses ordered media ids from merged playback URL', () {
    expect(
      mergedPlaybackMediaIdsFromUrl(
        'https://api.example.com/media/merged-play/stream.mp4'
        '?media_ids=12,11&expires=1&signature=sig',
      ),
      <int>[12, 11],
    );
    expect(
      mergedPlaybackMediaIdsFromUrl(
        'https://api.example.com/media/merged-play/stream.mp4'
        '?media_ids=12&expires=1&signature=sig',
      ),
      isNull,
    );
    expect(
      mergedPlaybackMediaIdsFromUrl(
        'https://api.example.com/media/merged-play/stream.mp4'
        '?expires=1&signature=sig',
      ),
      isNull,
    );
  });
}
