import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    container = ProviderContainer(
      overrides: bundle.riverpodOverrides(),
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  void enqueueMeta() {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-clients',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'name': '115-main',
          'library_id': 10,
          'provider_config': <String, dynamic>{},
          'supported_source_kinds': <String>[
            'magnet',
            'torrent',
            'ed2k',
            'http',
          ],
        },
        <String, dynamic>{
          'id': 2,
          'name': 'qb-local',
          'library_id': 11,
          'provider_config': <String, dynamic>{},
          'supported_source_kinds': <String>['magnet', 'torrent'],
        },
      ],
    );
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/media-libraries',
      body: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 10,
          'name': '115 网盘',
          'provider_key': 'cloud115',
          'provider_config': <String, dynamic>{},
        },
        <String, dynamic>{
          'id': 11,
          'name': '本地硬盘',
          'provider_key': 'local',
          'provider_config': <String, dynamic>{},
        },
      ],
    );
  }

  void enqueueResources(
    List<Map<String, dynamic>> items, {
    Map<String, int>? protocolCounts,
    List<String> availableIndexers = const <String>['M-Team', 'manual'],
    bool hasDeletedClients = false,
  }) {
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-resources',
      body: <String, dynamic>{
        'items': items,
        'page': 1,
        'page_size': 20,
        'total': items.length,
        'protocol_counts':
            protocolCounts ??
            <String, int>{
              'ed2k': 1,
              'magnet': 1,
              'torrent_magnet': 0,
              'http': 0,
            },
        'available_indexers': availableIndexers,
        'has_deleted_clients': hasDeletedClients,
      },
    );
  }

  test(
    'loads resources, merges client library labels, filters by protocol and redownloads',
    () async {
      enqueueMeta();
      enqueueResources(<Map<String, dynamic>>[
        _resourceJson(recordId: 11, movieNumber: 'ABC-001', protocol: 'ed2k'),
        _resourceJson(recordId: 12, movieNumber: 'ABC-002', protocol: 'magnet'),
      ], hasDeletedClients: true);

      final initial = await container.read(
        downloadResourceLibraryProvider.future,
      );
      expect(initial.paged.items, hasLength(2));
      expect(initial.protocolCounts.ed2k, 1);
      expect(initial.protocolCounts.magnet, 1);
      expect(initial.hasDeletedClients, isTrue);

      // 等后台 clients/libraries 加载完成。
      await Future<void>.delayed(Duration.zero);
      final loaded = container
          .read(downloadResourceLibraryProvider)
          .requireValue;
      expect(loaded.clients, hasLength(2));
      expect(loaded.clients.first.libraryName, '115 网盘');
      expect(loaded.clients.first.supportsSourceKind('ed2k'), isTrue);
      expect(loaded.clients.last.supportsSourceKind('ed2k'), isFalse);

      final notifier = container.read(downloadResourceLibraryProvider.notifier);
      enqueueResources(<Map<String, dynamic>>[
        _resourceJson(recordId: 11, movieNumber: 'ABC-001', protocol: 'ed2k'),
      ]);
      await notifier.applyFilter(
        loaded.filter.toggleProtocol(DownloadResourceProtocol.ed2k),
      );
      final filtered = container
          .read(downloadResourceLibraryProvider)
          .requireValue;
      expect(filtered.paged.items.single.recordId, 11);
      expect(filtered.filter.protocols, <DownloadResourceProtocol>{
        DownloadResourceProtocol.ed2k,
      });

      // 单条重投后会触发资源库刷新。
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/download-resources/11/redownload',
        statusCode: 201,
        body: const <String, dynamic>{
          'task': <String, dynamic>{
            'id': 500,
            'client_id': 1,
            'movie_number': 'ABC-001',
            'name': 'ABC-001',
            'remote_id': 'remote-500',
            'state': 'queued',
            'progress': 0.0,
            'import_status': 'pending',
            'created_at': '2026-12-10T08:00:00Z',
            'updated_at': '2026-12-10T08:00:00Z',
          },
          'created': true,
        },
      );
      enqueueMeta();
      enqueueResources(<Map<String, dynamic>>[
        _resourceJson(
          recordId: 11,
          movieNumber: 'ABC-001',
          protocol: 'ed2k',
          availability: 'downloading',
        ),
      ]);
      final redownload = await notifier.redownloadSingle(
        recordId: 11,
        clientId: 1,
      );
      expect(redownload.created, isTrue);
      expect(
        container
            .read(downloadResourceLibraryProvider)
            .requireValue
            .paged
            .items
            .single
            .availability,
        DownloadResourceAvailability.downloading,
      );
    },
  );

  test(
    'invalidate rebuild preserves clients when metadata completes before resource page',
    () async {
      enqueueMeta();
      enqueueResources(<Map<String, dynamic>>[
        _resourceJson(recordId: 11, movieNumber: 'ABC-001', protocol: 'ed2k'),
      ]);
      await container.read(downloadResourceLibraryProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(downloadResourceLibraryProvider).requireValue.clients,
        hasLength(2),
      );

      // 模拟 invalidate 重建：/download-clients + /media-libraries 比 /download-resources 先返回。
      final pageCompleter = Completer<void>();
      enqueueMeta();
      bundle.adapter.enqueueResponder(
        method: 'GET',
        path: '/download-resources',
        responder: (_, _) async {
          await pageCompleter.future;
          return ResponseBody.fromString(
            jsonEncode(<String, dynamic>{
              'items': <Map<String, dynamic>>[
                _resourceJson(
                  recordId: 12,
                  movieNumber: 'ABC-002',
                  protocol: 'magnet',
                ),
              ],
              'page': 1,
              'page_size': 20,
              'total': 1,
              'protocol_counts': const <String, int>{
                'ed2k': 0,
                'magnet': 1,
                'torrent_magnet': 0,
                'http': 0,
              },
              'available_indexers': const <String>['manual'],
              'has_deleted_clients': false,
            }),
            200,
            headers: const <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        },
      );

      container.invalidate(downloadResourceLibraryProvider);
      final rebuildFuture = container.read(
        downloadResourceLibraryProvider.future,
      );
      // 等后台 clients/libraries 先完成，再放行 /download-resources。
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      pageCompleter.complete();

      final rebuilt = await rebuildFuture;
      expect(rebuilt.paged.items.single.recordId, 12);
      expect(rebuilt.clients, hasLength(2));
      expect(rebuilt.clients.first.name, '115-main');
    },
  );

  test(
    'out-of-order stale filter response does not overwrite latest protocol counts',
    () async {
      enqueueMeta();
      enqueueResources(<Map<String, dynamic>>[
        _resourceJson(recordId: 11, movieNumber: 'ABC-001', protocol: 'ed2k'),
      ]);
      await container.read(downloadResourceLibraryProvider.future);

      final staleFilterCompleter = Completer<void>();
      final staleFilterStarted = Completer<void>();
      bundle.adapter.enqueueResponder(
        method: 'GET',
        path: '/download-resources',
        responder: (_, _) async {
          if (!staleFilterStarted.isCompleted) {
            staleFilterStarted.complete();
          }
          await staleFilterCompleter.future;
          return ResponseBody.fromString(
            jsonEncode(<String, dynamic>{
              'items': <Map<String, dynamic>>[
                _resourceJson(
                  recordId: 99,
                  movieNumber: 'STALE-001',
                  protocol: 'ed2k',
                ),
              ],
              'page': 1,
              'page_size': 20,
              'total': 1,
              'protocol_counts': const <String, int>{
                'ed2k': 99,
                'magnet': 0,
                'torrent_magnet': 0,
                'http': 0,
              },
              'available_indexers': const <String>['StaleIndexer'],
              'has_deleted_clients': true,
            }),
            200,
            headers: const <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        },
      );
      enqueueResources(
        <Map<String, dynamic>>[
          _resourceJson(
            recordId: 22,
            movieNumber: 'FRESH-001',
            protocol: 'http',
          ),
        ],
        protocolCounts: const <String, int>{
          'ed2k': 0,
          'magnet': 0,
          'torrent_magnet': 0,
          'http': 3,
        },
        availableIndexers: const <String>['FreshIndexer'],
        hasDeletedClients: false,
      );

      final notifier = container.read(downloadResourceLibraryProvider.notifier);
      // 先触发筛选 A（进入飞行中），再触发筛选 B（立刻返回），最后才放行慢请求 A。
      final staleFuture = notifier.applyFilter(
        const DownloadResourceFilterState(
          availability: DownloadResourceAvailability.missing,
        ),
      );
      await staleFilterStarted.future;
      await notifier.applyFilter(
        const DownloadResourceFilterState(
          availability: DownloadResourceAvailability.available,
        ),
      );
      staleFilterCompleter.complete();
      await staleFuture;

      final afterRace = container
          .read(downloadResourceLibraryProvider)
          .requireValue;
      expect(afterRace.paged.items.single.recordId, 22);
      expect(afterRace.protocolCounts.http, 3);
      expect(afterRace.protocolCounts.ed2k, 0);
      expect(afterRace.availableIndexers, const <String>['FreshIndexer']);
      expect(afterRace.hasDeletedClients, isFalse);

      // 触发一次基于现有 filter 的 applyPaged（如 retryFilter 失败或下一轮等待）也不应回灌旧 meta。
      enqueueResources(
        <Map<String, dynamic>>[
          _resourceJson(
            recordId: 22,
            movieNumber: 'FRESH-001',
            protocol: 'http',
          ),
        ],
        protocolCounts: const <String, int>{
          'ed2k': 0,
          'magnet': 0,
          'torrent_magnet': 0,
          'http': 3,
        },
        availableIndexers: const <String>['FreshIndexer'],
        hasDeletedClients: false,
      );
      await notifier.applyFilter(afterRace.filter.copyWith(search: 'FRESH'));
      final afterNext = container
          .read(downloadResourceLibraryProvider)
          .requireValue;
      expect(afterNext.protocolCounts.http, 3);
      expect(afterNext.protocolCounts.ed2k, 0);
    },
  );
}

Map<String, dynamic> _resourceJson({
  required int recordId,
  required String movieNumber,
  required String protocol,
  String availability = 'missing',
}) {
  return <String, dynamic>{
    'record_id': recordId,
    'resource_key': '$protocol:$recordId',
    'media_kind': 'jav',
    'movie_number': movieNumber,
    'title': '$movieNumber title',
    'release_title': '$movieNumber release',
    'protocol': protocol,
    'source_uri': protocol == 'ed2k'
        ? 'ed2k://|file|$movieNumber.mp4|1024|0123456789abcdef0123456789abcdef|/'
        : 'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    'redownload_uri': protocol == 'ed2k'
        ? 'ed2k://|file|$movieNumber.mp4|1024|0123456789abcdef0123456789abcdef|/'
        : 'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    'redownload_source_kind': protocol == 'ed2k' ? 'ed2k' : 'magnet',
    'indexer_names': const <String>['manual'],
    'client_ids': const <int>[1],
    'latest_client_id': 1,
    'latest_client_name': '115-main',
    'latest_library_name': '115 网盘',
    'latest_state': 'submitted',
    'availability': availability,
    'available_library_names': const <String>[],
    'is_blacklisted': false,
    'last_submitted_at': '2026-12-10T08:00:00Z',
  };
}
