import 'package:sakuramedia/app/demo/demo_catalog.dart';
import 'package:sakuramedia/app/demo/demo_state.dart';

/// 将 [DemoState] 内存实体序列化为与 SakuraMediaBE 完全一致的双语 JSON 响应体。
class DemoSerializers {
  DemoSerializers(this.state);

  final DemoState state;

  Map<String, dynamic> paginate<T>(
    List<T> allItems, {
    required int page,
    required int pageSize,
    required Object? Function(T item) encode,
  }) {
    final safePage = page < 1 ? 1 : page;
    final safePageSize = pageSize < 1 ? 20 : pageSize;
    final start = (safePage - 1) * safePageSize;
    final slice = start >= allItems.length
        ? const <Never>[]
        : allItems.sublist(
            start,
            (start + safePageSize).clamp(0, allItems.length),
          );
    return <String, dynamic>{
      'items': slice.map(encode).toList(),
      'page': safePage,
      'page_size': safePageSize,
      'total': allItems.length,
    };
  }

  String seriesName(int index, bool isEn) {
    final pair = kDemoSeriesNames[index % kDemoSeriesNames.length];
    return isEn ? pair.$2 : pair.$1;
  }

  String makerName(int index, bool isEn) {
    final pair = kDemoMakerNames[index % kDemoMakerNames.length];
    return isEn ? pair.$2 : pair.$1;
  }

  String directorName(int index, bool isEn) {
    final pair = kDemoDirectorNames[index % kDemoDirectorNames.length];
    return isEn ? pair.$2 : pair.$1;
  }

  String libraryName(int? libraryId, bool isEn) {
    return switch (libraryId) {
      1 => isEn ? 'Local NAS' : '本地主库',
      2 => isEn ? '115 Cloud' : '115 云盘',
      3 => isEn ? 'PornBox Videos' : '独立视频库',
      _ => isEn ? 'Local NAS' : '本地主库',
    };
  }

  Map<String, dynamic> movieListItemJson(
    DemoMovieRecord movie, {
    required bool isEn,
  }) {
    final score = state.averageScoreFor(movie.movieNumber);
    final ratings = state.movieRatings[movie.movieNumber] ?? const <int, int>{};
    final actorNames = <String>[
      for (final actorId in movie.actorIds.take(3))
        if (state.findActor(actorId) case final actor?) actor.displayName(isEn),
    ];
    final source = movie.videoSource;
    return <String, dynamic>{
      'id': movie.id,
      'javdb_id': 'demo-${movie.movieNumber}',
      'movie_number': movie.movieNumber,
      'title': movie.title(isEn),
      'series_id': movie.seriesIndex + 1,
      'series_name': seriesName(movie.seriesIndex, isEn),
      'cover_image': <String, dynamic>{
        'id': 100 + movie.id,
        'origin': demoPosterPath(movie.posterIndex),
      },
      'thin_cover_image': null,
      'release_date': movie.releaseDate,
      'duration_minutes': movie.durationMinutes,
      'heat': movie.heat,
      'is_subscribed': movie.isSubscribed,
      'is_blacklisted': movie.isBlacklisted,
      'can_play': movie.canPlay,
      'my_score': score,
      'my_rating_values': <String, int>{
        for (final entry in ratings.entries) entry.key.toString(): entry.value,
      },
      'actor_names': actorNames,
      'watch_progress':
          movie.canPlay && (movie.lastPositionSeconds != null || movie.watched)
          ? <String, dynamic>{
              'media_id': movie.mediaId,
              'position_seconds': movie.lastPositionSeconds ?? 0,
              'duration_seconds': source!.durationSeconds,
              'last_watched_at': movie.lastWatchedAt ?? '2026-12-14T09:00:00Z',
              'finished': movie.watched,
            }
          : null,
      'media_items': movie.canPlay
          ? <Map<String, dynamic>>[
              <String, dynamic>{
                'valid': true,
                'resolution': source!.resolution,
              },
            ]
          : const <Map<String, dynamic>>[],
    };
  }

