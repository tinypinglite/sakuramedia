import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/data/downloads_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  group('downloads api', () {
    late TestApiBundle bundle;
    late DownloadsApi downloadsApi;

    setUp(() async {
      bundle = await createTestApiBundle();
      downloadsApi = DownloadsApi(apiClient: bundle.apiClient);
    });

    tearDown(() => bundle.dispose());

    test(
      'getDownloadTasks omits unset state and encodes repeated states',
      () async {
        for (var i = 0; i < 2; i++) {
          bundle.adapter.enqueueJson(
            method: 'GET',
            path: '/download-tasks',
            body: <String, dynamic>{
              'items': const <Map<String, dynamic>>[],
              'page': 1,
              'page_size': 20,
              'total': 0,
            },
          );
        }

        await downloadsApi.getDownloadTasks(sort: 'created_at:desc');
        await downloadsApi.getDownloadTasks(
          movieNumber: 'SSIS-001',
          states: const <String>['downloading', 'queued'],
          clientId: 3,
          sort: 'created_at:desc',
        );

        final first = bundle.adapter.requests.first;
        // 未传 states 时不应出现 state 查询参数（避免后端误认为空串筛选）。
        expect(first.uri.queryParameters.containsKey('state'), isFalse);

        final second = bundle.adapter.requests.last;
        expect(second.uri.queryParameters['movie_number'], 'SSIS-001');
        expect(second.uri.queryParameters['client_id'], '3');
        expect(second.uri.queryParametersAll['state'], <String>[
          'downloading',
          'queued',
        ]);
      },
    );

    test(
      'createManualDownloadRequest sends jav payload and drops video fields',
      () async {
        bundle.adapter.enqueueJson(
          method: 'POST',
          path: '/download-requests/manual',
          statusCode: 201,
          body: _downloadTaskResponse(),
        );

        final response = await downloadsApi.createManualDownloadRequest(
          clientId: 2,
          mediaKind: ManualDownloadMediaKind.jav,
          sourceUri: 'magnet:?xt=urn:btih:abc',
          sourceKind: 'magnet',
          movieNumber: ' ABC-001 ',
          collectionId: 9,
          displayName: ' ',
          deleteSourceAfterImport: true,
        );

        expect(bundle.adapter.requests.single.body, <String, dynamic>{
          'client_id': 2,
          'media_kind': 'jav',
          'source_uri': 'magnet:?xt=urn:btih:abc',
          'source_kind': 'magnet',
          'movie_number': 'ABC-001',
          'delete_source_after_import': true,
        });
        expect(response.created, isTrue);
      },
    );

    test(
      'createManualDownloadRequest sends video payload and drops jav fields',
      () async {
        bundle.adapter.enqueueJson(
          method: 'POST',
          path: '/download-requests/manual',
          statusCode: 201,
          body: _downloadTaskResponse(movieNumber: null),
        );

        await downloadsApi.createManualDownloadRequest(
          clientId: 3,
          mediaKind: ManualDownloadMediaKind.video,
          sourceUri: 'magnet:?xt=urn:btih:def',
          sourceKind: 'magnet',
          movieNumber: 'IGNORED',
          collectionId: 9,
          displayName: ' 我的视频 ',
        );

        expect(bundle.adapter.requests.single.body, <String, dynamic>{
          'client_id': 3,
          'media_kind': 'video',
          'source_uri': 'magnet:?xt=urn:btih:def',
          'source_kind': 'magnet',
          'collection_id': 9,
          'display_name': '我的视频',
          'delete_source_after_import': false,
        });
      },
    );

    test(
      'createManualTorrentDownloadRequest sends multipart fields and file',
      () async {
        bundle.adapter.enqueueJson(
          method: 'POST',
          path: '/download-requests/manual/torrent',
          statusCode: 201,
          body: _downloadTaskResponse(movieNumber: null),
        );

        final bytes = Uint8List.fromList(<int>[1, 2, 3, 4]);
        await downloadsApi.createManualTorrentDownloadRequest(
          clientId: 2,
          mediaKind: ManualDownloadMediaKind.video,
          torrentBytes: bytes,
          fileName: 'abc.torrent',
          collectionId: 9,
          displayName: '视频资源',
        );

        final body = bundle.adapter.requests.single.body as FormData;
        final fields = <String, String>{
          for (final entry in body.fields) entry.key: entry.value,
        };
        expect(fields, <String, String>{
          'client_id': '2',
          'media_kind': 'video',
          'collection_id': '9',
          'display_name': '视频资源',
          'delete_source_after_import': 'false',
        });
        expect(body.files, hasLength(1));
        expect(body.files.single.key, 'file');
        expect(body.files.single.value.filename, 'abc.torrent');
        expect(body.files.single.value.length, bytes.length);
      },
    );

    test(
      'deleteDownloadTask sends confirm_delete_files only when deleting files',
      () async {
        for (var i = 0; i < 2; i++) {
          bundle.adapter.enqueueJson(
            method: 'DELETE',
            path: '/download-tasks/7',
            statusCode: 204,
          );
        }

        await downloadsApi.deleteDownloadTask(7);
        await downloadsApi.deleteDownloadTask(7, deleteFiles: true);

        final withoutFiles = bundle.adapter.requests.first.uri.queryParameters;
        expect(withoutFiles['delete_files'], 'false');
        expect(withoutFiles.containsKey('confirm_delete_files'), isFalse);

        final withFiles = bundle.adapter.requests.last.uri.queryParameters;
        expect(withFiles['delete_files'], 'true');
        expect(withFiles['confirm_delete_files'], 'true');
      },
    );

    test(
      'triggerDownloadTaskBatchImport chunks ids over 1000 and merges results',
      () async {
        final ids = List<int>.generate(2500, (index) => index + 1);
        for (final body in const <Map<String, dynamic>>[
          <String, dynamic>{
            'accepted_count': 1000,
            'skipped_task_ids': <int>[],
          },
          <String, dynamic>{
            'accepted_count': 1000,
            'skipped_task_ids': <int>[],
          },
          <String, dynamic>{
            'accepted_count': 499,
            'skipped_task_ids': <int>[2500],
          },
        ]) {
          bundle.adapter.enqueueJson(
            method: 'POST',
            path: '/download-tasks/imports',
            statusCode: 202,
            body: body,
          );
        }

        final result = await downloadsApi.triggerDownloadTaskBatchImport(ids);

        final posts = bundle.adapter.requests;
        expect(posts, hasLength(3));
        expect(posts[0].body, <String, dynamic>{
          'task_ids': ids.sublist(0, 1000),
        });
        expect(posts[1].body, <String, dynamic>{
          'task_ids': ids.sublist(1000, 2000),
        });
        expect(posts[2].body, <String, dynamic>{'task_ids': ids.sublist(2000)});
        expect(result.acceptedCount, 2499);
        expect(result.skippedTaskIds, <int>[2500]);
      },
    );

    test('blacklistable falls back to import status for old responses', () {
      DownloadTaskDto parse(String importStatus, {bool? blacklistable}) =>
          DownloadTaskDto.fromJson(<String, dynamic>{
            'id': 1,
            'client_id': 1,
            'name': 'task',
            'remote_id': 'remote-1',
            'state': 'completed',
            'progress': 1,
            'import_status': importStatus,
            'blacklistable': blacklistable,
          });

      expect(parse('failed').blacklistable, isTrue);
      expect(parse('skipped').blacklistable, isTrue);
      expect(parse('completed').blacklistable, isFalse);
      expect(parse('failed', blacklistable: false).blacklistable, isFalse);
    });

    test(
      'getDownloadResources encodes protocol/client/deleted/indexer/availability params and parses page',
      () async {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/download-resources',
          body: <String, dynamic>{
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'record_id': 42,
                'resource_key': 'bt:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
                'media_kind': 'jav',
                'movie_number': 'ABC-001',
                'movie_title': '示例影片',
                'title': 'ABC-001 4K',
                'release_title': 'ABC-001.4K.MTeam',
                'protocol': 'torrent_magnet',
                'source_uri': 'https://pt.example.com/1.torrent',
                'redownload_uri':
                    'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
                'redownload_source_kind': 'magnet',
                'info_hash': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
                'indexer_names': <String>['M-Team', 'manual'],
                'client_ids': <int>[2],
                'latest_client_id': 2,
                'latest_client_name': '115-main',
                'latest_library_name': '115 网盘',
                'latest_state': 'submitted',
                'availability': 'missing',
                'available_library_names': const <String>[],
                'is_blacklisted': false,
                'last_submitted_at': '2026-12-10T08:00:00Z',
              },
            ],
            'page': 1,
            'page_size': 20,
            'total': 1,
            'protocol_counts': <String, int>{
              'ed2k': 2,
              'magnet': 3,
              'torrent_magnet': 1,
              'http': 0,
            },
            'available_indexers': <String>['M-Team', 'manual'],
            'has_deleted_clients': true,
          },
        );

        final page = await downloadsApi.getDownloadResources(
          protocols: const <String>['ed2k', 'torrent_magnet'],
          deletedClientOnly: true,
          indexerName: 'M-Team',
          availability: 'missing',
          search: 'ABC-001',
          includeBlacklisted: true,
        );

        final request = bundle.adapter.requests.single;
        expect(request.uri.queryParametersAll['protocol'], <String>[
          'ed2k',
          'torrent_magnet',
        ]);
        expect(request.uri.queryParameters['deleted_client_only'], 'true');
        expect(request.uri.queryParameters['indexer_name'], 'M-Team');
        expect(request.uri.queryParameters['availability'], 'missing');
        expect(request.uri.queryParameters['search'], 'ABC-001');
        expect(request.uri.queryParameters['include_blacklisted'], 'true');
        expect(page.protocolCounts.ed2k, 2);
        expect(page.protocolCounts.torrentMagnet, 1);
        expect(page.hasDeletedClients, isTrue);
        expect(page.availableIndexers, <String>['M-Team', 'manual']);
        expect(
          page.page.items.single.protocol,
          DownloadResourceProtocol.torrentMagnet,
        );
        expect(
          page.page.items.single.availability,
          DownloadResourceAvailability.missing,
        );
      },
    );

    test(
      'redownloadResource and batchRedownloadResources post expected payloads',
      () async {
        bundle.adapter.enqueueJson(
          method: 'POST',
          path: '/download-resources/42/redownload',
          statusCode: 201,
          body: _downloadTaskResponse(id: 301),
        );
        bundle.adapter.enqueueJson(
          method: 'POST',
          path: '/download-resources/redownload-batch',
          statusCode: 202,
          body: const <String, dynamic>{
            'task_run_id': 99,
            'task_key': 'download_resource_batch_redownload',
            'state': 'pending',
          },
        );

        final single = await downloadsApi.redownloadResource(
          recordId: 42,
          clientId: 7,
        );
        final batch = await downloadsApi.batchRedownloadResources(
          recordIds: const <int>[42, 43],
          clientId: 7,
          submitIntervalSeconds: 15,
          skipExistingMedia: true,
        );

        expect(single.created, isTrue);
        expect(single.task.id, 301);
        expect(bundle.adapter.requests.first.body, <String, dynamic>{
          'client_id': 7,
        });
        expect(batch.taskRunId, 99);
        expect(batch.taskKey, 'download_resource_batch_redownload');
        expect(bundle.adapter.requests.last.body, <String, dynamic>{
          'record_ids': <int>[42, 43],
          'client_id': 7,
          'submit_interval_seconds': 15,
          'skip_existing_media': true,
        });
      },
    );

    test(
      'searchCandidates parses source_kind and has_compatible_client with legacy defaults',
      () async {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/download-candidates',
          body: <Map<String, dynamic>>[
            <String, dynamic>{
              'source_uri':
                  'ed2k://|file|ABC-001.mp4|4096|0123456789abcdef0123456789abcdef|/',
              'source_kind': 'ed2k',
              'has_compatible_client': false,
              'indexer_name': 'ltxlib',
              'indexer_kind': 'bt',
              'resolved_client_id': 1,
              'resolved_client_name': 'qB',
              'download_clients': const <Map<String, dynamic>>[
                <String, dynamic>{'id': 1, 'name': 'qB'},
              ],
              'movie_number': 'ABC-001',
              'title': 'ABC-001-LTX',
              'size_bytes': 4096,
              'seeders': 0,
            },
            <String, dynamic>{
              'source_uri': 'magnet:?xt=urn:btih:abc',
              'has_compatible_client': 'unexpected',
              'indexer_name': 'mteam',
              'indexer_kind': 'pt',
              'resolved_client_id': 1,
              'resolved_client_name': 'qB',
              'download_clients': const <Map<String, dynamic>>[
                <String, dynamic>{'id': 1, 'name': 'qB'},
              ],
              'movie_number': 'ABC-001',
              'title': 'ABC-001-BT',
              'size_bytes': 2048,
              'seeders': 5,
            },
            <String, dynamic>{
              'source_uri': 'magnet:?xt=urn:btih:def',
              'indexer_name': 'mteam',
              'indexer_kind': 'pt',
              'resolved_client_id': 1,
              'resolved_client_name': 'qB',
              'download_clients': const <Map<String, dynamic>>[
                <String, dynamic>{'id': 1, 'name': 'qB'},
              ],
              'movie_number': 'ABC-001',
              'title': 'ABC-001-BT',
              'size_bytes': 2048,
              'seeders': 5,
            },
          ],
        );

        final items = await downloadsApi.searchCandidates(
          movieNumber: 'ABC-001',
        );

        expect(items, hasLength(3));
        expect(items[0].sourceKind, DownloadSourceKind.ed2k);
        expect(items[0].hasCompatibleClient, isFalse);
        expect(items[0].canSubmit, isFalse);
        expect(items[0].showsSeeders, isFalse);

        // 老后端省略新字段或返回非 bool 时保持可提交与展示做种数默认值。
        expect(items[1].sourceKind, isNull);
        expect(items[1].hasCompatibleClient, isTrue);
        expect(items[1].canSubmit, isTrue);
        expect(items[1].showsSeeders, isTrue);

        // 同标题同体积但不同资源地址的候选不能撞 submitKey。
        expect(items[1].submitKey, isNot(equals(items[2].submitKey)));
      },
    );
  });
}

Map<String, dynamic> _downloadTaskResponse({
  int id = 123,
  String? movieNumber = 'ABC-001',
}) {
  return <String, dynamic>{
    'task': <String, dynamic>{
      'id': id,
      'client_id': 2,
      'movie_number': movieNumber,
      'name': movieNumber ?? 'manual',
      'remote_id': 'remote-$id',
      'state': 'queued',
      'progress': 0.0,
      'import_status': 'pending',
      'created_at': '2026-03-10T08:10:00Z',
      'updated_at': '2026-03-10T08:10:00Z',
    },
    'created': true,
  };
}
