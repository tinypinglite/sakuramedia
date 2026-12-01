import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/settings/data/system_diagnostics_dto.dart';
import 'package:sakuramedia/features/settings/providers/system_diagnostics_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/system/metadata-sources',
      body: <Map<String, dynamic>>[_metadataSource('meta_default', '默认元数据源')],
    );
    bundle.adapter.setFallbackJson(
      method: 'POST',
      path: '/system/plugins/meta_default/test',
      body: _metadataTestResult(title: '默认测试影片'),
    );
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, __) => null,
    );
    container.listen(
      systemDiagnosticsProvider(SystemDiagnosticsHost.desktopPage),
      (_, __) {},
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  Future<SystemDiagnosticsState> runAll() async {
    final provider = systemDiagnosticsProvider(SystemDiagnosticsHost.desktopPage);
    await container.read(provider.notifier).runAll();
    return container.read(provider);
  }

  void enqueueProbes({bool joyTagHealthy = true, bool joyTagEnabled = true}) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/status/image-search',
      body: <String, dynamic>{
        'enabled': joyTagEnabled,
        'healthy': joyTagHealthy,
        'checked_at': '2026-07-11T08:00:00Z',
        'embedding_service': <String, dynamic>{
          'healthy': joyTagHealthy,
          'space_id': 'clip-vit-l-14',
          'dimension': 768,
          'modalities': const <String>['image', 'text'],
          'endpoint': 'http://embedding:8000',
          'error': joyTagHealthy ? null : 'model file not found',
        },
        'indexing': const <String, dynamic>{
          'pending_thumbnails': 0,
          'failed_thumbnails': 0,
        },
      },
    );
  }

  void enqueueHealthyBase({
    String indexerUrl = 'https://torznab.example/api',
    bool enqueueIndexerTest = true,
    Map<String, dynamic>? indexerTestBody,
    bool joyTagHealthy = true,
    bool joyTagEnabled = true,
  }) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <Map<String, dynamic>>[
        {
          'id': 1,
          'name': 'Main',
          'provider_key': 'demo',
          'provider_config': {'root': '/media'},
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      body: const <Map<String, dynamic>>[
        {
          'id': 1,
          'name': 'qb',
          'provider_config': {'endpoint': 'http://qb.example'},
          'library_id': 1,
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/indexer-settings',
      body: <String, dynamic>{
        'indexers': <Map<String, dynamic>>[
          {
            'id': 1,
            'name': 'e1',
            'url': indexerUrl,
            'kind': 'pt',
            'download_clients': const [
              {'id': 1, 'name': 'qb'},
            ],
          },
        ],
      },
    );
    if (enqueueIndexerTest) {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/indexer-settings/test',
        body: indexerTestBody ?? _indexerConnectionTest(healthy: true),
      );
    }
    enqueueProbes(joyTagHealthy: joyTagHealthy, joyTagEnabled: joyTagEnabled);
  }

  test('happy path：全部通过 → overall healthy', () async {
    enqueueHealthyBase();

    final state = await runAll();
    expect(state.overallStatus, DiagnosticItemStatus.healthy);
    expect(state.unhealthyCount, 0);
    expect(state.lastRunAt, isNotNull);
    expect(_find(state, DiagnosticItemKind.mediaLibrary).status, DiagnosticItemStatus.healthy);
    final indexer = _find(state, DiagnosticItemKind.indexer);
    expect(indexer.status, DiagnosticItemStatus.healthy);
    expect(indexer.summary, contains('2 条候选'));
  });

  test('媒体库为空阻断下游下载与检索链，不发下载器与索引器请求', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <Map<String, dynamic>>[],
    );
    enqueueProbes();

    final state = await runAll();
    expect(_find(state, DiagnosticItemKind.mediaLibrary).status, DiagnosticItemStatus.unhealthy);
    final chainCat = state.categories.firstWhere((c) => c.label == '下载与检索链');
    expect(chainCat.items.every((i) => i.status == DiagnosticItemStatus.blocked), isTrue);
    expect(bundle.adapter.hitCount('GET', '/download-clients'), 0);
    expect(bundle.adapter.hitCount('GET', '/indexer-settings'), 0);
  });

  test('媒体库 500 失败不误报空配置且不给建库跳转', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      statusCode: 500,
      body: const {
        'error': {'code': 'internal_error', 'message': '数据库连接失败'},
      },
    );
    enqueueProbes();

    final state = await runAll();
    final ml = _find(state, DiagnosticItemKind.mediaLibrary);
    expect(ml.status, DiagnosticItemStatus.unhealthy);
    expect(ml.cause, contains('后端没有正常响应'));
    expect(ml.cause, isNot(contains('还没有配置任何媒体库')));
    expect(ml.summary, '数据库连接失败');
    expect(ml.fixTarget, isNull);
  });

  test('索引器静态校验失败拦截实测；Torznab 业务失败映射为可修复错误', () async {
    enqueueHealthyBase(indexerUrl: 'not-a-url', enqueueIndexerTest: false);
    var state = await runAll();
    expect(bundle.adapter.hitCount('POST', '/indexer-settings/test'), 0);
    var indexer = _find(state, DiagnosticItemKind.indexer);
    expect(indexer.status, DiagnosticItemStatus.unhealthy);
    expect(indexer.summary, '存在非法 tracker URL');

    enqueueHealthyBase(
      indexerTestBody: _indexerConnectionTest(
        healthy: false,
        errorType: 'torznab_request_error',
        errorMessage: 'connection refused',
      ),
    );
    state = await runAll();
    indexer = _find(state, DiagnosticItemKind.indexer);
    expect(indexer.status, DiagnosticItemStatus.unhealthy);
    expect(indexer.summary, 'connection refused');
    expect(indexer.fixHint, contains('API Key'));
  });

  test('独立探针：JoyTag 异常透出后端原因，未启用显示 disabled 不算故障', () async {
    enqueueHealthyBase(joyTagHealthy: false);
    var state = await runAll();
    var joyTag = _find(state, DiagnosticItemKind.joyTag);
    expect(joyTag.status, DiagnosticItemStatus.unhealthy);
    expect(joyTag.summary, 'model file not found');

    enqueueHealthyBase(joyTagEnabled: false);
    state = await runAll();
    joyTag = _find(state, DiagnosticItemKind.joyTag);
    expect(joyTag.status, DiagnosticItemStatus.disabled);
    expect(joyTag.summary, contains('未启用'));
  });

  test('元数据源按序调用真实测试接口，映射 ok/empty/failed 及空 metadata 载荷', () async {
    enqueueHealthyBase();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/metadata-sources',
      body: [
        _metadataSource('meta_ok', '正常源'),
        _metadataSource('meta_empty', '空结果源'),
        _metadataSource('meta_failed', '失败源'),
        _metadataSource('meta_bad', '坏返回源'),
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/meta_ok/test',
      body: _metadataTestResult(title: '正常影片'),
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/meta_empty/test',
      body: _metadataTestResult(
        status: 'empty',
        movieNumber: 'FC2-PPV-4972378',
        includeMetadata: false,
      ),
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/meta_failed/test',
      body: _metadataTestResult(
        status: 'failed',
        includeMetadata: false,
        errorMessage: 'upstream unavailable',
      ),
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/meta_bad/test',
      body: _metadataTestResult(includeMetadata: false),
    );

    final state = await runAll();
    final items = _findAll(state, DiagnosticItemKind.metadataSource);
    expect(items.map((i) => i.displayName), ['正常源', '空结果源', '失败源', '坏返回源']);
    expect(items.map((i) => i.status), [
      DiagnosticItemStatus.healthy,
      DiagnosticItemStatus.warning,
      DiagnosticItemStatus.unhealthy,
      DiagnosticItemStatus.unhealthy,
    ]);
    expect(items[0].summary, contains('正常影片'));
    expect(items[1].summary, contains('FC2-PPV-4972378'));
    expect(items[1].fixTarget, isNotNull);
    expect(items[2].summary, 'upstream unavailable');
    expect(items[2].fixTarget, isNotNull);
    expect(items[3].summary, '插件测试失败');
    expect(state.overallStatus, DiagnosticItemStatus.unhealthy);

    final testRequests = bundle.adapter.requests
        .where((r) => r.method == 'POST' && r.path.startsWith('/system/plugins/meta_'))
        .toList();
    expect(testRequests, hasLength(4));
    expect(
      testRequests.map((r) => r.body),
      everyElement(equals(const {'capability': 'metadata'})),
    );
  });

  test('元数据源单源 500 隔离其他源，列表 500 不误报未启用也不阻塞其余诊断', () async {
    enqueueHealthyBase();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/metadata-sources',
      body: [
        _metadataSource('meta_ok', '正常源'),
        _metadataSource('meta_error', '请求失败源'),
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/meta_ok/test',
      body: _metadataTestResult(title: '正常影片'),
    );
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/system/plugins/meta_error/test',
      statusCode: 500,
      body: const {'error': {'code': 'internal_error', 'message': '插件测试崩溃'}},
    );

    var state = await runAll();
    var items = _findAll(state, DiagnosticItemKind.metadataSource);
    expect(items[0].status, DiagnosticItemStatus.healthy);
    expect(items[1].status, DiagnosticItemStatus.unhealthy);
    expect(items[1].summary, '插件测试崩溃');
    expect(items[1].fixTarget, isNull);

    enqueueHealthyBase();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/metadata-sources',
      statusCode: 500,
      body: const {'error': {'code': 'internal_error', 'message': '数据库连接失败'}},
    );
    state = await runAll();
    items = _findAll(state, DiagnosticItemKind.metadataSource);
    expect(items.single.status, DiagnosticItemStatus.unhealthy);
    expect(items.single.summary, '数据库连接失败');
    expect(items.single.cause, contains('后端没有正常响应'));
    expect(_find(state, DiagnosticItemKind.mediaLibrary).status, DiagnosticItemStatus.healthy);
  });

  test('未启用元数据源 → warning 且不发插件测试请求', () async {
    enqueueHealthyBase();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/system/metadata-sources',
      body: const <Map<String, dynamic>>[],
    );

    final state = await runAll();
    final item = _findAll(state, DiagnosticItemKind.metadataSource).single;
    expect(item.status, DiagnosticItemStatus.warning);
    expect(item.summary, '未启用元数据插件');
    expect(item.fixTarget, isNotNull);
    expect(
      bundle.adapter.requests.where(
        (r) => r.method == 'POST' && r.path.startsWith('/system/plugins/'),
      ),
      isEmpty,
    );
  });
}