  Map<String, dynamic> movieDetailJson(
    DemoMovieRecord movie, {
    required bool isEn,
  }) {
    final moviePoints = state.points
        .where((p) => p.movieNumber == movie.movieNumber)
        .toList();
    final playlistsForMovie = state.playlists
        .where(
          (pl) => !pl.isSmart && pl.movieNumbers.contains(movie.movieNumber),
        )
        .toList();
    final source = movie.videoSource;
    final plotFrames = <Map<String, dynamic>>[
      if (source != null)
        for (final idx in const <int>[2, 6, 10, 14])
          if (idx < source.thumbnailOffsets.length)
            <String, dynamic>{
              'id': movie.id * 100 + idx,
              'origin': source.thumbnailPath(source.thumbnailOffsets[idx]),
            },
      if (source == null)
        for (var i = 0; i < 4; i++)
          <String, dynamic>{
            'id': movie.id * 100 + i,
            'origin': demoFramePath(movie.posterIndex + i * 3),
          },
    ];
    final heroCover = movie.posterIndex == 0
        ? kDemoHeroFramePath
        : (source != null
              ? source.thumbnailPath(
                  source.thumbnailOffsets[source.thumbnailOffsets.length ~/ 3],
                )
              : demoFramePath(movie.posterIndex));

    return <String, dynamic>{
      'id': movie.id,
      'metadata_source': <String, dynamic>{'display_name': 'Demo Catalog'},
      'movie_number': movie.movieNumber,
      'title': movie.title(isEn),
      'series_id': movie.seriesIndex + 1,
      'series_name': seriesName(movie.seriesIndex, isEn),
      'maker_name': makerName(movie.makerIndex, isEn),
      'director_name': directorName(movie.directorIndex, isEn),
      'cover_image': <String, dynamic>{
        'id': 200 + movie.id,
        'origin': heroCover,
      },
      'thin_cover_image': <String, dynamic>{
        'id': 100 + movie.id,
        'origin': demoPosterPath(movie.posterIndex),
      },
      'release_date': movie.releaseDate,
      'duration_minutes': movie.durationMinutes,
      'interaction_stats': <String, num>{
        'score': 4.4 + (movie.id % 6) * 0.1,
        'watched_count': 120 + movie.id * 17,
        'want_watch_count': 280 + movie.id * 29,
        'comment_count': 24 + movie.id * 3,
      },
      'stats_source': 'plugin.demo.stats',
      'heat': movie.heat,
      'is_collection': movie.isCollection,
      'is_subscribed': movie.isSubscribed,
      'is_blacklisted': movie.isBlacklisted,
      'can_play': movie.canPlay,
      'summary': movie.summary(isEn),
      'plot_images': plotFrames,
      'actors': <Map<String, dynamic>>[
        for (final actorId in movie.actorIds)
          if (state.findActor(actorId) case final actor?)
            <String, dynamic>{
              'id': actor.id,
              'name': isEn ? actor.nameEn : actor.nameZh,
              'alias_name': isEn ? actor.aliasEn : actor.aliasZh,
              'display_name': actor.displayName(isEn),
              'gender': 1,
              'is_subscribed': actor.isSubscribed,
              'profile_image': actor.avatarPath == null
                  ? null
                  : <String, dynamic>{
                      'id': actor.id,
                      'origin': actor.avatarPath,
                    },
            },
      ],
      'is_actors_manually_managed': false,
      'tags': <Map<String, dynamic>>[
        for (final tagId in movie.tagIds)
          for (final seed in kDemoTagSeeds)
            if (seed.id == tagId)
              <String, dynamic>{
                'tag_id': seed.id,
                'name': isEn ? seed.nameEn : seed.nameZh,
              },
      ],
      'media_items': movie.canPlay
          ? <Map<String, dynamic>>[
              mediaItemJson(
                mediaId: movie.mediaId!,
                libraryId: movie.libraryId ?? 1,
                fileName: '${movie.movieNumber}-${source!.slug}.mp4',
                source: source,
                isEn: isEn,
                mediaTagIds: movie.mediaTagIds,
                lastPositionSeconds: movie.lastPositionSeconds,
                lastWatchedAt: movie.lastWatchedAt,
                watched: movie.watched,
                points: moviePoints,
              ),
            ]
          : const <Map<String, dynamic>>[],
      'points': moviePoints.map(moviePointJson).toList(),
      'merge_playback_candidates': const <Map<String, dynamic>>[],
      'playlists': <Map<String, dynamic>>[
        for (final pl in playlistsForMovie)
          <String, dynamic>{
            'id': pl.id,
            'name': pl.name(isEn),
            'kind': pl.kind,
            'is_system': pl.isSystem,
          },
      ],
      'favorite_playlist_id': 10,
      'rankings': movie.id <= 8
          ? <Map<String, dynamic>>[
              <String, dynamic>{
                'source_key': 'javdb',
                'source_name': 'JavDB',
                'board_key': 'trending',
                'board_name': isEn ? 'Trending' : '热播榜',
                'period': 'daily',
                'rank': movie.id,
              },
            ]
          : const <Map<String, dynamic>>[],
    };
  }

