import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/core/session/credential_store.dart';
import 'package:sakuramedia/core/session/providers/credential_store_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';

import 'fake_http_client_adapter.dart';
import 'in_memory_credential_store.dart';
import 'logged_in_session_store.dart';

/// 测试/预览用的热度分布，避免面板测试走网络。
const testInteractionFilterOptions = MovieInteractionFilterOptionsDto(
  movieCount: 166506,
  heat: MovieInteractionDistributionDto(p999: 10839, max: 36278),
  heatVersion: 'host:v6',
);

/// 测试用 API 组合根：提供已挂接 [FakeHttpClientAdapter] 的 [ApiClient] 及会话存储。
///
/// 全站无状态 `*ApiProvider` 均由 `lib/app/providers/api_providers.dart` 从
/// `apiClientProvider` 自动派生，因此只需覆盖基础边界 provider 即可。
class TestApiBundle {
  TestApiBundle({
    required this.sessionStore,
    required this.credentialStore,
    required this.apiClient,
    required this.adapter,
    bool ownsSessionStore = false,
  }) : _ownsSessionStore = ownsSessionStore;

  final SessionStore sessionStore;
  final CredentialStore credentialStore;
  final ApiClient apiClient;
  final FakeHttpClientAdapter adapter;
  final bool _ownsSessionStore;

  List<Override> riverpodOverrides({
    MovieInteractionFilterOptionsDto? interactionFilterOptions =
        testInteractionFilterOptions,
  }) {
    return <Override>[
      apiClientProvider.overrideWithValue(apiClient),
      sessionStoreProvider.overrideWithValue(sessionStore),
      credentialStoreProvider.overrideWithValue(credentialStore),
      if (interactionFilterOptions != null)
        movieInteractionFilterOptionsProvider.overrideWith(
          (ref) async => interactionFilterOptions,
        ),
    ];
  }

  void dispose() {
    apiClient.dispose();
    if (_ownsSessionStore) {
      sessionStore.dispose();
    }
  }
}

Future<TestApiBundle> createTestApiBundle([SessionStore? sessionStore]) async {
  final ownsSessionStore = sessionStore == null;
  final resolvedSessionStore =
      sessionStore ?? await buildLoggedInSessionStore();
  final credentialStore = InMemoryCredentialStore();
  final apiClient = ApiClient(sessionStore: resolvedSessionStore);
  final adapter = FakeHttpClientAdapter();
  apiClient.rawDio.httpClientAdapter = adapter;
  apiClient.rawRefreshDio.httpClientAdapter = adapter;

  // 非关键背景接口兜底，避免每个页面/路由用例重复 enqueue；需校验时可显式 enqueue 覆盖。
  adapter.setFallbackJson(
    method: 'GET',
    path: '/status/capabilities',
    body: const {'movie_similarity': true, 'image_search': true},
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/media-clips',
    body: const <String, dynamic>{'items': <dynamic>[], 'total': 0},
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/moment-collections',
    body: const <dynamic>[],
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/system/plugins/bindings',
    body: const <String, dynamic>{
      'stats_source': null,
      'review_source': null,
      'stats_fields': <dynamic>[],
      'available_stats_sources': <dynamic>[],
      'available_review_sources': <dynamic>[],
    },
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/system/metadata-sources/field-priorities',
    body: const <String, dynamic>{
      'field_priorities': <String, List<String>>{
        'base': <String>[],
        'title': <String>[],
        'summary': <String>[],
        'images': <String>[],
        'actors': <String>[],
        'tags': <String>[],
      },
    },
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/system/movie-translation/settings',
    body: const <String, dynamic>{
      'enabled': false,
      'has_api_key': false,
      'base_url': 'https://api.deepseek.com',
      'model': 'deepseek-flash',
      'api_type': 'chat_completions',
      'reasoning_effort': 'none',
      'timeout_seconds': 60.0,
      'min_release_year': 2015,
      'target_language': 'zh-CN',
      'updated_at': null,
    },
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/movies/collection-rules',
    body: const <String, dynamic>{
      'duration_threshold_minutes': 300,
      'number_prefixes': <String>['CJOB', 'DVAJ', 'OFJE', 'REBD'],
      'number_suffixes': <String>[],
      'tag_names': <String>[],
    },
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/status/announcements',
    body: const <String, dynamic>{'items': <dynamic>[]},
  );
  adapter.setFallbackJson(
    method: 'GET',
    path: '/status/image-search',
    body: const <String, dynamic>{
      'enabled': true,
      'healthy': true,
      'embedding_service': <String, dynamic>{'healthy': true},
      'indexing': <String, dynamic>{
        'pending_thumbnails': 0,
        'failed_thumbnails': 0,
      },
      'index_space': <String, dynamic>{
        'state': 'ready',
        'is_rebuilding': false,
      },
    },
  );

  return TestApiBundle(
    sessionStore: resolvedSessionStore,
    credentialStore: credentialStore,
    apiClient: apiClient,
    adapter: adapter,
    ownsSessionStore: ownsSessionStore,
  );
}
