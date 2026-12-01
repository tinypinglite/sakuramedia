import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/media/providers/media_libraries_provider.dart'
    as media;
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/settings/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, __) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test('媒体库 provider 失败恢复、CRUD 本地补丁并实时同步 media 域派生状态', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      statusCode: 500,
      body: const <String, dynamic>{},
    );
    await expectLater(
      container.read(mediaLibrariesProvider.future),
      throwsA(isA<ApiException>()),
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      body: [_libraryJson(1, 'Main')],
    );
    await container.read(mediaLibrariesProvider.notifier).reload();
    await container.read(media.mediaLibrariesProvider.future);
    expect(bundle.adapter.hitCount('GET', '/media-libraries'), 2);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/media-libraries',
      body: _libraryJson(2, 'Archive'),
    );
    await container
        .read(mediaLibrariesProvider.notifier)
        .create(
          const CreateMediaLibraryPayload(
            name: 'Archive',
            providerKey: 'demo',
            providerConfig: {'root': '/archive'},
          ),
        );
    final derived = await container.read(media.mediaLibrariesProvider.future);
    expect(bundle.adapter.hitCount('GET', '/media-libraries'), 2);
    expect(derived.libraries.map((l) => l.id), [2, 1]);
    expect(derived.librariesById.keys, containsAll([1, 2]));

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/media-libraries/1',
      statusCode: 204,
    );
    await container.read(mediaLibrariesProvider.notifier).delete(1);
    expect(container.read(mediaLibrariesProvider).requireValue.single.id, 2);
  });

  test('下载器 provider 本地 upsert/remove，刷新失败保留当前列表', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      body: [_clientJson(1, 'qB')],
    );
    await container.read(downloadClientsProvider.future);

    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/download-clients',
      body: _clientJson(2, '115'),
    );
    await container
        .read(downloadClientsProvider.notifier)
        .create(
          const CreateDownloadClientPayload(
            name: '115',
            libraryId: 1,
            providerConfig: {'endpoint': 'cloud'},
          ),
        );
    expect(
      container.read(downloadClientsProvider).requireValue.map((c) => c.id),
      [2, 1],
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      statusCode: 500,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'internal_error',
          'message': '刷新下载器失败',
        },
      },
    );
    expect(
      await container.read(downloadClientsProvider.notifier).refresh(),
      '刷新下载器失败',
    );
    expect(container.read(downloadClientsProvider).requireValue, hasLength(2));

    bundle.adapter.enqueueJson(
      method: 'DELETE',
      path: '/download-clients/2',
      statusCode: 204,
    );
    await container.read(downloadClientsProvider.notifier).delete(2);
    expect(container.read(downloadClientsProvider).requireValue.single.id, 1);
  });

  test('索引器 provider 保存草稿，刷新失败保留草稿', () async {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/indexer-settings',
      body: const <String, dynamic>{'indexers': <dynamic>[]},
    );
    await container.read(indexerSettingsProvider.future);

    final notifier = container.read(indexerSettingsProvider.notifier);
    notifier.updateDraft(
      indexers: const <IndexerEntryDto>[
        IndexerEntryDto(
          id: 1,
          name: 'mteam',
          url: 'https://example.com/torznab',
          kind: 'pt',
          apiKey: 'draft',
          downloadClients: <IndexerBoundClientDto>[],
        ),
      ],
    );
    expect(container.read(indexerSettingsProvider).requireValue.isDirty, isTrue);

    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/indexer-settings',
      body: const <String, dynamic>{
        'indexers': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': 'mteam',
            'url': 'https://example.com/torznab',
            'kind': 'pt',
            'api_key': 'saved',
            'download_clients': <dynamic>[],
          },
        ],
      },
    );
    await notifier.save();
    expect(
      bundle.adapter.requests.last.body['indexers'][0]['api_key'],
      'draft',
    );
    expect(
      container
          .read(indexerSettingsProvider)
          .requireValue
          .draft
          .indexers
          .single
          .apiKey,
      'saved',
    );

    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/indexer-settings',
      statusCode: 500,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'internal_error',
          'message': '刷新索引器失败',
        },
      },
    );
    expect(await notifier.refresh(), '刷新索引器失败');
    expect(
      container
          .read(indexerSettingsProvider)
          .requireValue
          .draft
          .indexers
          .single
          .apiKey,
      'saved',
    );
  });
}

Map<String, dynamic> _libraryJson(int id, String name) => <String, dynamic>{
  'id': id,
  'name': name,
  'provider_key': 'demo',
  'provider_config': <String, dynamic>{'root': '/$name'},
};

Map<String, dynamic> _clientJson(int id, String name) => <String, dynamic>{
  'id': id,
  'name': name,
  'library_id': 1,
  'provider_config': const <String, dynamic>{'endpoint': 'http://demo'},
};