  Map<String, dynamic> mediaItemJson({
    required int mediaId,
    required int libraryId,
    required String fileName,
    required DemoVideoSource source,
    required bool isEn,
    List<int> mediaTagIds = const <int>[],
    int? lastPositionSeconds,
    String? lastWatchedAt,
    bool watched = false,
    List<DemoPointRecord> points = const <DemoPointRecord>[],
  }) {
    return <String, dynamic>{
      'media_id': mediaId,
      'library_id': libraryId,
      'library_name': libraryName(libraryId, isEn),
      'library_mode': 'managed',
      'provider_key': libraryId == 2 ? 'cloud115' : 'local',
      'play_url': source.playUrl,
      'file_name': fileName,
      'resolution': source.resolution,
      'file_size_bytes': source.fileSizeBytes,
      'duration_seconds': source.durationSeconds,
      'valid': true,
      'thumbnail_generation_state': 'succeeded',
      'progress': (lastPositionSeconds != null || watched)
          ? <String, dynamic>{
              'last_position_seconds': lastPositionSeconds ?? 0,
              'last_watched_at': lastWatchedAt ?? '2026-12-14T09:00:00Z',
              'finished': watched,
            }
          : null,
      'points': points.map(moviePointJson).toList(),
      'tags': <Map<String, dynamic>>[
        for (final tagId in mediaTagIds)
          for (final tag in state.mediaTags)
            if (tag.id == tagId)
              <String, dynamic>{'id': tag.id, 'name': tag.name(isEn)},
      ],
      'is_media_tags_manually_managed': false,
      'video_info': <String, dynamic>{
        'container': <String, dynamic>{
          'duration_seconds': source.durationSeconds,
          'bit_rate': source.bitRate,
          'size_bytes': source.fileSizeBytes,
        },
        'video': <String, dynamic>{
          'codec_name': 'h264',
          'profile': 'High',
          'bit_rate': source.bitRate,
          'width': source.width,
          'height': source.height,
          'frame_rate': source.frameRate,
          'pixel_format': 'yuv420p',
        },
        'audio': <String, dynamic>{
          'codec_name': 'aac',
          'profile': 'LC',
          'bit_rate': 128000,
          'sample_rate': 48000,
          'channels': 2,
        },
        'subtitles': const <Map<String, dynamic>>[],
      },
    };
  }

  Map<String, dynamic> moviePointJson(DemoPointRecord p) => <String, dynamic>{
    'point_id': p.pointId,
    'media_id': p.mediaId,
    'thumbnail_id': p.thumbnailId,
    'offset_seconds': p.offsetSeconds,
    'image': <String, dynamic>{'id': p.thumbnailId, 'origin': p.imageOrigin},
  };

  Map<String, dynamic> mediaPointJson(DemoPointRecord p) => <String, dynamic>{
    'point_id': p.pointId,
    'media_id': p.mediaId,
    'movie_number': p.movieNumber,
    'video_item_id': p.videoItemId,
    'thumbnail_id': p.thumbnailId,
    'offset_seconds': p.offsetSeconds,
    'image': <String, dynamic>{'id': p.thumbnailId, 'origin': p.imageOrigin},
    'created_at': p.createdAt,
  };

  List<Map<String, dynamic>> mediaThumbnailsJson(int mediaId) {
    final source = state.videoSourceForMediaId(mediaId) ?? kDemoVideoTos;
    final offsets = source.thumbnailOffsets;
    return <Map<String, dynamic>>[
      for (var i = 0; i < offsets.length; i++)
        <String, dynamic>{
          'thumbnail_id': DemoState.thumbnailIdFor(mediaId, i),
          'media_id': mediaId,
          'offset_seconds': offsets[i],
          'image': <String, dynamic>{
            'id': DemoState.thumbnailIdFor(mediaId, i),
            'origin': source.thumbnailPath(offsets[i]),
          },
          'width': 320,
          'height': (320 * source.height / source.width).round(),
        },
    ];
  }

