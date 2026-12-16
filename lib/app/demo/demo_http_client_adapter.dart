import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:sakuramedia/app/demo/demo_catalog.dart';
import 'package:sakuramedia/app/demo/demo_serializers.dart';
import 'package:sakuramedia/app/demo/demo_state.dart';
import 'package:sakuramedia/app/demo/demo_system_routes.dart';

/// 纯前端内存模拟后端适配器：拦截 [ApiClient] 发出的全部业务 REST/SSE 请求。
///
/// 静态资源请求（`/demo-assets/...`）会透传给 [assetFallbackAdapter]，
/// 使播放器内「按当前帧以图搜片」等调用 `apiClient.getBytes(...)` 的路径在浏览器中同样拿到真实图片字节。
class DemoHttpClientAdapter implements HttpClientAdapter {
  DemoHttpClientAdapter({
    required this.state,
    this.assetFallbackAdapter,
    String basePathPrefix = '',
  }) : _basePathPrefix = _normalizePrefix(basePathPrefix),
       _serializers = DemoSerializers(state) {
    _systemRoutes = DemoSystemRoutes(state, _serializers);
  }

  final DemoState state;
  final HttpClientAdapter? assetFallbackAdapter;
  final String _basePathPrefix;
  final DemoSerializers _serializers;
  late final DemoSystemRoutes _systemRoutes;

  static String _normalizePrefix(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return '';
    final withLeading = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return withLeading.endsWith('/')
        ? withLeading.substring(0, withLeading.length - 1)
        : withLeading;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final rawUriPath = options.uri.path;
    if (rawUriPath.contains('/demo-assets/')) {
      final fallback = assetFallbackAdapter;
      if (fallback != null) {
        return fallback.fetch(options, requestStream, cancelFuture);
      }
      // VM 单元测试无静态文件服务器时返回 1x1 占位字节，避免测试走真实网络。
      return ResponseBody.fromBytes(
        const <int>[0x52, 0x49, 0x46, 0x46],
        200,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>['image/webp'],
        },
      );
    }

    final method = options.method.toUpperCase();
    final path = _resolveApiPath(options);
    final query = options.uri.queryParameters;
    final isEn = _isEnglish(options);
    final body = await _parseBody(options, requestStream);

    if (method == 'POST' && path == '/movies/metadata-imports') {
      return _buildOnlineSearchSse(body, isEn: isEn);
    }

    final result =
        _handleDomainRoute(
          method: method,
          path: path,
          query: query,
          body: body,
          isEn: isEn,
        ) ??
        _systemRoutes.handle(
          method: method,
          path: path,
          query: query,
          body: body,
          isEn: isEn,
        );

    if (result != null) {
      final (status, payload) = result;
      if (status == 204 || payload == null) {
        return ResponseBody.fromString('', status);
      }
      return _jsonResponse(payload, statusCode: status);
    }