DiagnosticItemState _find(SystemDiagnosticsState state, DiagnosticItemKind kind) =>
    _findAll(state, kind).first;

List<DiagnosticItemState> _findAll(
  SystemDiagnosticsState state,
  DiagnosticItemKind kind,
) => [
  for (final cat in state.categories)
    for (final item in cat.items)
      if (item.kind == kind) item,
];

Map<String, dynamic> _metadataSource(String pluginId, String displayName) => {
  'plugin_id': pluginId,
  'display_name': displayName,
};

Map<String, dynamic> _metadataTestResult({
  String status = 'ok',
  String movieNumber = 'SSIS-001',
  String title = '测试影片',
  String? errorMessage,
  bool includeMetadata = true,
}) => <String, dynamic>{
  'capability': 'metadata',
  'status': status,
  'movie_number': movieNumber,
  'duration_ms': 25,
  if (status == 'ok' && includeMetadata)
    'metadata': {
      'movie_number': movieNumber,
      'title': title,
      'release_date': '2024-01-01',
      'duration_minutes': 120,
      'actor_count': 2,
      'tag_count': 6,
      'image_count': 4,
    },
  'error_message': ?errorMessage,
};

Map<String, dynamic> _indexerConnectionTest({
  required bool healthy,
  String? errorType,
  String? errorMessage,
}) => <String, dynamic>{
  'healthy': healthy,
  'checked_at': '2026-07-11T08:00:00Z',
  'query': 'SSNI-888',
  'indexers_checked': 1,
  'result_count': 2,
  'elapsed_ms': 24,
  'error': errorType == null
      ? null
      : {'type': errorType, 'message': errorMessage ?? ''},
};