  Map<String, dynamic> actorJson(
    DemoActorRecord actor, {
    required bool isEn,
    bool detail = false,
  }) {
    final movieCount = state.movies
        .where((m) => m.actorIds.contains(actor.id))
        .length;
    return <String, dynamic>{
      'id': actor.id,
      'name': isEn ? actor.nameEn : actor.nameZh,
      'alias_name': isEn ? actor.aliasEn : actor.aliasZh,
      'display_name': actor.displayName(isEn),
      'profile_image': actor.avatarPath == null
          ? null
          : <String, dynamic>{'id': actor.id, 'origin': actor.avatarPath},
      'is_subscribed': actor.isSubscribed,
      'movie_count': movieCount,
      'age': actor.age,
      'birthday': actor.birthday,
      'height_cm': actor.heightCm,
      'bust_cm': actor.bustCm,
      'waist_cm': actor.waistCm,
      'hips_cm': actor.hipsCm,
      'cup': actor.cup,
      if (detail) ...<String, dynamic>{
        'gender': 1,
        'birthplace': isEn ? actor.birthplaceEn : actor.birthplaceZh,
        'blood_type': actor.bloodType,
        'display_name_override': actor.displayNameOverride,
        'has_profile_image_override': false,
        'mutation_revision': 1,
        'manual_fields': const <String>[],
      },
    };
  }

  Map<String, dynamic> playlistJson(
    DemoPlaylistRecord pl, {
    required bool isEn,
  }) {
    final count = pl.isSmart
        ? resolveSmartPlaylistMovies(pl.smartFilter ?? const {}).length
        : pl.movieNumbers.length;
    return <String, dynamic>{
      'id': pl.id,
      'name': pl.name(isEn),
      'kind': pl.kind,
      'description': pl.description(isEn),
      'is_system': pl.isSystem,
      'is_mutable': pl.isMutable,
      'is_deletable': pl.isDeletable,
      'is_smart': pl.isSmart,
      'smart_filter': pl.smartFilter,
      'movie_count': count,
      'created_at': pl.createdAt,
      'updated_at': pl.updatedAt,
    };
  }

  List<DemoMovieRecord> resolveSmartPlaylistMovies(
    Map<String, dynamic> filter,
  ) {
    final statuses = (filter['statuses'] as List?)?.cast<String>() ?? const [];
    final heatMin = filter['heat_min'] as int?;
    final heatMax = filter['heat_max'] as int?;
    final tagIds = (filter['tag_ids'] as List?)?.cast<int>() ?? const [];
    final excludeTagIds =
        (filter['exclude_tag_ids'] as List?)?.cast<int>() ?? const [];
    final actorIds = (filter['actor_ids'] as List?)?.cast<int>() ?? const [];
    final actorCounts =
        (filter['actor_counts'] as List?)?.cast<String>() ?? const [];
    final actorSubscription = filter['actor_subscription'] as String? ?? 'all';
    final makerNames =
        (filter['maker_names'] as List?)?.cast<String>() ?? const [];
    final seriesIds = (filter['series_ids'] as List?)?.cast<int>() ?? const [];
    final releaseRecentDays = filter['release_recent_days'] as int?;
    final releaseCutoff = releaseRecentDays == null
        ? null
        : DateTime.now().subtract(Duration(days: releaseRecentDays));
    final subActorIds = state.actors
        .where((a) => a.isSubscribed)
        .map((a) => a.id)
        .toSet();
    final result = state.movies.where((m) {
      if (m.isBlacklisted) return false;
      if (statuses.contains('playable') && !m.canPlay) return false;
      if (statuses.contains('subscribed') && !m.isSubscribed) return false;
      if (heatMin != null && m.heat < heatMin) return false;
      if (heatMax != null && m.heat > heatMax) return false;
      if (tagIds.isNotEmpty && !m.tagIds.any(tagIds.contains)) return false;
      if (excludeTagIds.isNotEmpty && m.tagIds.any(excludeTagIds.contains)) {
        return false;
      }
      if (actorIds.isNotEmpty && !m.actorIds.any(actorIds.contains)) {
        return false;
      }
      if (actorCounts.isNotEmpty) {
        final count = m.actorIds.length;
        final matchesCount =
            (actorCounts.contains('1') && count == 1) ||
            (actorCounts.contains('2') && count == 2) ||
            (actorCounts.contains('3') && count == 3) ||
            (actorCounts.contains('4+') && count >= 4);
        if (!matchesCount) return false;
      }
      if (actorSubscription == 'subscribed' &&
          !m.actorIds.any(subActorIds.contains)) {
        return false;
      }
      if (actorSubscription == 'unsubscribed' &&
          (m.actorIds.isEmpty || m.actorIds.any(subActorIds.contains))) {
        return false;
      }
      if (makerNames.isNotEmpty) {
        final zh = makerName(m.makerIndex, false);
        final en = makerName(m.makerIndex, true);
        if (!makerNames.contains(zh) && !makerNames.contains(en)) return false;
      }
      if (seriesIds.isNotEmpty && !seriesIds.contains(m.seriesIndex + 1)) {
        return false;
      }
      if (releaseCutoff != null) {
        final parsed = DateTime.tryParse(m.releaseDate);
        if (parsed == null || parsed.isBefore(releaseCutoff)) return false;
      }
      return true;
    }).toList();
    result.sort((a, b) => b.heat.compareTo(a.heat));
    return result;
  }

