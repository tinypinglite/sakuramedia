import 'package:sakuramedia/app/demo/demo_catalog.dart';
import 'package:sakuramedia/app/demo/demo_serializers.dart';
import 'package:sakuramedia/app/demo/demo_state.dart';

/// 封装在线 Demo 的系统总览、活动通知、下载追片、媒体管理与配置类模拟接口。
class DemoSystemRoutes {
  DemoSystemRoutes(this.state, this.serializers);

  final DemoState state;
  final DemoSerializers serializers;

  /// 返回 `(statusCode, body)`；未命中时返回 `null`。
  (int, Object?)? handle({
    required String method,
    required String path,
    required Map<String, String> query,
    required Map<String, dynamic> body,
    required bool isEn,
  }) {
    // ── Status & Overview ────────────────────────────────────────────────
    if (method == 'GET' && path == '/status/capabilities') {
      return (200, const <String, dynamic>{
        'movie_similarity': true,
        'image_search': true,
      });
    }
    if (method == 'GET' && path == '/status/announcements') {
      return (200, const <String, dynamic>{'items': <Map<String, dynamic>>[]});
    }
    if (method == 'GET' && path == '/status') {
      final playable = state.movies.where((m) => m.canPlay).length;
      final subscribed = state.movies.where((m) => m.isSubscribed).length;
      final subActors = state.actors.where((a) => a.isSubscribed).length;
      final totalBytes =
          state.movies.where((m) => m.canPlay).fold<int>(
            0,
            (sum, m) => sum + (m.videoSource?.fileSizeBytes ?? 0),
          ) +
          state.videos.fold<int>(
            0,
            (sum, v) => sum + v.videoSource.fileSizeBytes,
          );
      return (200, <String, dynamic>{
        'backend_version': 'v0.18.0-demo',
        'actors': <String, dynamic>{
          'female_total': state.actors.length,
          'female_subscribed': subActors,
        },
        'movies': <String, dynamic>{
          'total': state.movies.length,
          'subscribed': subscribed,
          'playable': playable,
        },
        'media_files': <String, dynamic>{
          'total': playable + state.videos.length,
          'total_size_bytes': totalBytes,
        },
        'media_libraries': const <String, dynamic>{'total': 3},
        'thumbnails': const <String, dynamic>{
          'pending_media': 0,
          'retry_wait_media': 0,
          'terminal_failed_media': 0,
        },
      });
    }
    if (method == 'GET' && path == '/status/insights') {
      return (200, <String, dynamic>{
        'download_tasks': const <String, dynamic>{
          'downloading': 2,
          'importing': 0,
          'imported': 18,
          'import_failed': 0,
          'skipped': 1,
          'download_failed': 0,
          'total': 21,
        },
        'media_libraries': <Map<String, dynamic>>[
          <String, dynamic>{
            'library_id': 1,
            'name': isEn ? 'Local NAS' : '本地主库',
            'provider_key': 'local',
            'file_count': 12,
            'total_size_bytes': 840000000000,
            'space_total_bytes': 4000000000000,
            'space_used_bytes': 1920000000000,
            'space_free_bytes': 2080000000000,
          },
          <String, dynamic>{
            'library_id': 2,
            'name': isEn ? '115 Cloud' : '115 云盘',
            'provider_key': 'cloud115',
            'file_count': 6,
            'total_size_bytes': 420000000000,
            'space_total_bytes': 40000000000000,
            'space_used_bytes': 14200000000000,
            'space_free_bytes': 25800000000000,
          },
        ],
        'collections': <String, dynamic>{
          'playlists': <String, dynamic>{
            'count': state.playlists.length,
            'item_count': state.playlists.fold<int>(
              0,
              (sum, pl) => sum + pl.movieNumbers.length,
            ),
          },
          'video_collections': <String, dynamic>{
            'count': state.videoCollections.length,
            'item_count': state.videos.length,
          },
          'clip_collections': <String, dynamic>{
            'count': state.clipCollections.length,
            'item_count': state.clips.length,
          },
          'moment_collections': <String, dynamic>{
            'count': state.momentCollections.length,
            'item_count': state.points.length,
          },
        },
      });
    }
    if (method == 'GET' && path == '/status/watch-trend') {
      final range = query['range'] ?? '30d';
      final counts = const <int>[
        1, 0, 2, 1, 3, 2, 1, 0, 1, 2, 4, 2, 1, 0, 2,
        3, 1, 2, 1, 0, 2, 3, 2, 1, 2, 0, 1, 3, 2, 2,
      ];
      return (200, <String, dynamic>{
        'range': range,
        'granularity': 'day',
        'watched_movie_count': counts.fold<int>(0, (a, b) => a + b),
        'buckets': <Map<String, dynamic>>[
          for (var i = 0; i < counts.length; i++)
            <String, dynamic>{
              'period': '2026-11-${(i + 1).toString().padLeft(2, '0')}',
              'count': counts[i],
            },
        ],
      });
    }
    if (method == 'GET' && path == '/status/image-search') {
      return (200, const <String, dynamic>{
        'enabled': true,
        'healthy': true,
        'embedding_service': <String, dynamic>{
          'healthy': true,
          'space_id': 'siglip2-so400m',
          'dimension': 1152,
          'modalities': <String>['image', 'text'],
        },
        'indexing': <String, dynamic>{
          'pending_thumbnails': 0,
          'failed_thumbnails': 0,
        },
        'index_space': <String, dynamic>{
          'state': 'ready',
          'indexed_space_id': 'siglip2-so400m',
          'current_space_id': 'siglip2-so400m',
          'is_rebuilding': false,
        },
      });
    }

    // ── Activity, Notifications & Jobs ───────────────────────────────────
    if (method == 'GET' && path == '/system/activity/bootstrap') {
      final notifItems = state.notifications
          .map((n) => _notificationJson(n, isEn))
          .toList();
      final unread = state.notifications.where((n) => !n.isRead).length;
      final runs = _sampleTaskRuns(isEn);
      return (200, <String, dynamic>{
        'notifications': <String, dynamic>{
          'items': notifItems,
          'page': 1,
          'page_size': 20,
          'total': notifItems.length,
        },
        'unread_count': unread,
        'active_task_runs': const <Map<String, dynamic>>[],
        'task_runs': <String, dynamic>{
          'items': runs,
          'page': 1,
          'page_size': 20,
          'total': runs.length,
        },
      });
    }
    if (method == 'GET' && path == '/system/notifications') {
      final items = state.notifications
          .map((n) => _notificationJson(n, isEn))
          .toList();
      return (200, <String, dynamic>{
        'items': items,
        'page': 1,
        'page_size': 20,
        'total': items.length,
      });
    }
    if (method == 'PATCH' && path == '/system/notifications') {
      final isRead = body['is_read'] as bool? ?? true;
      final all = body['all'] as bool? ?? false;
      final ids = ((body['ids'] as List?) ?? const [])
          .whereType<num>()
          .map((e) => e.toInt())
          .toSet();
      var updated = 0;
      for (final item in state.notifications) {
        if (all || ids.contains(item.id)) {
          item.isRead = isRead;
          updated++;
        }
      }
      final unread = state.notifications.where((n) => !n.isRead).length;
      return (200, <String, dynamic>{
        'updated_count': updated,
        'unread_count': unread,
      });
    }
    if (method == 'GET' && path == '/system/task-runs/active') {
      return (200, const <Map<String, dynamic>>[]);
    }
    if (method == 'GET' && path == '/system/task-runs') {
      final runs = _sampleTaskRuns(isEn);
      return (200, <String, dynamic>{
        'items': runs,
        'page': 1,
        'page_size': 20,
        'total': runs.length,
      });
    }
    if (method == 'GET' && path == '/system/jobs') {
      final runs = _sampleTaskRuns(isEn);
      return (200, <Map<String, dynamic>>[
        <String, dynamic>{
          'task_key': 'media_thumbnail',
          'plugin_id': null,
          'cli_help': isEn
              ? 'Generate video keyframe thumbnails'
              : '生成媒体关键帧缩略图',
          'cron_expr': '*/15 * * * *',
          'manual_trigger_allowed': true,
          'disabled_reason': null,
          'params_schema': null,
          'last_task_run': runs[0],
        },
        <String, dynamic>{
          'task_key': 'actor_subscription_sync',
          'plugin_id': null,
          'cli_help': isEn
              ? 'Sync subscribed actress releases'
              : '同步订阅演员新作',
          'cron_expr': '0 4 * * *',
          'manual_trigger_allowed': true,
          'disabled_reason': null,
          'params_schema': null,
          'last_task_run': runs[1],
        },
        <String, dynamic>{
          'task_key': 'subscribed_movie_auto_download',
          'plugin_id': null,
          'cli_help': isEn
              ? 'Search & auto-download subscribed movies'
              : '追片订阅自动检索并下载',
          'cron_expr': '*/30 * * * *',
          'manual_trigger_allowed': true,
          'disabled_reason': null,
          'params_schema': null,
          'last_task_run': runs[2],
        },
      ]);
    }
    if (method == 'POST' &&
        RegExp(r'^/system/jobs/[^/]+/runs$').hasMatch(path)) {
      final key = path.split('/')[3];
      return (202, <String, dynamic>{
        'task_run_id': state.nextId(),
        'task_key': key,
        'state': 'completed',
      });
    }

    // ── Download Selection Policy & Subscriptions ────────────────────────
    if (method == 'GET' && path == '/download-selection-policy') {
      return (200, <String, dynamic>{
        'rules': state.selectionPolicyRules,
        'version': state.selectionPolicyVersion,
        'created_at': '2026-11-01T00:00:00Z',
        'updated_at': '2026-12-14T09:00:00Z',
      });
    }
    if (method == 'PUT' && path == '/download-selection-policy') {
      final rules = body['rules'];
      if (rules is Map) {
        state.selectionPolicyRules = Map<String, dynamic>.from(rules);
        state.selectionPolicyVersion++;
      }
      return (200, <String, dynamic>{
        'rules': state.selectionPolicyRules,
        'version': state.selectionPolicyVersion,
        'created_at': '2026-11-01T00:00:00Z',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    if (method == 'POST' && path == '/download-selection-policy/preview') {
      final movieNumber = (body['movie_number'] as String?) ?? 'SKR-042';
      final rules = body['rules'] is Map
          ? Map<String, dynamic>.from(body['rules'] as Map)
          : state.selectionPolicyRules;
      return (
        200,
        serializers.evaluateSelectionPolicyPreview(
          movieNumber: movieNumber,
          rules: rules,
          isEn: isEn,
          draft: true,
        ),
      );
    }
    if (method == 'GET' && path == '/download-candidates') {
      final movieNumber = query['movie_number'] ?? 'SKR-042';
      final preview = serializers.evaluateSelectionPolicyPreview(
        movieNumber: movieNumber,
        rules: state.selectionPolicyRules,
        isEn: isEn,
        draft: false,
      );
      return (200, preview['candidates']);
    }
    if (method == 'GET' && path == '/movie-subscriptions/status-counts') {
      final subs = state.movies.where((m) => m.isSubscribed).toList();
      final counts = <String, int>{
        'imported': 0,
        'downloading': 0,
        'import_failed': 0,
        'exhausted': 0,
        'failed': 0,
        'missing': 0,
        'pending': 0,
      };
      for (final m in subs) {
        counts[m.subscriptionStatus] = (counts[m.subscriptionStatus] ?? 0) + 1;
      }
      return (200, <String, dynamic>{'total': subs.length, 'counts': counts});
    }
    if (method == 'GET' && path == '/movie-subscriptions') {
      final statusFilter = query['status'];
      final keyword = (query['query'] ?? '').trim().toLowerCase();
      final subs = state.movies.where((m) {
        if (!m.isSubscribed) return false;
        if (statusFilter != null &&
            statusFilter.isNotEmpty &&
            statusFilter != 'all' &&
            m.subscriptionStatus != statusFilter) {
          return false;
        }
        if (keyword.isNotEmpty &&
            !m.movieNumber.toLowerCase().contains(keyword) &&
            !m.title(isEn).toLowerCase().contains(keyword)) {
          return false;
        }
        return true;
      }).toList();
      final page = int.tryParse(query['page'] ?? '') ?? 1;
      final pageSize = int.tryParse(query['page_size'] ?? '') ?? 20;
      return (
        200,
        serializers.paginate(
          subs,
          page: page,
          pageSize: pageSize,
          encode: (m) => <String, dynamic>{
            'movie_id': m.id,
            'movie_number': m.movieNumber,
            'title': m.title(isEn),
            'cover_image': <String, dynamic>{
              'id': 100 + m.id,
              'origin': demoPosterPath(m.posterIndex),
            },
            'thin_cover_image': null,
            'release_date': m.releaseDate,
            'subscribed_at': '2026-12-10T12:00:00Z',
            'status': m.subscriptionStatus,
            'is_fresh': m.subscriptionStatus == 'pending',
            'attempt_count': m.attemptCount,
            'attempt_limit': 6,
            'last_searched_at': m.attemptCount > 0
                ? '2026-12-14T08:00:00Z'
                : null,
            'last_error': null,
            'import_status': m.canPlay ? 'imported' : null,
            'import_status_label': null,
            'dead_download_task_count': 0,
            'media_count': m.canPlay ? 1 : 0,
          },
        ),
      );
    }
    if (method == 'GET' && path == '/download-tasks') {
      return (200, <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'client_id': 1,
            'client_name': 'qBittorrent NAS',
            'movie_number': 'YZN-063',
            'name': 'YZN-063.4K.2160p.WEB-DL.H265.中字-C',
            'info_hash': 'demo111122223333444455556666777788889999',
            'save_path': '/downloads/sakura/YZN-063',
            'progress': 0.72,
            'download_state': 'downloading',
            'import_status': 'pending',
            'size_bytes': 11811160064,
            'download_speed_bytes': 18450000,
            'created_at': '2026-12-14T08:30:00Z',
            'updated_at': '2026-12-14T09:30:00Z',
          },
          <String, dynamic>{
            'id': 2,
            'client_id': 1,
            'client_name': 'qBittorrent NAS',
            'movie_number': 'SKR-042',
            'name': 'SKR-042.1080p.BluRay.中文字幕-C',
            'info_hash': 'demo999988887777666655554444333322221111',
            'save_path': '/downloads/sakura/SKR-042',
            'progress': 1.0,
            'download_state': 'completed',
            'import_status': 'imported',
            'size_bytes': 5905580032,
            'download_speed_bytes': 0,
            'created_at': '2026-12-12T10:00:00Z',
            'updated_at': '2026-12-12T10:42:00Z',
          },
        ],
        'page': 1,
        'page_size': 20,
        'total': 2,
      });
    }
    if (method == 'GET' && path == '/download-resources') {
      return (200, const <String, dynamic>{
        'items': <Map<String, dynamic>>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      });
    }

    // ── Media Management, Media Tags & Libraries ─────────────────────────
    if (method == 'GET' && path == '/media') {
      final kind = query['kind'] ?? 'all';
      final search = (query['search'] ?? '').trim().toLowerCase();
      final items = <Map<String, dynamic>>[];
      if (kind == 'all' || kind == 'jav') {
        for (final m in state.movies.where((m) => m.canPlay)) {
          final fileName = '${m.movieNumber}-${m.videoSource!.slug}.mp4';
          if (search.isNotEmpty && !fileName.toLowerCase().contains(search)) {
            continue;
          }
          items.add(<String, dynamic>{
            'id': m.mediaId,
            'kind': 'jav',
            'movie_number': m.movieNumber,
            'video_item_id': null,
            'title': m.title(isEn),
            'cover_image': <String, dynamic>{
              'id': 100 + m.id,
              'origin': demoPosterPath(m.posterIndex),
            },
            'library_id': m.libraryId ?? 1,
            'library_name': serializers.libraryName(m.libraryId, isEn),
            'library_mode': 'managed',
            'relative_path': '${m.movieNumber}/$fileName',
            'match_status': 'matched',
            'file_name': fileName,
            'file_size_bytes': m.videoSource!.fileSizeBytes,
            'duration_seconds': m.videoSource!.durationSeconds,
            'resolution': m.videoSource!.resolution,
            'valid': true,
            'heat': m.heat,
            'created_at': '2026-12-10T10:00:00Z',
            'updated_at': '2026-12-14T09:00:00Z',
            'thumbnail_generation_state': 'succeeded',
            'tags': <Map<String, dynamic>>[
              for (final tid in m.mediaTagIds)
                for (final t in state.mediaTags)
                  if (t.id == tid)
                    <String, dynamic>{'id': t.id, 'name': t.name(isEn)},
            ],
            'video_info': <String, dynamic>{
              'video': <String, dynamic>{
                'codec_name': 'h264',
                'bit_rate': m.videoSource!.bitRate,
                'frame_rate': m.videoSource!.frameRate,
              },
              'container': <String, dynamic>{'bit_rate': m.videoSource!.bitRate},
            },
          });
        }
      }
      if (kind == 'all' || kind == 'video') {
        for (final v in state.videos) {
          final fileName = '${v.videoSource.slug}.mp4';
          if (search.isNotEmpty && !fileName.toLowerCase().contains(search)) {
            continue;
          }
          items.add(<String, dynamic>{
            'id': v.mediaId,
            'kind': 'video',
            'movie_number': null,
            'video_item_id': v.id,
            'title': v.title(isEn),
            'cover_image': <String, dynamic>{
              'id': v.id,
              'origin': v.coverOrigin,
            },
            'library_id': 3,
            'library_name': serializers.libraryName(3, isEn),
            'library_mode': 'managed',
            'relative_path': 'videos/$fileName',
            'match_status': 'matched',
            'file_name': fileName,
            'file_size_bytes': v.videoSource.fileSizeBytes,
            'duration_seconds': v.videoSource.durationSeconds,
            'resolution': v.videoSource.resolution,
            'valid': true,
            'created_at': v.createdAt,
            'updated_at': v.createdAt,
            'thumbnail_generation_state': 'succeeded',
            'tags': const <Map<String, dynamic>>[],
          });
        }
      }
      final page = int.tryParse(query['page'] ?? '') ?? 1;
      final pageSize = int.tryParse(query['page_size'] ?? '') ?? 20;
      return (
        200,
        serializers.paginate(
          items,
          page: page,
          pageSize: pageSize,
          encode: (item) => item,
        ),
      );
    }
    if (method == 'GET' &&
        (path == '/media/invalid' ||
            path == '/media/duplicates' ||
            path == '/media/multi-version-movies' ||
            path == '/imports')) {
      return (200, const <String, dynamic>{
        'items': <Map<String, dynamic>>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      });
    }
    if (method == 'GET' && path == '/media-tags') {
      return (200, <Map<String, dynamic>>[
        for (final t in state.mediaTags)
          <String, dynamic>{
            'id': t.id,
            'name': t.name(isEn),
            'include_terms': t.includeTerms,
            'exclude_terms': t.excludeTerms,
            'enabled': t.enabled,
            'media_count': state.movies
                .where((m) => m.mediaTagIds.contains(t.id))
                .length,
          },
      ]);
    }
    if (method == 'GET' && path == '/storage-connections/providers') {
      return (200, <Map<String, dynamic>>[
        <String, dynamic>{
          'provider_key': 'local',
          'display_name': isEn ? 'Local Filesystem' : '本地文件系统',
          'connection_config_fields': const <Map<String, dynamic>>[],
          'managed_library_config_fields': const <Map<String, dynamic>>[],
          'supports_external_scan': true,
          'supports_external_scan_sidecars': true,
          'supports_connection_browse': true,
        },
        <String, dynamic>{
          'provider_key': 'cloud115',
          'display_name': isEn ? '115 Cloud Drive' : '115 网盘',
          'connection_config_fields': const <Map<String, dynamic>>[],
          'managed_library_config_fields': const <Map<String, dynamic>>[],
          'supports_external_scan': true,
          'supports_external_scan_sidecars': false,
          'supports_connection_browse': true,
        },
      ]);
    }
    if (method == 'GET' && path == '/storage-connections') {
      return (200, <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'name': isEn ? 'Local Storage' : '本地存储',
          'provider_key': 'local',
          'provider_display_name': isEn ? 'Local Filesystem' : '本地文件系统',
          'connection_config': const <String, dynamic>{'root_path': '/data/media'},
          'library_count': 2,
          'supports_external_scan': true,
          'supports_external_scan_sidecars': true,
          'supports_connection_browse': true,
          'space_usage': const <String, dynamic>{
            'total_bytes': 4000000000000,
            'used_bytes': 1920000000000,
            'free_bytes': 2080000000000,
          },
          'created_at': '2026-01-01T00:00:00Z',
          'updated_at': '2026-12-14T00:00:00Z',
        },
        <String, dynamic>{
          'id': 2,
          'name': isEn ? '115 Cloud' : '115 网盘',
          'provider_key': 'cloud115',
          'provider_display_name': isEn ? '115 Cloud Drive' : '115 网盘',
          'connection_config': const <String, dynamic>{},
          'account_key': 'demo-115-vip',
          'library_count': 1,
          'supports_external_scan': true,
          'supports_external_scan_sidecars': false,
          'supports_connection_browse': true,
          'space_usage': const <String, dynamic>{
            'total_bytes': 40000000000000,
            'used_bytes': 14200000000000,
            'free_bytes': 25800000000000,
          },
          'created_at': '2026-03-01T00:00:00Z',
          'updated_at': '2026-12-14T00:00:00Z',
        },
      ]);
    }
    if (method == 'GET' && path == '/media-libraries/providers') {
      return (200, const <Map<String, dynamic>>[]);
    }
    if (method == 'GET' && path == '/media-libraries') {
      return (200, _mediaLibrariesJson(isEn));
    }
    final libDetailMatch = RegExp(r'^/media-libraries/(\d+)$').firstMatch(path);
    if (method == 'GET' && libDetailMatch != null) {
      final id = int.parse(libDetailMatch.group(1)!);
      final found = _mediaLibrariesJson(
        isEn,
      ).where((lib) => lib['id'] == id).firstOrNull;
      return found == null ? (404, _error('not_found', 'Not found')) : (200, found);
    }
    final libBrowseMatch = RegExp(
      r'^/media-libraries/(\d+)/browse$',
    ).firstMatch(path);
    if (method == 'GET' && libBrowseMatch != null) {
      final libId = int.parse(libBrowseMatch.group(1)!);
      final matchedMovies = state.movies
          .where((m) => m.canPlay && (m.libraryId == libId || libId == 1))
          .toList();
      final items = <Map<String, dynamic>>[
        if (libId == 3)
          for (final v in state.videos)
            <String, dynamic>{
              'media_id': v.mediaId,
              'kind': 'video',
              'video_item_id': v.id,
              'title': v.title(isEn),
              'file_name': '${v.videoSource.slug}.mp4',
              'relative_path': '${v.videoSource.slug}.mp4',
              'folder_path': '',
              'duration_seconds': v.videoSource.durationSeconds,
              'file_size_bytes': v.videoSource.fileSizeBytes,
              'resolution': v.videoSource.resolution,
              'valid': true,
              'match_status': 'matched',
              'cover_image': <String, dynamic>{
                'id': v.id,
                'origin': v.coverOrigin,
              },
              'play_url': v.videoSource.playUrl,
              'play_provider_key': 'local',
              'created_at': v.createdAt,
            }
        else
          for (final m in matchedMovies)
            <String, dynamic>{
              'media_id': m.mediaId,
              'kind': 'jav',
              'movie_number': m.movieNumber,
              'title': m.title(isEn),
              'file_name': '${m.movieNumber}-${m.videoSource!.slug}.mp4',
              'relative_path':
                  '${m.movieNumber}/${m.movieNumber}-${m.videoSource!.slug}.mp4',
              'folder_path': '',
              'duration_seconds': m.videoSource!.durationSeconds,
              'file_size_bytes': m.videoSource!.fileSizeBytes,
              'resolution': m.videoSource!.resolution,
              'valid': true,
              'match_status': 'matched',
              'cover_image': <String, dynamic>{
                'id': 100 + m.id,
                'origin': demoPosterPath(m.posterIndex),
              },
              'play_url': m.videoSource!.playUrl,
              'play_provider_key': libId == 2 ? 'cloud115' : 'local',
              'created_at': '2026-12-10T10:00:00Z',
            },
      ];
      return (200, <String, dynamic>{
        'library': _mediaLibrariesJson(
          isEn,
        ).firstWhere((lib) => lib['id'] == libId, orElse: () => _mediaLibrariesJson(isEn).first),
        'folder_path': '',
        'breadcrumbs': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': serializers.libraryName(libId, isEn),
            'path': '',
          },
        ],
        'subfolders': const <Map<String, dynamic>>[],
        'media': <String, dynamic>{
          'items': items,
          'page': 1,
          'page_size': 24,
          'total': items.length,
        },
      });
    }

    // ── Settings, Plugins, Download Clients, Indexers, STRM, Account ─────
    if (method == 'GET' && path == '/config') {
      return (200, <String, dynamic>{'values': state.configValues});
    }
    if (method == 'PATCH' && path == '/config') {
      return (200, <String, dynamic>{
        'values': state.configValues,
        'restart_required': const <String>[],
      });
    }
    if (method == 'GET' && path == '/system/plugins') {
      return (200, <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'metadata.r18dev',
          'display_name': 'R18.dev Metadata',
          'version': '1.4.0',
          'host_api_version': 18,
          'enabled': true,
          'load_status': 'ok',
          'test_capabilities': const <String>['metadata'],
          'test_movie_number': 'SKR-042',
        },
        <String, dynamic>{
          'plugin_id': 'metadata.javdb',
          'display_name': 'JavDB Metadata & Rankings',
          'version': '2.1.0',
          'host_api_version': 18,
          'enabled': true,
          'load_status': 'ok',
          'test_capabilities': const <String>['metadata', 'stats', 'reviews'],
          'test_movie_number': 'SKR-042',
        },
        <String, dynamic>{
          'plugin_id': 'storage.cloud115',
          'display_name': isEn ? '115 Cloud Storage' : '115 网盘存储插件',
          'version': '1.2.0',
          'host_api_version': 18,
          'enabled': true,
          'load_status': 'ok',
          'test_capabilities': const <String>[],
        },
      ]);
    }
    if (method == 'GET' && path == '/system/plugins/bindings') {
      return (200, <String, dynamic>{
        'stats_source': 'plugin.demo.stats',
        'review_source': 'plugin.demo.reviews',
        'stats_fields': <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'score',
            'label': isEn ? 'Rating' : '评分',
            'format': 'decimal',
          },
          <String, dynamic>{
            'key': 'watched_count',
            'label': isEn ? 'Watched' : '看过',
            'format': 'integer',
          },
          <String, dynamic>{
            'key': 'want_watch_count',
            'label': isEn ? 'Want to watch' : '想看',
            'format': 'integer',
          },
          <String, dynamic>{
            'key': 'comment_count',
            'label': isEn ? 'Comments' : '评论',
            'format': 'integer',
          },
        ],
        'available_stats_sources': const <Map<String, dynamic>>[],
        'available_review_sources': const <Map<String, dynamic>>[],
      });
    }
    if (method == 'GET' && path == '/system/metadata-sources') {
      return (200, const <Map<String, dynamic>>[
        <String, dynamic>{
          'plugin_id': 'metadata.r18dev',
          'display_name': 'R18.dev',
          'priority': 1,
          'enabled': true,
        },
        <String, dynamic>{
          'plugin_id': 'metadata.javdb',
          'display_name': 'JavDB',
          'priority': 2,
          'enabled': true,
        },
      ]);
    }
    if (method == 'GET' && path == '/system/metadata-sources/field-priorities') {
      return (200, const <String, dynamic>{
        'field_priorities': <String, List<String>>{
          'base': <String>['metadata.r18dev', 'metadata.javdb'],
          'title': <String>['metadata.r18dev', 'metadata.javdb'],
          'summary': <String>['metadata.r18dev'],
          'images': <String>['metadata.r18dev', 'metadata.javdb'],
          'actors': <String>['metadata.r18dev', 'metadata.javdb'],
          'tags': <String>['metadata.javdb'],
        },
      });
    }
    if (method == 'GET' && path == '/system/movie-translation/settings') {
      return (200, state.movieTranslationSettings);
    }
    if (method == 'PUT' && path == '/system/movie-translation/settings') {
      state.movieTranslationSettings = <String, dynamic>{
        ...state.movieTranslationSettings,
        ...body,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      return (200, state.movieTranslationSettings);
    }
    if (method == 'POST' && path == '/system/movie-translation/reset') {
      return (200, const <String, dynamic>{'reset_count': 12});
    }
    if (method == 'GET' && path == '/download-clients') {
      return (200, const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'name': 'qBittorrent NAS',
          'library_id': 1,
          'provider_config': <String, dynamic>{
            'base_url': 'http://qbittorrent:8080',
          },
          'supported_source_kinds': <String>['magnet', 'torrent'],
        },
      ]);
    }
    if (method == 'GET' && path == '/indexer-settings') {
      return (200, const <String, dynamic>{
        'indexers': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'name': 'M-Team PT',
            'url': 'https://prowlarr.demo.local/1/api',
            'kind': 'pt',
            'api_key': 'demo-key-pt',
            'download_clients': <Map<String, dynamic>>[
              <String, dynamic>{'id': 1, 'name': 'qBittorrent NAS'},
            ],
          },
          <String, dynamic>{
            'id': 2,
            'name': 'Sukebei BT',
            'url': 'https://prowlarr.demo.local/2/api',
            'kind': 'bt',
            'api_key': 'demo-key-bt',
            'download_clients': <Map<String, dynamic>>[
              <String, dynamic>{'id': 1, 'name': 'qBittorrent NAS'},
            ],
          },
        ],
      });
    }
    if (method == 'GET' && path == '/strm-export') {
      return (200, state.strmSettings);
    }
    if (method == 'PATCH' && path == '/strm-export') {
      state.strmSettings = <String, dynamic>{...state.strmSettings, ...body};
      return (200, state.strmSettings);
    }
    if (method == 'GET' && path == '/account') {
      return (200, <String, dynamic>{
        'username': 'demo',
        'language': state.accountLanguage,
        'created_at': '2026-01-01T00:00:00Z',
        'last_login_at': '2026-12-14T09:00:00Z',
      });
    }
    if (method == 'PATCH' && path == '/account') {
      if (body['language'] is String) {
        state.accountLanguage = body['language'] as String;
      }
      return (200, <String, dynamic>{
        'username': 'demo',
        'language': state.accountLanguage,
        'created_at': '2026-01-01T00:00:00Z',
        'last_login_at': '2026-12-14T09:00:00Z',
      });
    }
    if (method == 'GET' && path == '/account/api-keys') {
      return (200, state.apiKeys);
    }
    if (method == 'POST' && path == '/account/api-keys') {
      final id = state.nextId();
      final name = (body['name'] as String?)?.trim();
      final created = <String, dynamic>{
        'id': id,
        'name': (name == null || name.isEmpty) ? 'Demo Key #$id' : name,
        'key_hint': 'sk_demo_****$id',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'last_used_at': null,
        'recoverable': true,
      };
      state.apiKeys.add(created);
      return (201, <String, dynamic>{...created, 'key': 'sk_demo_live_$id'});
    }
    if (method == 'GET' &&
        RegExp(r'^/account/api-keys/\d+/secret$').hasMatch(path)) {
      return (200, const <String, dynamic>{
        'key': 'sk_demo_live_preview_token_only',
      });
    }
    final delKeyMatch = RegExp(r'^/account/api-keys/(\d+)$').firstMatch(path);
    if (method == 'DELETE' && delKeyMatch != null) {
      final id = int.parse(delKeyMatch.group(1)!);
      state.apiKeys.removeWhere((k) => k['id'] == id);
      return (204, null);
    }

    // Diagnostic probes -> report healthy in Demo
    if (method == 'POST' &&
        (path.endsWith('/test') || path == '/indexer-settings/test')) {
      return (200, <String, dynamic>{
        'healthy': true,
        'ok': true,
        'status': 'ok',
        'query': 'SKR-042',
        'indexers_checked': 2,
        'result_count': 6,
        'elapsed_ms': 42,
        'error': null,
        'checks': <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'connectivity',
            'status': 'ok',
            'message': isEn ? 'Demo simulated check passed' : '演示模式连通性检测通过',
          },
        ],
      });
    }

    return null;
  }

  List<Map<String, dynamic>> _mediaLibrariesJson(bool isEn) {
    return <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': isEn ? 'Local NAS' : '本地主库',
        'connection_id': 1,
        'connection_name': isEn ? 'Local Storage' : '本地存储',
        'provider_key': 'local',
        'library_mode': 'managed',
        'content_kind': 'jav',
        'library_config': const <String, dynamic>{'root_path': '/data/media/jav'},
        'provider_config': const <String, dynamic>{'root_path': '/data/media/jav'},
        'default_view_mode': 'auto',
        'item_count': 12,
        'valid_media_count': 12,
        'invalid_media_count': 0,
        'unmatched_count': 0,
        'preview_covers': <Map<String, dynamic>>[
          <String, dynamic>{'origin': demoPosterPath(0)},
          <String, dynamic>{'origin': demoPosterPath(1)},
          <String, dynamic>{'origin': demoPosterPath(2)},
        ],
        'created_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-12-14T00:00:00Z',
      },
      <String, dynamic>{
        'id': 2,
        'name': isEn ? '115 Cloud' : '115 云盘',
        'connection_id': 2,
        'connection_name': isEn ? '115 Cloud' : '115 网盘',
        'provider_key': 'cloud115',
        'library_mode': 'external_scan',
        'content_kind': 'jav',
        'library_config': const <String, dynamic>{'cid': '289104'},
        'provider_config': const <String, dynamic>{'cid': '289104'},
        'default_view_mode': 'auto',
        'item_count': 6,
        'valid_media_count': 6,
        'invalid_media_count': 0,
        'unmatched_count': 0,
        'preview_covers': <Map<String, dynamic>>[
          <String, dynamic>{'origin': demoPosterPath(3)},
          <String, dynamic>{'origin': demoPosterPath(4)},
          <String, dynamic>{'origin': demoPosterPath(5)},
        ],
        'created_at': '2026-03-01T00:00:00Z',
        'updated_at': '2026-12-14T00:00:00Z',
      },
      <String, dynamic>{
        'id': 3,
        'name': isEn ? 'PornBox Videos' : '独立视频库',
        'connection_id': 1,
        'connection_name': isEn ? 'Local Storage' : '本地存储',
        'provider_key': 'local',
        'library_mode': 'managed',
        'content_kind': 'video',
        'library_config': const <String, dynamic>{'root_path': '/data/media/videos'},
        'provider_config': const <String, dynamic>{'root_path': '/data/media/videos'},
        'default_view_mode': 'auto',
        'item_count': state.videos.length,
        'valid_media_count': state.videos.length,
        'invalid_media_count': 0,
        'unmatched_count': 0,
        'preview_covers': <Map<String, dynamic>>[
          for (final v in state.videos.take(3))
            <String, dynamic>{'origin': v.coverOrigin},
        ],
        'created_at': '2026-06-01T00:00:00Z',
        'updated_at': '2026-12-14T00:00:00Z',
      },
    ];
  }

  Map<String, dynamic> _notificationJson(
    DemoNotificationRecord n,
    bool isEn,
  ) => <String, dynamic>{
    'id': n.id,
    'category': n.category,
    'title': isEn ? n.titleEn : n.titleZh,
    'content': isEn ? n.contentEn : n.contentZh,
    'is_read': n.isRead,
    'created_at': n.createdAt,
  };

  List<Map<String, dynamic>> _sampleTaskRuns(bool isEn) => <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 901,
      'task_key': 'media_thumbnail',
      'task_name': isEn ? 'Thumbnail Generation' : '关键帧缩略图生成',
      'trigger_type': 'scheduled',
      'state': 'completed',
      'progress_current': 4,
      'progress_total': 4,
      'progress_text': isEn ? '4 / 4 videos indexed' : '4 / 4 部视频已抽帧',
      'result_text': isEn ? '142 keyframes extracted' : '共提取 142 张关键帧缩略图',
      'result_summary': const <String, dynamic>{'succeeded': 4, 'failed': 0},
      'error_message': null,
      'started_at': '2026-12-14T08:55:00Z',
      'finished_at': '2026-12-14T08:56:12Z',
      'created_at': '2026-12-14T08:55:00Z',
      'updated_at': '2026-12-14T08:56:12Z',
      'has_warning': false,
    },
    <String, dynamic>{
      'id': 902,
      'task_key': 'actor_subscription_sync',
      'task_name': isEn ? 'Subscribed Actress Sync' : '订阅女优新作同步',
      'trigger_type': 'scheduled',
      'state': 'completed',
      'progress_current': 4,
      'progress_total': 4,
      'progress_text': isEn ? 'Synced 4 subscribed actresses' : '已同步 4 位订阅演员',
      'result_text': isEn ? '2 new releases queued' : '发现 2 部新作并加入订阅',
      'result_summary': const <String, dynamic>{'synced': 4, 'added': 2},
      'error_message': null,
      'started_at': '2026-12-14T04:00:00Z',
      'finished_at': '2026-12-14T04:00:18Z',
      'created_at': '2026-12-14T04:00:00Z',
      'updated_at': '2026-12-14T04:00:18Z',
      'has_warning': false,
    },
    <String, dynamic>{
      'id': 903,
      'task_key': 'subscribed_movie_auto_download',
      'task_name': isEn ? 'Auto-Download Matcher' : '追片自动选源下载',
      'trigger_type': 'manual',
      'state': 'completed',
      'progress_current': 5,
      'progress_total': 5,
      'progress_text': isEn ? 'Evaluated 5 subscriptions' : '已评估 5 部订阅影片',
      'result_text': isEn ? '2 torrents sent to qBittorrent' : '已推送 2 个高优选种子',
      'result_summary': const <String, dynamic>{'submitted': 2, 'skipped': 3},
      'error_message': null,
      'started_at': '2026-12-14T08:15:00Z',
      'finished_at': '2026-12-14T08:15:09Z',
      'created_at': '2026-12-14T08:15:00Z',
      'updated_at': '2026-12-14T08:15:09Z',
      'has_warning': false,
    },
  ];

  Map<String, dynamic> _error(String code, String message) => <String, dynamic>{
    'error': <String, dynamic>{'code': code, 'message': message},
  };
}
