import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/data/playlists_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late PlaylistsApi playlistsApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    playlistsApi = PlaylistsApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  test('createPlaylist maps smartFilter to the filter request key', () async {
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/playlists',
      statusCode: 201,
      body: <String, dynamic>{
        'id': 9,
        'name': '高分未看',
        'kind': 'smart',
        'description': '',
        'is_system': false,
        'is_mutable': true,
        'is_deletable': true,
        'is_smart': true,
        'smart_filter': <String, dynamic>{
          'watch_status': 'unwatched',
          'heat_min': 800,
        },
        'movie_count': 12,
        'created_at': '2026-03-12T10:10:00Z',
        'updated_at': '2026-03-12T10:10:00Z',
      },
    );

    final playlist = await playlistsApi.createPlaylist(
      name: '高分未看',
      kind: PlaylistKind.smart,
      smartFilter: <String, dynamic>{
        'watch_status': 'unwatched',
        'heat_min': 800,
      },
    );

    expect(bundle.adapter.requests.single.body, <String, dynamic>{
      'name': '高分未看',
      'kind': 'smart',
      'filter': <String, dynamic>{'watch_status': 'unwatched', 'heat_min': 800},
    });
    expect(playlist.kind, PlaylistKind.smart);
    expect(playlist.isSmart, isTrue);
  });

  test(
    'SmartPlaylistFilterDto keeps compatibility with legacy single values',
    () {
      final smart = SmartPlaylistFilterDto.fromJson(<String, dynamic>{
        'status': 'playable',
        'watch_status': 'unwatched',
        'resolution': '4K',
      });

      expect(smart.statuses, <String>['playable']);
      expect(smart.watchStatuses, <String>['unwatched']);
      expect(smart.resolutions, <String>['4K']);
    },
  );

  test(
    'getPlaylistMovies encodes temporary filters and distinguishes null from explicit empty overrides',
    () async {
      for (var i = 0; i < 3; i++) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/playlists/8/movies',
          body: <String, dynamic>{
            'items': const <Map<String, dynamic>>[],
            'page': 1,
            'page_size': 20,
            'total': 0,
          },
        );
      }

      // null 省略参数，由后端沿用播放列表默认筛选。
      await playlistsApi.getPlaylistMovies(playlistId: 8);
      // 显式临时筛选按 CSV 与 match 模式编码。
      await playlistsApi.getPlaylistMovies(
        playlistId: 8,
        sort: 'heat:desc',
        statuses: const <String>['playable', 'subscribed'],
        statusMatch: 'and',
        watchStatuses: const <String>['unwatched'],
        watchMatch: 'or',
        years: const <int>[2024, 2023],
        resolutions: const <String>['4K', '1080P'],
        tagIds: const <int>[1, 2],
        tagMatch: 'and',
        mediaTagIds: const <int>[3],
        mediaTagMatch: 'or',
      );
      // 显式空数组发空串覆写，避免和 null 继承默认混淆。
      await playlistsApi.getPlaylistMovies(
        playlistId: 8,
        statuses: const <String>[],
        watchStatuses: const <String>[],
        years: const <int>[],
        resolutions: const <String>[],
        tagIds: const <int>[],
        mediaTagIds: const <int>[],
      );

      expect(bundle.adapter.requests[0].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
      });
      expect(bundle.adapter.requests[1].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
        'sort': 'heat:desc',
        'statuses': 'playable,subscribed',
        'status_match': 'and',
        'watch_statuses': 'unwatched',
        'watch_match': 'or',
        'year': '2024,2023',
        'resolutions': '4K,1080P',
        'tag_ids': '1,2',
        'tag_match': 'and',
        'media_tag_ids': '3',
        'media_tag_match': 'or',
      });
      final emptyOverride = bundle.adapter.requests[2].uri.queryParameters;
      expect(emptyOverride['statuses'], '');
      expect(emptyOverride['watch_statuses'], '');
      expect(emptyOverride['year'], '');
      expect(emptyOverride['resolutions'], '');
      expect(emptyOverride['tag_ids'], '');
      expect(emptyOverride['media_tag_ids'], '');
    },
  );
}