  Map<String, dynamic> clipJson(
    DemoClipRecord clip, {
    required bool isEn,
    bool detail = false,
  }) {
    final offsets = clip.videoSource.thumbnailOffsets
        .where(
          (sec) =>
              sec >= clip.startOffsetSeconds && sec <= clip.endOffsetSeconds,
        )
        .toList();
    final memberCols = state.clipCollections
        .where((c) => c.clipIds.contains(clip.clipId))
        .toList();
    return <String, dynamic>{
      'clip_id': clip.clipId,
      'media_id': clip.mediaId,
      'movie_number': clip.movieNumber,
      'start_offset_seconds': clip.startOffsetSeconds,
      'end_offset_seconds': clip.endOffsetSeconds,
      'title': clip.title(isEn),
      'duration_seconds': clip.durationSeconds,
      'file_size_bytes': clip.fileSizeBytes,
      'cover_image': <String, dynamic>{
        'id': clip.clipId,
        'origin': clip.coverOrigin,
      },
      'stream_url': clip.videoSource.playUrl,
      'created_at': clip.createdAt,
      if (detail) ...<String, dynamic>{
        'preview_frames': <Map<String, dynamic>>[
          for (var i = 0; i < offsets.length; i++)
            <String, dynamic>{
              'id': clip.clipId * 100 + i,
              'origin': clip.videoSource.thumbnailPath(offsets[i]),
            },
        ],
        'collections': <Map<String, dynamic>>[
          for (final col in memberCols)
            <String, dynamic>{'id': col.id, 'name': col.name(isEn)},
        ],
      },
    };
  }

  Map<String, dynamic> clipCollectionJson(
    DemoClipCollectionRecord col, {
    required bool isEn,
  }) {
    final firstClip = state.clips
        .where((c) => col.clipIds.contains(c.clipId))
        .firstOrNull;
    return <String, dynamic>{
      'id': col.id,
      'name': col.name(isEn),
      'description': col.description(isEn),
      'clip_count': col.clipIds.length,
      'cover_image': firstClip == null
          ? null
          : <String, dynamic>{
              'id': firstClip.clipId,
              'origin': firstClip.coverOrigin,
            },
      'created_at': col.createdAt,
      'updated_at': col.updatedAt,
    };
  }

  Map<String, dynamic> momentCollectionJson(
    DemoMomentCollectionRecord col, {
    required bool isEn,
  }) {
    final firstPoint = state.points
        .where((p) => col.pointIds.contains(p.pointId))
        .firstOrNull;
    return <String, dynamic>{
      'id': col.id,
      'name': col.name(isEn),
      'description': col.description(isEn),
      'point_count': col.pointIds.length,
      'cover_image': firstPoint == null
          ? null
          : <String, dynamic>{
              'id': firstPoint.thumbnailId,
              'origin': firstPoint.imageOrigin,
            },
      'created_at': col.createdAt,
      'updated_at': col.updatedAt,
    };
  }