    // 兜底：对纯演示环境中无需真实宿主机支持的操作给出温和提示，不让页面报错崩溃。
    if (method == 'GET') {
      return _jsonResponse(const <String, dynamic>{}, statusCode: 200);
    }
    return _jsonResponse(<String, dynamic>{
      'error': <String, dynamic>{
        'code': 'demo_mode_unsupported',
        'message': isEn
            ? 'This server action is simulated-only in Live Demo. Self-host SakuraMedia to run it.'
            : '当前为在线体验模式，该宿主机操作暂未开放，欢迎参考部署指南自行搭建。',
      },
    }, statusCode: 400);
  }

  @override
  void close({bool force = false}) {
    assetFallbackAdapter?.close(force: force);
  }

  String _resolveApiPath(RequestOptions options) {
    final directPath = options.path.trim();
    if (directPath.startsWith('/')) {
      final qIndex = directPath.indexOf('?');
      return qIndex >= 0 ? directPath.substring(0, qIndex) : directPath;
    }
    var uriPath = options.uri.path;
    if (_basePathPrefix.isNotEmpty && uriPath.startsWith(_basePathPrefix)) {
      uriPath = uriPath.substring(_basePathPrefix.length);
    }
    return uriPath.startsWith('/') ? uriPath : '/$uriPath';
  }

  bool _isEnglish(RequestOptions options) {
    final header =
        (options.headers['Accept-Language'] ??
                options.headers['accept-language'])
            ?.toString()
            .toLowerCase() ??
        '';
    return header.startsWith('en');
  }

  Future<Map<String, dynamic>> _parseBody(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
  ) async {
    final data = options.data;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is FormData) {
      return <String, dynamic>{
        for (final field in data.fields) field.key: field.value,
      };
    }
    if (data is String && data.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    if (requestStream != null) {
      try {
        final chunks = await requestStream.toList();
        final bytes = chunks.expand((c) => c).toList();
        if (bytes.isNotEmpty) {
          final text = utf8.decode(bytes, allowMalformed: true).trim();
          if (text.startsWith('{')) {
            final decoded = jsonDecode(text);
            if (decoded is Map) return Map<String, dynamic>.from(decoded);
          }
        }
      } catch (_) {}
    }
    return const <String, dynamic>{};
  }

  ResponseBody _jsonResponse(Object data, {int statusCode = 200}) {
    return ResponseBody.fromString(
      jsonEncode(data),
      statusCode,
      headers: const <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json; charset=utf-8'],
      },
    );
  }

  ResponseBody _buildOnlineSearchSse(
    Map<String, dynamic> body, {
    required bool isEn,
  }) {
    final raw = (body['movie_number'] as String? ?? '').trim().toUpperCase();
    final number = raw.isEmpty ? 'SKR-042' : raw;
    var movie = state.findMovie(number);
    var created = 0;
    if (movie == null) {
      final newId = state.nextId();
      movie = DemoMovieRecord(
        id: newId,
        movieNumber: number,
        titleZh: '$number · 在线抓取演示影片',
        titleEn: '$number · Live Demo Imported Title',
        summaryZh: '由在线体验模式模拟元数据插件实时抓取并入库，可立即测试订阅、收藏、评分与选源预览。',
        summaryEn:
            'Imported on the fly in Live Demo mode—try subscribing, rating, or previewing download selection rules.',
        posterIndex: newId % 24,
        releaseDate: '2026-12-14',
        durationMinutes: 12,
        heat: 91,
        seriesIndex: newId % kDemoSeriesNames.length,
        makerIndex: newId % kDemoMakerNames.length,
        directorIndex: newId % kDemoDirectorNames.length,
        actorIds: <int>[state.actors.first.id],
        tagIds: const <int>[4, 6, 7],
        isSubscribed: false,
        isBlacklisted: false,
        isCollection: false,
        watched: false,
        mediaId: 101,
        videoSource: kDemoVideoTos,
        libraryId: 1,
        mediaTagIds: const <int>[1, 2],
      );
      state.movies.insert(0, movie);
      created = 1;
    }

    final movieJson = _serializers.movieListItemJson(movie, isEn: isEn);
    final events = <String>[
      'event: search_started\ndata: {}\n\n',
      'event: movie_found\ndata: ${jsonEncode(<String, dynamic>{'total': 1, 'source_errors': const []})}\n\n',
      'event: upsert_started\ndata: ${jsonEncode(<String, dynamic>{'total': 1})}\n\n',
      'event: upsert_finished\ndata: ${jsonEncode(<String, dynamic>{'total': 1, 'created_count': created, 'already_exists_count': 1 - created, 'failed_count': 0})}\n\n',
      'event: completed\ndata: ${jsonEncode(<String, dynamic>{
        'success': true,
        'movies': <Map<String, dynamic>>[movieJson],
        'stats': <String, dynamic>{'total': 1, 'created_count': created, 'already_exists_count': 1 - created, 'failed_count': 0},
        'source_errors': const [],
      })}\n\n',
    ];

    final controller = StreamController<Uint8List>();
    unawaited(() async {
      for (final chunk in events) {
        if (controller.isClosed) return;
        controller.add(Uint8List.fromList(utf8.encode(chunk)));
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }
      if (!controller.isClosed) {
        await controller.close();
      }
    }());

    return ResponseBody(
      controller.stream,
      200,
      headers: const <String, List<String>>{
        Headers.contentTypeHeader: <String>['text/event-stream; charset=utf-8'],
      },
    );
  }

  (int, Object?)? _handleDomainRoute({
    required String method,
    required String path,
    required Map<String, String> query,
    required Map<String, dynamic> body,
    required bool isEn,
  }) {
    // ── Auth ─────────────────────────────────────────────────────────────
    if (method == 'POST' &&
        (path == '/auth/tokens' || path == '/auth/token-refreshes')) {
      return (
        200,
        const <String, dynamic>{
          'access_token': 'demo-access-token',
          'refresh_token': 'demo-refresh-token',
          'token_type': 'bearer',
          'expires_in': 864000,
        },
      );
    }

    // ── Discovery, Recommendations & View History ────────────────────────
    if (method == 'GET' && path == '/taste-profile') {
      final sub = state.actors.where((a) => a.isSubscribed).take(3).toList();
      final unsub = state.actors.where((a) => !a.isSubscribed).take(2).toList();
      return (
        200,
        <String, dynamic>{
          'sample_movie_count': state.movies.length,
          'actresses': <Map<String, dynamic>>[
            for (var i = 0; i < sub.length; i++)
              <String, dynamic>{
                'actor': _serializers.actorJson(sub[i], isEn: isEn),
                'matched_movie_count': 8 - i,
              },
          ],
          'unsubscribed_actresses': <Map<String, dynamic>>[
            for (var i = 0; i < unsub.length; i++)
              <String, dynamic>{
                'actor': _serializers.actorJson(unsub[i], isEn: isEn),
                'matched_movie_count': 5 - i,
              },
          ],
          'tags': <Map<String, dynamic>>[
            for (var i = 0; i < 5; i++)
              <String, dynamic>{
                'tag_id': kDemoTagSeeds[i].id,
                'name': isEn
                    ? kDemoTagSeeds[i].nameEn
                    : kDemoTagSeeds[i].nameZh,
                'matched_movie_count': 10 - i,
              },
          ],
        },
      );
    }
    if (method == 'GET' && path == '/daily-recommendations') {
      final page = int.tryParse(query['page'] ?? '') ?? 1;
      final pageSize = int.tryParse(query['page_size'] ?? '') ?? 20;
      return (
        200,
        _serializers.paginate(
          state.movies.take(12).toList(),
          page: page,
          pageSize: pageSize,
          encode: (m) => <String, dynamic>{
            ..._serializers.movieListItemJson(m, isEn: isEn),
            'snapshot_date': '2026-12-14',
            'generated_at': '2026-12-14T06:00:00Z',
            'rank': m.id,
            'recommendation_score': (0.97 - m.id * 0.015).clamp(0.5, 0.99),
            'reason_codes': const <String>['recent_view'],
            'reason_texts': <String>[
              isEn ? 'Matches your recent favorites' : '与你近期常看风格相似',
            ],
            'signal_scores': const <String, dynamic>{'similarity': 0.9},
            'is_stale': false,
          },
        ),
      );
    }
    if (method == 'GET' && path == '/moment-recommendations') {
      final page = int.tryParse(query['page'] ?? '') ?? 1;
      final pageSize = int.tryParse(query['page_size'] ?? '') ?? 20;
      return (
        200,
        _serializers.paginate(
          state.points,
          page: page,
          pageSize: pageSize,
          encode: (p) {
            final movie =
                state.findMovie(p.movieNumber ?? '') ?? state.movies.first;
            return <String, dynamic>{
              'recommendation_id': p.pointId,
              'rank': state.points.indexOf(p) + 1,
              'score': 0.94,
              'reason': isEn ? 'Similar visual frame' : '与你收藏的时刻构图相近',
              'media_id': p.mediaId,
              'thumbnail_id': p.thumbnailId,
              'offset_seconds': p.offsetSeconds,
              'image': <String, dynamic>{
                'id': p.thumbnailId,
                'origin': p.imageOrigin,
              },
              'movie': _serializers.movieListItemJson(movie, isEn: isEn),
            };
          },
        ),
      );
    }
    if (method == 'GET' && path == '/hot-actress-releases') {
      final page = int.tryParse(query['page'] ?? '') ?? 1;
      final pageSize = int.tryParse(query['page_size'] ?? '') ?? 20;
      return (
        200,
        _serializers.paginate(
          state.movies.take(12).toList(),
          page: page,
          pageSize: pageSize,
          encode: (m) {
            final actor =
                state.findActor(m.actorIds.first) ?? state.actors.first;
            return <String, dynamic>{
              ..._serializers.movieListItemJson(m, isEn: isEn),
              'hot_actress': <String, dynamic>{
                'name': actor.displayName(isEn),
                'display_name': actor.displayName(isEn),
              },
            };
          },
        ),
      );
    }
    if (method == 'POST' && path == '/discovery/roam') {
      final scope = (body['scope'] as String?) ?? 'all';
      final seed = (body['seed'] as num?)?.toInt() ?? 20261214;
      final exclude = ((body['exclude_movie_ids'] as List?) ?? const [])
          .whereType<num>()
          .map((e) => e.toInt())
          .toSet();
      final pool = state.movies.where((m) {
        if (exclude.contains(m.id) || m.isBlacklisted) return false;
        if (scope == 'playable' && !m.canPlay) return false;
        return true;
      }).toList();
      final shift = pool.isEmpty ? 0 : seed.abs() % pool.length;
      final rotated = <DemoMovieRecord>[
        ...pool.skip(shift),
        ...pool.take(shift),
      ];
      return (
        200,
        <String, dynamic>{
          'seed': seed,
          'scope': scope,
          'has_more': false,
          'items': rotated
              .map((m) => _serializers.movieListItemJson(m, isEn: isEn))
              .toList(),
        },
      );
    }
    if (method == 'GET' && path == '/view-history') {
      final items = <Map<String, dynamic>>[];
      for (final entry in state.viewHistory) {
        if (entry.entityType == 'movie') {
          final movie = state.findMovie(entry.targetId);
          if (movie == null) continue;
          items.add(<String, dynamic>{
            'entity_type': 'movie',
            'viewed_at': entry.viewedAt,
            'movie': <String, dynamic>{
              'movie_number': movie.movieNumber,
              'title': movie.title(isEn),
              'cover_image': <String, dynamic>{
                'id': 100 + movie.id,
                'origin': demoPosterPath(movie.posterIndex),
              },
              'thin_cover_image': null,
            },
            'actor': null,
          });
        } else if (entry.entityType == 'actor') {
          final actor = state.findActor(int.tryParse(entry.targetId) ?? -1);
          if (actor == null) continue;
          items.add(<String, dynamic>{
            'entity_type': 'actor',
            'viewed_at': entry.viewedAt,
            'movie': null,
            'actor': _serializers.actorJson(actor, isEn: isEn),
          });
        }
      }
      return (200, <String, dynamic>{'items': items});
    }
    if (method == 'POST' && path == '/view-history') {
      final entityType = body['entity_type'] as String? ?? 'movie';
      final target = (body['movie_number'] ?? body['actor_id'] ?? '')
          .toString();
      if (target.isNotEmpty) {
        state.recordView(entityType, target);
      }
      return (200, const <String, dynamic>{});
    }

    // ── Movies ───────────────────────────────────────────────────────────
    if (method == 'GET' && path == '/movies/interaction-filter-options') {
      return (
        200,
        const <String, dynamic>{
          'movie_count': 24,
          'heat': <String, dynamic>{'p999': 96, 'max': 98},
          'heat_version': 'demo:v1',
        },
      );
    }
    if (method == 'GET' && path == '/movies/makers') {
      final keyword = (query['query'] ?? '').trim().toLowerCase();
      final limit = int.tryParse(query['limit'] ?? '') ?? 50;
      final counts = <String, int>{};
      for (final movie in state.movies) {
        if (movie.isBlacklisted) continue;
        final name = _serializers.makerName(movie.makerIndex, isEn);
        if (keyword.isNotEmpty && !name.toLowerCase().contains(keyword)) {
          continue;
        }
        counts[name] = (counts[name] ?? 0) + 1;
      }
      final items =
          counts.entries
              .map(
                (entry) => <String, dynamic>{
                  'name': entry.key,
                  'movie_count': entry.value,
                },
              )
              .toList()
            ..sort((a, b) {
              final countOrder = (b['movie_count'] as int).compareTo(
                a['movie_count'] as int,
              );
              return countOrder != 0
                  ? countOrder
                  : (a['name'] as String).compareTo(b['name'] as String);
            });
      return (200, items.take(limit).toList());
    }
    if (method == 'GET' && path == '/movies/series') {
      final keyword = (query['query'] ?? '').trim().toLowerCase();
      final limit = int.tryParse(query['limit'] ?? '') ?? 50;
      final idsParam = query['ids'];
      final requestedIds = idsParam == null || idsParam.trim().isEmpty
          ? null
          : idsParam
                .split(',')
                .map((e) => int.tryParse(e.trim()))
                .whereType<int>()
                .toSet();
      final counts = <int, int>{};
      for (final movie in state.movies) {
        if (movie.isBlacklisted) continue;
        final seriesId = movie.seriesIndex + 1;
        counts[seriesId] = (counts[seriesId] ?? 0) + 1;
      }
      final items = <Map<String, dynamic>>[];
      for (var index = 0; index < kDemoSeriesNames.length; index++) {
        final seriesId = index + 1;
        if (requestedIds != null && !requestedIds.contains(seriesId)) {
          continue;
        }
        final name = _serializers.seriesName(index, isEn);
        if (keyword.isNotEmpty && !name.toLowerCase().contains(keyword)) {
          continue;
        }
        final count = counts[seriesId] ?? 0;
        if (requestedIds == null && count == 0) continue;
        items.add(<String, dynamic>{
          'series_id': seriesId,
          'name': name,
          'movie_count': count,
        });
      }
      if (requestedIds == null) {
        items.sort(
          (a, b) =>
              (b['movie_count'] as int).compareTo(a['movie_count'] as int),
        );
      }
      return (200, items.take(limit).toList());
    }
    if (method == 'GET' && path == '/movies/latest') {
      final playable = state.movies.where((m) => m.canPlay).toList();
      return (
        200,
        _serializers.paginate(
          playable,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
          encode: (m) => _serializers.movieListItemJson(m, isEn: isEn),
        ),
      );
    }
    if (method == 'GET' && path == '/movies/subscribed-actors/latest') {
      final subActorIds = state.actors
          .where((a) => a.isSubscribed)
          .map((a) => a.id)
          .toSet();
      final matched = state.movies
          .where((m) => m.actorIds.any(subActorIds.contains))
          .toList();
      return (
        200,
        _serializers.paginate(
          matched,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
          encode: (m) => _serializers.movieListItemJson(m, isEn: isEn),
        ),
      );
    }
    if (method == 'POST' && path == '/movies/by-series') {
      final seriesId = (body['series_id'] as num?)?.toInt() ?? 1;
      final matched = state.movies
          .where((m) => m.seriesIndex + 1 == seriesId)
          .toList();
      return (
        200,
        _serializers.paginate(
          matched,
          page: (body['page'] as num?)?.toInt() ?? 1,
          pageSize: (body['page_size'] as num?)?.toInt() ?? 24,
          encode: (m) => _serializers.movieListItemJson(m, isEn: isEn),
        ),
      );
    }
    if (method == 'POST' && path == '/movies/search/parse-number') {
      final raw = (body['query'] as String? ?? '').trim();
      final match = RegExp(r'[A-Za-z]{2,6}-?\d{2,5}').firstMatch(raw);
      final parsed = match
          ?.group(0)!
          .toUpperCase()
          .replaceAllMapped(
            RegExp(r'^([A-Z]+)(\d+)$'),
            (m) => '${m[1]}-${m[2]}',
          );
      return (
        200,
        <String, dynamic>{
          'query': raw,
          'parsed': parsed != null,
          'movie_number': parsed,
          'reason': parsed == null ? 'no_match' : null,
        },
      );
    }
    if (method == 'GET' && path == '/movies') {
      return (200, _queryMovies(query, isEn: isEn));
    }
    if (method == 'POST' && path == '/movies/subscriptions') {
      final numbers = ((body['movie_numbers'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      var updated = 0;
      for (final num in numbers) {
        final m = state.findMovie(num);
        if (m != null) {
          m.isSubscribed = true;
          updated++;
        }
      }
      return (
        200,
        <String, dynamic>{
          'requested_count': numbers.length,
          'updated_count': updated,
          'already_matched_count': 0,
          'not_found_numbers': const <String>[],
        },
      );
    }
    if (method == 'POST' && path == '/movies/unsubscriptions') {
      final numbers = ((body['movie_numbers'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      var updated = 0;
      for (final num in numbers) {
        final m = state.findMovie(num);
        if (m != null) {
          m.isSubscribed = false;
          updated++;
        }
      }
      return (
        200,
        <String, dynamic>{
          'requested_count': numbers.length,
          'updated_count': updated,
          'already_matched_count': 0,
          'not_found_numbers': const <String>[],
        },
      );
    }
    if (path == '/movies/blacklist' &&
        (method == 'PUT' || method == 'DELETE')) {
      final numbers = ((body['movie_numbers'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      for (final num in numbers) {
        final m = state.findMovie(num);
        if (m != null) {
          m.isBlacklisted = method == 'PUT';
        }
      }
      return (204, null);
    }
    if (method == 'PATCH' && path == '/movies/collection-type') {
      final numbers = ((body['movie_numbers'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      final isCol = (body['collection_type'] as String?) == 'collection';
      for (final num in numbers) {
        state.findMovie(num)?.isCollection = isCol;
      }
      return (
        200,
        <String, dynamic>{
          'requested_count': numbers.length,
          'updated_count': numbers.length,
        },
      );
    }

    // ── Movie Rating Dimensions ──────────────────────────────────────────
    if (method == 'GET' && path == '/movie-rating-dimensions') {
      return (
        200,
        <Map<String, dynamic>>[
          for (final dim in state.ratingDimensions)
            <String, dynamic>{
              'id': dim.id,
              'name': dim.name(isEn),
              'min_value': dim.minValue,
              'max_value': dim.maxValue,
              'weight': dim.weight,
              'has_scores': state.movieRatings.values.any(
                (r) => r.containsKey(dim.id),
              ),
            },
        ],
      );
    }
    if (method == 'POST' && path == '/movie-rating-dimensions') {
      final name = (body['name'] as String? ?? '').trim();
      final maxValue = (body['max_value'] as num?)?.toInt() ?? 5;
      final dim = DemoRatingDimensionRecord(
        id: state.nextId(),
        nameZh: name.isEmpty ? '自定义维度' : name,
        nameEn: name.isEmpty ? 'Custom' : name,
        maxValue: maxValue,
      );
      state.ratingDimensions.add(dim);
      return (
        201,
        <String, dynamic>{
          'id': dim.id,
          'name': dim.name(isEn),
          'min_value': dim.minValue,
          'max_value': dim.maxValue,
          'weight': dim.weight,
          'has_scores': false,
        },
      );
    }

    // ── Single Movie Subroutes ───────────────────────────────────────────
    final movieSubMatch = RegExp(
      r'^/movies/([^/]+)(?:/(.*))?$',
    ).firstMatch(path);
    if (movieSubMatch != null) {
      final number = Uri.decodeComponent(movieSubMatch.group(1)!);
      final sub = movieSubMatch.group(2);
      final movie = state.findMovie(number);
      if (movie == null) {
        return (404, _notFound(isEn));
      }
      if (sub == null && method == 'GET') {
        return (200, _serializers.movieDetailJson(movie, isEn: isEn));
      }
      if (sub == 'similar' && method == 'GET') {
        final similar = state.movies
            .where((m) => m.movieNumber != movie.movieNumber)
            .take(8)
            .map((m) => _serializers.movieListItemJson(m, isEn: isEn))
            .toList();
        return (200, similar);
      }
      if (sub == 'subtitles' && method == 'GET') {
        return (
          200,
          <String, dynamic>{
            'movie_number': movie.movieNumber,
            'fetch_status': 'idle',
            'last_attempted_at': null,
            'last_succeeded_at': null,
            'last_error': null,
            'items': const <Map<String, dynamic>>[],
          },
        );
      }
      if (sub == 'reviews' && method == 'GET') {
        return (
          200,
          <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'username': 'cinema_fan',
              'score': 5,
              'content': isEn
                  ? 'Crisp pacing and memorable coastal cinematography.'
                  : '镜头质感细腻，海滨夜色与光影节奏非常舒服。',
              'like_count': 28,
              'created_at': '2026-12-01T14:20:00Z',
            },
            <String, dynamic>{
              'id': 2,
              'username': 'sakura_reviewer',
              'score': 4,
              'content': isEn
                  ? 'Great timeline chapters—easy to jump straight to key scenes.'
                  : '节奏流畅，配合关键帧缩略图和时刻收藏重温体验极佳。',
              'like_count': 15,
              'created_at': '2026-12-08T19:45:00Z',
            },
          ],
        );
      }
      if (sub == 'collection-status' && method == 'GET') {
        return (
          200,
          <String, dynamic>{
            'movie_number': movie.movieNumber,
            'is_collection': movie.isCollection,
          },
        );
      }
      if (sub == 'subscription' && method == 'PUT') {
        movie.isSubscribed = true;
        movie.isBlacklisted = false;
        movie.subscriptionStatus = movie.canPlay ? 'imported' : 'pending';
        return (204, null);
      }
      if (sub == 'subscription' && method == 'DELETE') {
        movie.isSubscribed = false;
        return (204, null);
      }
      if (sub == 'watch-state' && method == 'PUT') {
        movie.watched = (body['state'] as String?) == 'watched';
        if (movie.watched) {
          movie.lastWatchedAt = DateTime.now().toUtc().toIso8601String();
          state.touchRecentlyPlayed(movie.movieNumber);
        }
        return (200, const <String, dynamic>{});
      }
      if (sub == 'rating' && method == 'GET') {
        return (
          200,
          _serializers.movieRatingJson(movie.movieNumber, isEn: isEn),
        );
      }
      if (sub == 'rating' && method == 'PUT') {
        final rawValues = body['values'];
        if (rawValues is Map) {
          final parsed = <int, int>{};
          rawValues.forEach((k, v) {
            final id = int.tryParse(k.toString());
            final score = (v as num?)?.toInt();
            if (id != null && score != null) parsed[id] = score;
          });
          state.movieRatings[movie.movieNumber] = parsed;
        }
        return (
          200,
          _serializers.movieRatingJson(movie.movieNumber, isEn: isEn),
        );
      }
      if (sub == 'rating' && method == 'DELETE') {
        state.movieRatings.remove(movie.movieNumber);
        return (204, null);
      }
      if (sub == 'metadata-refresh' && method == 'POST') {
        return (200, _serializers.movieDetailJson(movie, isEn: isEn));
      }
      final actorLinkMatch = RegExp(r'^actors/(\d+)$').firstMatch(sub ?? '');
      if (actorLinkMatch != null) {
        final aid = int.parse(actorLinkMatch.group(1)!);
        if (method == 'PUT' && !movie.actorIds.contains(aid)) {
          movie.actorIds.add(aid);
        } else if (method == 'DELETE') {
          movie.actorIds.remove(aid);
        }
        return (204, null);
      }
    }

    // ── Actors ───────────────────────────────────────────────────────────
    if (method == 'GET' && path == '/actors/filter-options') {
      return (
        200,
        const <String, dynamic>{
          'cups': <String>['C', 'D', 'E'],
          'age': <String, dynamic>{'min': 22, 'max': 27},
          'height_cm': <String, dynamic>{'min': 159, 'max': 167},
        },
      );
    }
    if (method == 'GET' && path == '/actors/gfriends/search') {
      return (200, const <Map<String, dynamic>>[]);
    }
    if (method == 'GET' && path == '/actors') {
      final subStatus = query['subscription_status'] ?? 'all';
      final keyword = (query['query'] ?? '').trim().toLowerCase();
      final filtered = state.actors.where((a) {
        if (subStatus == 'subscribed' && !a.isSubscribed) return false;
        if (subStatus == 'unsubscribed' && a.isSubscribed) return false;
        if (keyword.isNotEmpty &&
            !a.nameZh.toLowerCase().contains(keyword) &&
            !a.nameEn.toLowerCase().contains(keyword)) {
          return false;
        }
        return true;
      }).toList();
      return (
        200,
        _serializers.paginate(
          filtered,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
          encode: (a) => _serializers.actorJson(a, isEn: isEn),
        ),
      );
    }
    final actorMatch = RegExp(r'^/actors/(\d+)(?:/(.*))?$').firstMatch(path);
    if (actorMatch != null) {
      final aid = int.parse(actorMatch.group(1)!);
      final sub = actorMatch.group(2);
      final actor = state.findActor(aid);
      if (actor == null) return (404, _notFound(isEn));
      if (sub == null && method == 'GET') {
        return (200, _serializers.actorJson(actor, isEn: isEn, detail: true));
      }
      if (sub == null && method == 'PATCH') {
        if (body['display_name_override'] is String) {
          actor.displayNameOverride = body['display_name_override'] as String;
        }
        return (200, _serializers.actorJson(actor, isEn: isEn, detail: true));
      }
      if (sub == 'subscription' && method == 'PUT') {
        actor.isSubscribed = true;
        return (204, null);
      }
      if (sub == 'subscription' && method == 'DELETE') {
        actor.isSubscribed = false;
        return (204, null);
      }
      if (sub == 'years' && method == 'GET') {
        return (200, const <int>[2026]);
      }
      if (sub == 'tags' && method == 'GET') {
        return (
          200,
          <Map<String, dynamic>>[
            for (final tag in kDemoTagSeeds.take(5))
              <String, dynamic>{
                'tag_id': tag.id,
                'name': isEn ? tag.nameEn : tag.nameZh,
                'movie_count': 3,
              },
          ],
        );
      }
      if (sub == 'movie-ids' && method == 'GET') {
        return (
          200,
          state.movies
              .where((m) => m.actorIds.contains(aid))
              .map((m) => m.id)
              .toList(),
        );
      }
      if (sub == 'merge-candidates' && method == 'GET') {
        return (200, const <Map<String, dynamic>>[]);
      }
    }

    // ── Tags ─────────────────────────────────────────────────────────────
    if (method == 'GET' && path == '/tags') {
      final q = (query['query'] ?? '').trim().toLowerCase();
      final items = <Map<String, dynamic>>[];
      for (final seed in kDemoTagSeeds) {
        final name = isEn ? seed.nameEn : seed.nameZh;
        if (q.isNotEmpty && !name.toLowerCase().contains(q)) continue;
        final count = state.movies
            .where((m) => m.tagIds.contains(seed.id))
            .length;
        items.add(<String, dynamic>{
          'tag_id': seed.id,
          'name': name,
          'movie_count': count,
        });
      }
      items.sort(
        (a, b) => (b['movie_count'] as int).compareTo(a['movie_count'] as int),
      );
      return (200, items);
    }

    // ── Media Thumbnails, Points, Progress & Clip Creation ───────────────
    final mediaThumbMatch = RegExp(
      r'^/media/(\d+)/thumbnails$',
    ).firstMatch(path);
    if (method == 'GET' && mediaThumbMatch != null) {
      final mediaId = int.parse(mediaThumbMatch.group(1)!);
      return (200, _serializers.mediaThumbnailsJson(mediaId));
    }
    final mediaPointsMatch = RegExp(r'^/media/(\d+)/points$').firstMatch(path);
    if (method == 'GET' && mediaPointsMatch != null) {
      final mediaId = int.parse(mediaPointsMatch.group(1)!);
      final pts = state.points
          .where((p) => p.mediaId == mediaId)
          .map(_serializers.mediaPointJson)
          .toList();
      return (200, pts);
    }
    final mediaProgressMatch = RegExp(
      r'^/media/(\d+)/progress$',
    ).firstMatch(path);
    if (method == 'PUT' && mediaProgressMatch != null) {
      final mediaId = int.parse(mediaProgressMatch.group(1)!);
      final pos = (body['position_seconds'] as num?)?.toInt() ?? 0;
      final now = DateTime.now().toUtc().toIso8601String();
      final movie = state.findMovieByMediaId(mediaId);
      var finished = false;
      if (movie != null) {
        movie.lastPositionSeconds = pos;
        movie.lastWatchedAt = now;
        final dur = movie.videoSource?.durationSeconds ?? 0;
        if (dur > 0 && pos >= (dur * 0.9).round()) {
          movie.watched = true;
          finished = true;
        }
        state.touchRecentlyPlayed(movie.movieNumber);
      }
      return (
        200,
        <String, dynamic>{
          'last_position_seconds': pos,
          'last_watched_at': now,
          'finished': finished,
        },
      );
    }
    final createClipMatch = RegExp(r'^/media/(\d+)/clips$').firstMatch(path);
    if (method == 'POST' && createClipMatch != null) {
      final mediaId = int.parse(createClipMatch.group(1)!);
      final thumbs = _serializers.mediaThumbnailsJson(mediaId);
      int? offsetForThumb(Object? rawId) {
        final id = (rawId as num?)?.toInt();
        if (id == null) return null;
        final hit = thumbs.where((t) => t['thumbnail_id'] == id).firstOrNull;
        return hit?['offset_seconds'] as int?;
      }

      final start =
          offsetForThumb(body['start_thumbnail_id']) ??
          (body['start_offset_seconds'] as num?)?.toInt() ??
          0;
      final end =
          offsetForThumb(body['end_thumbnail_id']) ??
          (body['end_offset_seconds'] as num?)?.toInt() ??
          (start + 30);
      final low = start <= end ? start : end;
      final high = start <= end ? end : start;
      final rawTitle = (body['title'] as String? ?? '').trim();
      final movie = state.findMovieByMediaId(mediaId);
      final source = state.videoSourceForMediaId(mediaId) ?? kDemoVideoTos;
      final closestOffset = source.thumbnailOffsets.reduce(
        (a, b) => (a - low).abs() <= (b - low).abs() ? a : b,
      );
      final clip = DemoClipRecord(
        clipId: state.nextId(),
        mediaId: mediaId,
        movieNumber: movie?.movieNumber,
        startOffsetSeconds: low,
        endOffsetSeconds: high > low ? high : low + 15,
        titleZh: rawTitle.isEmpty
            ? '演示切片 #${state.clips.length + 1}'
            : rawTitle,
        titleEn: rawTitle.isEmpty
            ? 'Demo Clip #${state.clips.length + 1}'
            : rawTitle,
        videoSource: source,
        coverOrigin: source.thumbnailPath(closestOffset),
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
      state.clips.insert(0, clip);
      return (201, _serializers.clipJson(clip, isEn: isEn, detail: true));
    }

    // ── Moments & Moment Collections ─────────────────────────────────────
    if (method == 'GET' && path == '/media-points') {
      final kind = query['kind'];
      final keyword = (query['keyword'] ?? '').trim().toLowerCase();
      final excludeCol = int.tryParse(query['exclude_collection_id'] ?? '');
      final excludedPointIds = excludeCol == null
          ? const <int>{}
          : (state.momentCollections
                    .where((c) => c.id == excludeCol)
                    .firstOrNull
                    ?.pointIds
                    .toSet() ??
                const <int>{});
      final filtered = state.points.where((p) {
        if (excludedPointIds.contains(p.pointId)) return false;
        if (kind == 'jav' && p.movieNumber == null) return false;
        if (kind == 'video' && p.videoItemId == null) return false;
        if (keyword.isNotEmpty &&
            !(p.movieNumber?.toLowerCase().contains(keyword) ?? false)) {
          return false;
        }
        return true;
      }).toList();
      return (
        200,
        _serializers.paginate(
          filtered,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
          encode: _serializers.mediaPointJson,
        ),
      );
    }
    if (method == 'POST' && path == '/media-points') {
      final mediaId = (body['media_id'] as num?)?.toInt() ?? 101;
      final thumbId = (body['thumbnail_id'] as num?)?.toInt() ?? 0;
      final existing = state.points
          .where((p) => p.mediaId == mediaId && p.thumbnailId == thumbId)
          .firstOrNull;
      if (existing != null) {
        return (200, _serializers.mediaPointJson(existing));
      }
      final thumbs = _serializers.mediaThumbnailsJson(mediaId);
      final matchedThumb =
          thumbs.where((t) => t['thumbnail_id'] == thumbId).firstOrNull ??
          thumbs.first;
      final movie = state.findMovieByMediaId(mediaId);
      final video = state.findVideoByMediaId(mediaId);
      final created = DemoPointRecord(
        pointId: state.nextId(),
        mediaId: mediaId,
        movieNumber: movie?.movieNumber,
        videoItemId: video?.id,
        thumbnailId: matchedThumb['thumbnail_id'] as int,
        offsetSeconds: matchedThumb['offset_seconds'] as int,
        imageOrigin: (matchedThumb['image'] as Map)['origin'] as String,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
      state.points.insert(0, created);
      return (201, _serializers.mediaPointJson(created));
    }
    final delPointMatch = RegExp(r'^/media-points/(\d+)$').firstMatch(path);
    if (method == 'DELETE' && delPointMatch != null) {
      final pid = int.parse(delPointMatch.group(1)!);
      state.points.removeWhere((p) => p.pointId == pid);
      for (final col in state.momentCollections) {
        col.pointIds.remove(pid);
      }
      return (204, null);
    }
    if (method == 'GET' && path == '/moment-collections') {
      return (
        200,
        state.momentCollections
            .map((c) => _serializers.momentCollectionJson(c, isEn: isEn))
            .toList(),
      );
    }
    if (method == 'POST' && path == '/moment-collections') {
      final name = (body['name'] as String? ?? '').trim();
      final desc = (body['description'] as String? ?? '').trim();
      final now = DateTime.now().toUtc().toIso8601String();
      final col = DemoMomentCollectionRecord(
        id: state.nextId(),
        nameZh: name.isEmpty ? '新时刻合集' : name,
        nameEn: name.isEmpty ? 'New Moment Collection' : name,
        descriptionZh: desc,
        descriptionEn: desc,
        pointIds: <int>[],
        createdAt: now,
        updatedAt: now,
      );
      state.momentCollections.add(col);
      return (201, _serializers.momentCollectionJson(col, isEn: isEn));
    }
    final mColMatch = RegExp(
      r'^/moment-collections/(\d+)(?:/points(?:/(\d+))?)?$',
    ).firstMatch(path);
    if (mColMatch != null) {
      final cid = int.parse(mColMatch.group(1)!);
      final pid = mColMatch.group(2) == null
          ? null
          : int.parse(mColMatch.group(2)!);
      final col = state.momentCollections.where((c) => c.id == cid).firstOrNull;
      if (col == null) return (404, _notFound(isEn));
      if (path.endsWith('/points') && method == 'GET') {
        final pts = <Map<String, dynamic>>[];
        for (var i = 0; i < col.pointIds.length; i++) {
          final pt = state.points
              .where((p) => p.pointId == col.pointIds[i])
              .firstOrNull;
          if (pt != null) {
            pts.add(<String, dynamic>{
              ..._serializers.mediaPointJson(pt),
              'position': i,
            });
          }
        }
        return (
          200,
          _serializers.paginate(
            pts,
            page: int.tryParse(query['page'] ?? '') ?? 1,
            pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
            encode: (e) => e,
          ),
        );
      }
      if (pid != null) {
        if (method == 'PUT' && !col.pointIds.contains(pid)) {
          col.pointIds.add(pid);
        } else if (method == 'DELETE') {
          col.pointIds.remove(pid);
        }
        return (204, null);
      }
      if (method == 'GET') {
        return (200, _serializers.momentCollectionJson(col, isEn: isEn));
      }
      if (method == 'PATCH') {
        if (body['name'] is String) {
          col.nameZh = body['name'] as String;
          col.nameEn = body['name'] as String;
        }
        if (body['description'] is String) {
          col.descriptionZh = body['description'] as String;
          col.descriptionEn = body['description'] as String;
        }
        return (200, _serializers.momentCollectionJson(col, isEn: isEn));
      }
      if (method == 'DELETE') {
        state.momentCollections.removeWhere((c) => c.id == cid);
        return (204, null);
      }
    }

    // ── Clips & Clip Collections ─────────────────────────────────────────
    if (method == 'GET' && path == '/media-clips') {
      final mediaId = int.tryParse(query['media_id'] ?? '');
      final movieNum = query['movie_number']?.trim();
      final filtered = state.clips.where((c) {
        if (mediaId != null && c.mediaId != mediaId) return false;
        if (movieNum != null &&
            movieNum.isNotEmpty &&
            c.movieNumber != movieNum) {
          return false;
        }
        return true;
      }).toList();
      return (
        200,
        _serializers.paginate(
          filtered,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 24,
          encode: (c) => _serializers.clipJson(c, isEn: isEn),
        ),
      );
    }
    final clipMatch = RegExp(
      r'^/media-clips/(\d+)(/thumbnails)?$',
    ).firstMatch(path);
    if (clipMatch != null) {
      final clipId = int.parse(clipMatch.group(1)!);
      final isThumbs = clipMatch.group(2) != null;
      final clip = state.clips.where((c) => c.clipId == clipId).firstOrNull;
      if (clip == null) return (404, _notFound(isEn));
      if (isThumbs && method == 'GET') {
        final offsets = clip.videoSource.thumbnailOffsets
            .where(
              (sec) =>
                  sec >= clip.startOffsetSeconds &&
                  sec <= clip.endOffsetSeconds,
            )
            .toList();
        return (
          200,
          <Map<String, dynamic>>[
            for (var i = 0; i < offsets.length; i++)
              <String, dynamic>{
                'clip_id': clip.clipId,
                'thumbnail_id': clip.clipId * 100 + i,
                'offset_seconds': (offsets[i] - clip.startOffsetSeconds).clamp(
                  0,
                  clip.durationSeconds,
                ),
                'image': <String, dynamic>{
                  'id': clip.clipId * 100 + i,
                  'origin': clip.videoSource.thumbnailPath(offsets[i]),
                },
              },
          ],
        );
      }
      if (method == 'GET') {
        return (200, _serializers.clipJson(clip, isEn: isEn, detail: true));
      }
      if (method == 'PATCH') {
        if (body['title'] is String) {
          clip.titleZh = body['title'] as String;
          clip.titleEn = body['title'] as String;
        }
        return (200, _serializers.clipJson(clip, isEn: isEn, detail: true));
      }
      if (method == 'DELETE') {
        state.clips.removeWhere((c) => c.clipId == clipId);
        for (final col in state.clipCollections) {
          col.clipIds.remove(clipId);
        }
        return (204, null);
      }
    }
    if (method == 'GET' && path == '/clip-collections') {
      return (
        200,
        state.clipCollections
            .map((c) => _serializers.clipCollectionJson(c, isEn: isEn))
            .toList(),
      );
    }
    if (method == 'POST' && path == '/clip-collections') {
      final name = (body['name'] as String? ?? '').trim();
      final desc = (body['description'] as String? ?? '').trim();
      final now = DateTime.now().toUtc().toIso8601String();
      final col = DemoClipCollectionRecord(
        id: state.nextId(),
        nameZh: name.isEmpty ? '新切片合集' : name,
        nameEn: name.isEmpty ? 'New Clip Collection' : name,
        descriptionZh: desc,
        descriptionEn: desc,
        clipIds: <int>[],
        createdAt: now,
        updatedAt: now,
      );
      state.clipCollections.add(col);
      return (201, _serializers.clipCollectionJson(col, isEn: isEn));
    }
    final cColMatch = RegExp(
      r'^/clip-collections/(\d+)(?:/clips(?:/(\d+))?)?$',
    ).firstMatch(path);
    if (cColMatch != null) {
      final cid = int.parse(cColMatch.group(1)!);
      final clipId = cColMatch.group(2) == null
          ? null
          : int.parse(cColMatch.group(2)!);
      final col = state.clipCollections.where((c) => c.id == cid).firstOrNull;
      if (col == null) return (404, _notFound(isEn));
      if (path.endsWith('/clips') && method == 'GET') {
        final items = <Map<String, dynamic>>[
          for (var i = 0; i < col.clipIds.length; i++)
            if (state.clips.where((c) => c.clipId == col.clipIds[i]).firstOrNull
                case final clip?)
              <String, dynamic>{
                ..._serializers.clipJson(clip, isEn: isEn),
                'position': i,
              },
        ];
        return (
          200,
          _serializers.paginate(
            items,
            page: int.tryParse(query['page'] ?? '') ?? 1,
            pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
            encode: (e) => e,
          ),
        );
      }
      if (clipId != null) {
        if (method == 'PUT' && !col.clipIds.contains(clipId)) {
          col.clipIds.add(clipId);
        } else if (method == 'DELETE') {
          col.clipIds.remove(clipId);
        }
        return (204, null);
      }
      if (method == 'GET') {
        return (200, _serializers.clipCollectionJson(col, isEn: isEn));
      }
      if (method == 'PATCH') {
        if (body['name'] is String) {
          col.nameZh = body['name'] as String;
          col.nameEn = body['name'] as String;
        }
        if (body['description'] is String) {
          col.descriptionZh = body['description'] as String;
          col.descriptionEn = body['description'] as String;
        }
        return (200, _serializers.clipCollectionJson(col, isEn: isEn));
      }
      if (method == 'DELETE') {
        state.clipCollections.removeWhere((c) => c.id == cid);
        return (204, null);
      }
    }

    // ── Playlists ────────────────────────────────────────────────────────
    if (method == 'GET' && path == '/playlists') {
      final includeSystem = query['include_system'] != 'false';
      final list = state.playlists
          .where((pl) => includeSystem || !pl.isSystem)
          .map((pl) => _serializers.playlistJson(pl, isEn: isEn))
          .toList();
      return (200, list);
    }
    if (method == 'POST' && path == '/playlists') {
      final name = (body['name'] as String? ?? '').trim();
      final desc = (body['description'] as String? ?? '').trim();
      final kind = (body['kind'] as String?) ?? 'custom';
      final filter = body['filter'] is Map
          ? Map<String, dynamic>.from(body['filter'] as Map)
          : null;
      final now = DateTime.now().toUtc().toIso8601String();
      final pl = DemoPlaylistRecord(
        id: state.nextId(),
        nameZh: name.isEmpty ? '新建播放列表' : name,
        nameEn: name.isEmpty ? 'New Playlist' : name,
        kind: filter != null ? 'smart' : kind,
        descriptionZh: desc,
        descriptionEn: desc,
        isSystem: false,
        isMutable: filter == null,
        isDeletable: true,
        movieNumbers: <String>[],
        smartFilter: filter,
        createdAt: now,
        updatedAt: now,
      );
      state.playlists.add(pl);
      return (201, _serializers.playlistJson(pl, isEn: isEn));
    }
    final plMatch = RegExp(
      r'^/playlists/(\d+)(?:/movies(?:/([^/]+))?)?$',
    ).firstMatch(path);
    if (plMatch != null) {
      final pid = int.parse(plMatch.group(1)!);
      final movieNum = plMatch.group(2) == null
          ? null
          : Uri.decodeComponent(plMatch.group(2)!);
      final pl = state.findPlaylist(pid);
      if (pl == null) return (404, _notFound(isEn));
      if (path.endsWith('/movies') && method == 'GET') {
        final items = pl.isSmart
            ? _serializers.resolveSmartPlaylistMovies(
                pl.smartFilter ?? const {},
              )
            : <DemoMovieRecord>[
                for (final num in pl.movieNumbers) ?state.findMovie(num),
              ];
        return (
          200,
          _serializers.paginate(
            items,
            page: int.tryParse(query['page'] ?? '') ?? 1,
            pageSize: int.tryParse(query['page_size'] ?? '') ?? 24,
            encode: (m) => _serializers.movieListItemJson(m, isEn: isEn),
          ),
        );
      }
      if (path.endsWith('/movies') && method == 'POST') {
        final nums = ((body['movie_numbers'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();
        var added = 0;
        for (final num in nums) {
          if (!pl.movieNumbers.contains(num)) {
            pl.movieNumbers.add(num);
            added++;
          }
        }
        return (
          200,
          <String, dynamic>{
            'added_count': added,
            'skipped': const <Map<String, dynamic>>[],
          },
        );
      }
      if (movieNum != null) {
        if (method == 'PUT' && !pl.movieNumbers.contains(movieNum)) {
          pl.movieNumbers.add(movieNum);
        } else if (method == 'DELETE') {
          pl.movieNumbers.remove(movieNum);
        }
        return (204, null);
      }
      if (method == 'GET') {
        return (200, _serializers.playlistJson(pl, isEn: isEn));
      }
      if (method == 'PATCH') {
        if (body['name'] is String) {
          pl.nameZh = body['name'] as String;
          pl.nameEn = body['name'] as String;
        }
        if (body['description'] is String) {
          pl.descriptionZh = body['description'] as String;
          pl.descriptionEn = body['description'] as String;
        }
        if (body['filter'] is Map) {
          pl.smartFilter = Map<String, dynamic>.from(body['filter'] as Map);
        }
        return (200, _serializers.playlistJson(pl, isEn: isEn));
      }
      if (method == 'DELETE') {
        state.playlists.removeWhere((p) => p.id == pid);
        return (204, null);
      }
    }

    // ── PornBox Videos & Video Collections ───────────────────────────────
    if (method == 'GET' && path == '/videos') {
      final keyword = (query['query'] ?? '').trim().toLowerCase();
      final filtered = state.videos.where((v) {
        if (keyword.isEmpty) return true;
        return v.title(isEn).toLowerCase().contains(keyword);
      }).toList();
      return (
        200,
        _serializers.paginate(
          filtered,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
          encode: (v) => _serializers.videoItemJson(v, isEn: isEn),
        ),
      );
    }
    final videoMatch = RegExp(r'^/videos/(\d+)$').firstMatch(path);
    if (videoMatch != null) {
      final vid = int.parse(videoMatch.group(1)!);
      final video = state.videos.where((v) => v.id == vid).firstOrNull;
      if (video == null) return (404, _notFound(isEn));
      if (method == 'GET') {
        return (
          200,
          _serializers.videoItemJson(video, isEn: isEn, detail: true),
        );
      }
      if (method == 'PATCH') {
        if (body['title'] is String) {
          video.titleZh = body['title'] as String;
          video.titleEn = body['title'] as String;
        }
        if (body['summary'] is String) {
          video.summaryZh = body['summary'] as String;
          video.summaryEn = body['summary'] as String;
        }
        return (
          200,
          _serializers.videoItemJson(video, isEn: isEn, detail: true),
        );
      }
      if (method == 'DELETE') {
        state.videos.removeWhere((v) => v.id == vid);
        for (final col in state.videoCollections) {
          col.videoIds.remove(vid);
        }
        return (204, null);
      }
    }
    if (method == 'GET' && path == '/video-collections') {
      return (
        200,
        state.videoCollections
            .map((c) => _serializers.videoCollectionJson(c, isEn: isEn))
            .toList(),
      );
    }
    if (method == 'POST' && path == '/video-collections') {
      final name = (body['name'] as String? ?? '').trim();
      final desc = (body['description'] as String? ?? '').trim();
      final now = DateTime.now().toUtc().toIso8601String();
      final col = DemoVideoCollectionRecord(
        id: state.nextId(),
        nameZh: name.isEmpty ? '新视频合集' : name,
        nameEn: name.isEmpty ? 'New Video Collection' : name,
        descriptionZh: desc,
        descriptionEn: desc,
        videoIds: <int>[],
        createdAt: now,
        updatedAt: now,
      );
      state.videoCollections.add(col);
      return (201, _serializers.videoCollectionJson(col, isEn: isEn));
    }
    final vColMatch = RegExp(
      r'^/video-collections/(\d+)(?:/videos(?:/(\d+))?)?$',
    ).firstMatch(path);
    if (vColMatch != null) {
      final cid = int.parse(vColMatch.group(1)!);
      final vid = vColMatch.group(2) == null
          ? null
          : int.parse(vColMatch.group(2)!);
      final col = state.videoCollections.where((c) => c.id == cid).firstOrNull;
      if (col == null) return (404, _notFound(isEn));
      if (path.endsWith('/videos') && method == 'GET') {
        final includePlayUrl = query['include_play_url'] == 'true';
        final items = <Map<String, dynamic>>[
          for (var i = 0; i < col.videoIds.length; i++)
            if (state.videos.where((v) => v.id == col.videoIds[i]).firstOrNull
                case final v?)
              <String, dynamic>{
                'position': i,
                'video': _serializers.videoItemJson(v, isEn: isEn),
                if (includePlayUrl) 'play_url': v.videoSource.playUrl,
                'first_media_id': v.mediaId,
                'play_provider_key': 'local',
              },
        ];
        return (
          200,
          _serializers.paginate(
            items,
            page: int.tryParse(query['page'] ?? '') ?? 1,
            pageSize: int.tryParse(query['page_size'] ?? '') ?? 50,
            encode: (e) => e,
          ),
        );
      }
      if (vid != null) {
        if (method == 'PUT' && !col.videoIds.contains(vid)) {
          col.videoIds.add(vid);
        } else if (method == 'DELETE') {
          col.videoIds.remove(vid);
        }
        return (204, null);
      }
      if (method == 'GET') {
        return (200, _serializers.videoCollectionJson(col, isEn: isEn));
      }
      if (method == 'PATCH') {
        if (body['name'] is String) {
          col.nameZh = body['name'] as String;
          col.nameEn = body['name'] as String;
        }
        return (200, _serializers.videoCollectionJson(col, isEn: isEn));
      }
      if (method == 'DELETE') {
        state.videoCollections.removeWhere((c) => c.id == cid);
        return (204, null);
      }
    }

    // ── Rankings ─────────────────────────────────────────────────────────
    if (method == 'GET' && path == '/ranking-sources') {
      return (
        200,
        const <Map<String, dynamic>>[
          <String, dynamic>{'source_key': 'javdb', 'name': 'JavDB'},
          <String, dynamic>{'source_key': 'dmm', 'name': 'DMM / FANZA'},
        ],
      );
    }
    final boardsMatch = RegExp(
      r'^/ranking-sources/([^/]+)/boards$',
    ).firstMatch(path);
    if (method == 'GET' && boardsMatch != null) {
      final src = boardsMatch.group(1)!;
      return (
        200,
        <Map<String, dynamic>>[
          <String, dynamic>{
            'source_key': src,
            'board_key': 'trending',
            'name': isEn ? 'Trending' : '热播榜',
            'supported_periods': const <String>['daily', 'weekly', 'monthly'],
            'default_period': 'daily',
          },
          <String, dynamic>{
            'source_key': src,
            'board_key': 'top250',
            'name': 'TOP 250',
            'supported_periods': const <String>['all', '2026'],
            'default_period': 'all',
          },
        ],
      );
    }
    final rankItemsMatch = RegExp(
      r'^/ranking-sources/([^/]+)/boards/([^/]+)/items$',
    ).firstMatch(path);
    if (method == 'GET' && rankItemsMatch != null) {
      final board = rankItemsMatch.group(2)!;
      final ordered = state.movies.toList();
      if (board == 'top250') {
        ordered.sort((a, b) => b.heat.compareTo(a.heat));
      }
      return (
        200,
        _serializers.paginate(
          ordered,
          page: int.tryParse(query['page'] ?? '') ?? 1,
          pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
          encode: (m) => <String, dynamic>{
            ..._serializers.movieListItemJson(m, isEn: isEn),
            'rank': ordered.indexOf(m) + 1,
          },
        ),
      );
    }

    // ── Visual / Text Image Search ───────────────────────────────────────
    if (method == 'POST' && path.startsWith('/image-search/')) {
      return (200, _buildImageSearchSession(path, body));
    }

    return null;
  }

  Map<String, dynamic> _queryMovies(
    Map<String, String> query, {
    required bool isEn,
  }) {
    final status = query['status'];
    final watchStatus = query['watch_status'];
    final collectionType = query['collection_type'];
    final actorId = int.tryParse(query['actor_id'] ?? '');
    final libraryId = int.tryParse(query['library_id'] ?? '');
    final keyword = (query['query'] ?? '').trim().toLowerCase();
    final rated = query['rated'] == 'true';
    final blacklisted = query['blacklisted'] == 'true';
    final includeBlacklisted = query['include_blacklisted'] == 'true';
    final tagIds = (query['tag_ids'] ?? '')
        .split(',')
        .map(int.tryParse)
        .whereType<int>()
        .toList();
    final mediaTagIds = (query['media_tag_ids'] ?? '')
        .split(',')
        .map(int.tryParse)
        .whereType<int>()
        .toList();
    final heatMin = int.tryParse(query['heat_min'] ?? '');
    final heatMax = int.tryParse(query['heat_max'] ?? '');

    final filtered = state.movies.where((m) {
      if (blacklisted && !m.isBlacklisted) return false;
      if (!blacklisted && !includeBlacklisted && m.isBlacklisted) return false;
      if (status == 'playable' && !m.canPlay) return false;
      if (status == 'subscribed' && !m.isSubscribed) return false;
      if (watchStatus == 'watched' && !m.watched) return false;
      if (watchStatus == 'unwatched' && m.watched) return false;
      if (collectionType == 'single' && m.isCollection) return false;
      if (collectionType == 'collection' && !m.isCollection) return false;
      if (actorId != null && !m.actorIds.contains(actorId)) return false;
      if (libraryId != null && m.libraryId != libraryId) return false;
      if (rated && !state.movieRatings.containsKey(m.movieNumber)) return false;
      if (heatMin != null && m.heat < heatMin) return false;
      if (heatMax != null && m.heat > heatMax) return false;
      if (tagIds.isNotEmpty) {
        final matchAnd = query['tag_match'] == 'and';
        final hit = matchAnd
            ? tagIds.every(m.tagIds.contains)
            : tagIds.any(m.tagIds.contains);
        if (!hit) return false;
      }
      if (mediaTagIds.isNotEmpty) {
        final matchAnd = query['media_tag_match'] == 'and';
        final hit = matchAnd
            ? mediaTagIds.every(m.mediaTagIds.contains)
            : mediaTagIds.any(m.mediaTagIds.contains);
        if (!hit) return false;
      }
      if (keyword.isNotEmpty) {
        final inNum = m.movieNumber.toLowerCase().contains(keyword);
        final inTitle =
            m.titleZh.toLowerCase().contains(keyword) ||
            m.titleEn.toLowerCase().contains(keyword);
        if (!inNum && !inTitle) return false;
      }
      return true;
    }).toList();

    final sort = query['sort'] ?? '';
    if (sort.startsWith('heat')) {
      final asc = sort.endsWith(':asc');
      filtered.sort(
        (a, b) => asc ? a.heat.compareTo(b.heat) : b.heat.compareTo(a.heat),
      );
    } else if (sort.startsWith('release_date')) {
      final asc = sort.endsWith(':asc');
      filtered.sort(
        (a, b) => asc
            ? a.releaseDate.compareTo(b.releaseDate)
            : b.releaseDate.compareTo(a.releaseDate),
      );
    }

    return _serializers.paginate(
      filtered,
      page: int.tryParse(query['page'] ?? '') ?? 1,
      pageSize: int.tryParse(query['page_size'] ?? '') ?? 20,
      encode: (m) => _serializers.movieListItemJson(m, isEn: isEn),
    );
  }

  Map<String, dynamic> _buildImageSearchSession(
    String path,
    Map<String, dynamic> body,
  ) {
    final isPlot = path.contains('plot-');
    final isCover = path.contains('cover-');
    final queryText = (body['text'] as String? ?? '').trim().toLowerCase();
    final playable = state.movies.where((m) => m.canPlay).take(4).toList();
    final items = <Map<String, dynamic>>[];

    if (isCover) {
      for (var i = 0; i < state.movies.length && items.length < 12; i++) {
        final m = state.movies[i];
        items.add(<String, dynamic>{
          'movie_id': m.id,
          'movie_number': m.movieNumber,
          'score': (0.95 - i * 0.025).clamp(0.55, 0.99),
          'image': <String, dynamic>{
            'id': 100 + m.id,
            'origin': demoPosterPath(m.posterIndex),
          },
        });
      }
    } else if (isPlot) {
      for (var i = 0; i < 12; i++) {
        final m = playable[i % playable.length];
        final source = m.videoSource!;
        final offset =
            source.thumbnailOffsets[(i * 3) % source.thumbnailOffsets.length];
        items.add(<String, dynamic>{
          'plot_image_id': 900 + i,
          'movie_id': m.id,
          'movie_number': m.movieNumber,
          'score': (0.94 - i * 0.024).clamp(0.55, 0.99),
          'image': <String, dynamic>{
            'id': 900 + i,
            'origin': source.thumbnailPath(offset),
          },
        });
      }
    } else {
      // 返回真实抽帧缩略图，点击结果可直接跳到对应影片和精确秒数！
      final seedShift = queryText.isEmpty ? 0 : queryText.codeUnits.first % 4;
      for (var i = 0; i < 12; i++) {
        final m = playable[(i + seedShift) % playable.length];
        final source = m.videoSource!;
        final thumbIdx = (i * 4 + 2) % source.thumbnailOffsets.length;
        final offset = source.thumbnailOffsets[thumbIdx];
        items.add(<String, dynamic>{
          'thumbnail_id': DemoState.thumbnailIdFor(m.mediaId!, thumbIdx),
          'media_id': m.mediaId,
          'movie_id': m.id,
          'movie_number': m.movieNumber,
          'offset_seconds': offset,
          'score': (0.96 - i * 0.022).clamp(0.6, 0.99),
          'image': <String, dynamic>{
            'id': DemoState.thumbnailIdFor(m.mediaId!, thumbIdx),
            'origin': source.thumbnailPath(offset),
          },
        });
      }
    }

    return <String, dynamic>{
      'session_id': 'demo-img-${state.nextId()}',
      'status': 'ready',
      'page_size': items.length,
      'next_cursor': null,
      'expires_at': '2030-01-01T00:00:00Z',
      'items': items,
    };
  }

  Map<String, dynamic> _notFound(bool isEn) => <String, dynamic>{
    'error': <String, dynamic>{
      'code': 'not_found',
      'message': isEn ? 'Resource not found' : '资源不存在',
    },
  };
}