  Map<String, dynamic> videoItemJson(
    DemoVideoItemRecord video, {
    required bool isEn,
    bool detail = false,
  }) {
    final cols = state.videoCollections
        .where((c) => c.videoIds.contains(video.id))
        .toList();
    final vPoints = state.points
        .where((p) => p.mediaId == video.mediaId)
        .toList();
    return <String, dynamic>{
      'id': video.id,
      'title': video.title(isEn),
      'summary': video.summary(isEn),
      'cover_image': <String, dynamic>{
        'id': video.id,
        'origin': video.coverOrigin,
      },
      'release_date': '2026-12-10',
      'duration_seconds': video.videoSource.durationSeconds,
      'file_size_bytes': video.videoSource.fileSizeBytes,
      'cover_width': video.videoSource.width,
      'cover_height': video.videoSource.height,
      'media_count': 1,
      'can_play': true,
      'library_mode': 'managed',
      'collections': <Map<String, dynamic>>[
        for (final c in cols)
          <String, dynamic>{'id': c.id, 'name': c.name(isEn)},
      ],
      'created_at': video.createdAt,
      'updated_at': video.createdAt,
      if (detail)
        'media_items': <Map<String, dynamic>>[
          mediaItemJson(
            mediaId: video.mediaId,
            libraryId: 3,
            fileName: '${video.videoSource.slug}.mp4',
            source: video.videoSource,
            isEn: isEn,
            points: vPoints,
          ),
        ],
    };
  }

  Map<String, dynamic> videoCollectionJson(
    DemoVideoCollectionRecord col, {
    required bool isEn,
  }) {
    final firstVideo = state.videos
        .where((v) => col.videoIds.contains(v.id))
        .firstOrNull;
    return <String, dynamic>{
      'id': col.id,
      'name': col.name(isEn),
      'description': col.description(isEn),
      'item_count': col.videoIds.length,
      'cover_image': firstVideo == null
          ? null
          : <String, dynamic>{
              'id': firstVideo.id,
              'origin': firstVideo.coverOrigin,
            },
      'created_at': col.createdAt,
      'updated_at': col.updatedAt,
    };
  }

  Map<String, dynamic> movieRatingJson(
    String movieNumber, {
    required bool isEn,
  }) {
    final saved = state.movieRatings[movieNumber];
    if (saved == null || saved.isEmpty) {
      return <String, dynamic>{
        'movie_number': movieNumber,
        'rated': false,
        'total_score': null,
        'values': const <Map<String, dynamic>>[],
        'updated_at': null,
      };
    }
    return <String, dynamic>{
      'movie_number': movieNumber,
      'rated': true,
      'total_score': state.averageScoreFor(movieNumber),
      'values': <Map<String, dynamic>>[
        for (final dim in state.ratingDimensions)
          if (saved.containsKey(dim.id))
            <String, dynamic>{
              'dimension_id': dim.id,
              'name': dim.name(isEn),
              'value': saved[dim.id],
              'min_value': dim.minValue,
              'max_value': dim.maxValue,
            },
      ],
      'updated_at': '2026-12-14T09:00:00Z',
    };
  }

  /// 对演示候选源执行真实的选源规则演练评估（支持即时修改阈值/关键词/排序预览）。
  Map<String, dynamic> evaluateSelectionPolicyPreview({
    required String movieNumber,
    required Map<String, dynamic> rules,
    required bool isEn,
    required bool draft,
  }) {
    final normalizedNum = movieNumber.trim().isEmpty
        ? 'SKR-042'
        : movieNumber.trim().toUpperCase();
    final indexerKinds = ((rules['indexer_kinds'] as List?) ?? const [])
        .map((e) => e.toString().toLowerCase())
        .toList();
    final indexerNames = ((rules['indexer_names'] as List?) ?? const [])
        .map((e) => e.toString().toLowerCase())
        .toList();
    final minSize = (rules['min_size_bytes'] as num?)?.toInt() ?? 0;
    final maxSize = (rules['max_size_bytes'] as num?)?.toInt();
    final minSeeders = (rules['min_seeders'] as num?)?.toInt() ?? 0;
    final maxAgeDays = (rules['max_age_days'] as num?)?.toInt();
    final matchTitle = rules['match_title'] as bool? ?? true;
    final matchDescription = rules['match_description'] as bool? ?? true;
    final excludedTerms = ((rules['excluded_terms'] as List?) ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final requiredGroups = ((rules['required_groups'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final preferredGroups = ((rules['preferred_groups'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final priorityNames =
        ((rules['indexer_priority_names'] as List?) ?? const [])
            .map((e) => e.toString().toLowerCase())
            .toList();
    final ranking = ((rules['ranking'] as List?) ?? const ['size_desc'])
        .map((e) => e.toString())
        .toList();

    final rejectionCounts = <String, int>{};
    final evaluated =
        <
          ({
            DemoDownloadCandidateSeed seed,
            String fullTitle,
            bool eligible,
            List<Map<String, dynamic>> rejections,
            List<String> matchedReq,
            String? matchedPrefLabel,
            int? prefRank,
          })
        >[];

    for (final seed in kDemoDownloadCandidateSeeds) {
      final fullTitle = '$normalizedNum.${seed.titleSuffix}';
      final haystack = <String>[
        if (matchTitle) fullTitle,
        if (matchDescription) seed.description,
      ].join(' ').toLowerCase();

      final rejections = <Map<String, dynamic>>[];
      void reject(String code, String message, {String? term}) {
        rejectionCounts[code] = (rejectionCounts[code] ?? 0) + 1;
        rejections.add(<String, dynamic>{
          'code': code,
          'message': message,
          'term': ?term,
        });
      }

      if (indexerKinds.isNotEmpty &&
          !indexerKinds.contains(seed.indexerKind.toLowerCase())) {
        reject(
          'indexer_kind_not_allowed',
          isEn ? 'Indexer kind excluded' : '索引器类型不在允许列表',
        );
      }
      if (indexerNames.isNotEmpty &&
          !indexerNames.contains(seed.indexerName.toLowerCase())) {
        reject(
          'indexer_name_not_allowed',
          isEn ? 'Indexer not allowed' : '索引器名称不在允许列表',
        );
      }
      if (seed.sizeBytes < minSize) {
        reject(
          'size_below_min',
          isEn ? 'File smaller than minimum' : '体积小于最小限制',
        );
      }
      if (maxSize != null && seed.sizeBytes > maxSize) {
        reject(
          'size_above_max',
          isEn ? 'File larger than maximum' : '体积超过最大限制',
        );
      }
      final isEd2k = seed.sourceUri.toLowerCase().startsWith('ed2k://');
      if (!isEd2k && seed.seeders < minSeeders) {
        reject('seeders_below_min', isEn ? 'Not enough seeders' : '做种数低于最小阈值');
      }
      if (maxAgeDays != null && seed.ageDays > maxAgeDays) {
        reject(
          'age_above_max',
          isEn ? 'Release older than max age' : '发布时间超出限制',
        );
      }
      for (final term in excludedTerms) {
        if (haystack.contains(term.toLowerCase())) {
          reject(
            'excluded_term_matched',
            isEn ? 'Matched excluded keyword: $term' : '命中排除词：$term',
            term: term,
          );
          break;
        }
      }
      final matchedReq = <String>[];
      for (var g = 0; g < requiredGroups.length; g++) {
        final group = requiredGroups[g];
        final terms = ((group['terms'] as List?) ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (terms.isEmpty) continue;
        final label = (group['label'] as String?)?.trim();
        final hit = terms.any((t) => haystack.contains(t.toLowerCase()));
        if (hit) {
          matchedReq.add(
            label != null && label.isNotEmpty ? label : '#${g + 1}',
          );
        } else {
          reject(
            'required_group_unmatched',
            isEn ? 'Missing required keywords' : '未命中必含关键词组',
          );
        }
      }

      String? matchedPrefLabel;
      int? prefRank;
      for (var g = 0; g < preferredGroups.length; g++) {
        final group = preferredGroups[g];
        final terms = ((group['terms'] as List?) ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (terms.any((t) => haystack.contains(t.toLowerCase()))) {
          final label = (group['label'] as String?)?.trim();
          matchedPrefLabel = label != null && label.isNotEmpty
              ? label
              : '#${g + 1}';
          prefRank = g + 1;
          break;
        }
      }

      evaluated.add((
        seed: seed,
        fullTitle: fullTitle,
        eligible: rejections.isEmpty,
        rejections: rejections,
        matchedReq: matchedReq,
        matchedPrefLabel: matchedPrefLabel,
        prefRank: prefRank,
      ));
    }

    int compareEligible(
      ({
        DemoDownloadCandidateSeed seed,
        String fullTitle,
        bool eligible,
        List<Map<String, dynamic>> rejections,
        List<String> matchedReq,
        String? matchedPrefLabel,
        int? prefRank,
      })
      a,
      ({
        DemoDownloadCandidateSeed seed,
        String fullTitle,
        bool eligible,
        List<Map<String, dynamic>> rejections,
        List<String> matchedReq,
        String? matchedPrefLabel,
        int? prefRank,
      })
      b,
    ) {
      final aPref = a.prefRank ?? 9999;
      final bPref = b.prefRank ?? 9999;
      if (aPref != bPref) return aPref.compareTo(bPref);
      int indexerRank(String name) {
        final idx = priorityNames.indexOf(name.toLowerCase());
        return idx < 0 ? 999 : idx;
      }

      for (final rule in ranking) {
        final cmp = switch (rule) {
          'seeders_desc' => b.seed.seeders.compareTo(a.seed.seeders),
          'size_desc' => b.seed.sizeBytes.compareTo(a.seed.sizeBytes),
          'published_at_desc' => a.seed.ageDays.compareTo(b.seed.ageDays),
          'indexer_priority' => indexerRank(
            a.seed.indexerName,
          ).compareTo(indexerRank(b.seed.indexerName)),
          _ => 0,
        };
        if (cmp != 0) return cmp;
      }
      return 0;
    }

    final eligibleItems = evaluated.where((e) => e.eligible).toList()
      ..sort(compareEligible);
    final rejectedItems = evaluated.where((e) => !e.eligible).toList();
    final ordered = [...eligibleItems, ...rejectedItems];

    final now = DateTime.utc(2026, 12, 14, 12);
    return <String, dynamic>{
      'draft': draft,
      'policy_version': state.selectionPolicyVersion,
      'raw_candidate_count': ordered.length,
      'system_candidate_count': ordered.length,
      'eligible_candidate_count': eligibleItems.length,
      'policy_filtered_count': rejectedItems.length,
      'rejection_counts': rejectionCounts,
      'selected_source_uri': eligibleItems.isEmpty
          ? null
          : eligibleItems.first.seed.sourceUri,
      'candidates': <Map<String, dynamic>>[
        for (var i = 0; i < ordered.length; i++)
          <String, dynamic>{
            'source_uri': ordered[i].seed.sourceUri,
            'source_kind':
                ordered[i].seed.sourceUri.toLowerCase().startsWith('ed2k://')
                ? 'ed2k'
                : 'magnet',
            'has_compatible_client': true,
            'indexer_name': ordered[i].seed.indexerName,
            'indexer_kind': ordered[i].seed.indexerKind,
            'resolved_client_id': 1,
            'resolved_client_name': 'qBittorrent NAS',
            'download_clients': const <Map<String, dynamic>>[
              <String, dynamic>{'id': 1, 'name': 'qBittorrent NAS'},
            ],
            'movie_number': normalizedNum,
            'title': ordered[i].fullTitle,
            'release_title': ordered[i].fullTitle,
            'description': ordered[i].seed.description,
            'published_at': now
                .subtract(Duration(days: ordered[i].seed.ageDays))
                .toIso8601String(),
            'size_bytes': ordered[i].seed.sizeBytes,
            'seeders': ordered[i].seed.seeders,
            'selection_evaluation': <String, dynamic>{
              'eligible': ordered[i].eligible,
              'rejection_reasons': ordered[i].rejections,
              'matched_required_group_labels': ordered[i].matchedReq,
              'matched_preferred_group_label': ordered[i].matchedPrefLabel,
              'preference_rank': ordered[i].prefRank,
              'selection_rank': ordered[i].eligible ? i + 1 : null,
              'within_attempt_limit': ordered[i].eligible && i < 3,
            },
          },
      ],
    };
  }
}
