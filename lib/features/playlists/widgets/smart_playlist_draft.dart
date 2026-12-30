import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';

const Object _smartPlaylistDraftUnset = Object();

/// 滚动时间窗口预设档位（天）。
const List<int> smartPlaylistRecentDayOptions = <int>[7, 30, 90, 180, 365];

/// 智能列表编辑器里的筛选草稿；提交时翻译成后端 `filter` 快照。
@immutable
class SmartPlaylistDraft {
  const SmartPlaylistDraft({
    this.statuses = const <MovieStatusFilter>{},
    this.statusMatch = TagMatchMode.or,
    this.watchStatuses = const <MovieWatchStatusFilter>{},
    this.watchMatch = TagMatchMode.or,
    this.subtitleStatus = MovieSubtitleStatusFilter.all,
    this.collectionType = MovieCollectionTypeFilter.single,
    this.numberSource = MovieNumberSourceFilter.all,
    this.sortField = PlaylistSortField.releaseDate,
    this.sortDirection = SortDirection.desc,
    this.years = const <int>{},
    this.releaseRecentDays,
    this.addedRecentDays,
    this.resolutions = const <PlaylistResolutionFilter>{},
    this.interaction = MovieInteractionFilter.initial,
    this.actorAgeMin,
    this.actorAgeMax,
    this.excludeTagIds = const <int>[],
    this.mediaTagIds = const <int>[],
    this.mediaTagMatch = TagMatchMode.or,
    this.actorIds = const <int>[],
    this.actorMatch = TagMatchMode.or,
    this.actorCounts = const <PlaylistActorCountFilter>{},
    this.actorSubscription = PlaylistActorSubscriptionFilter.all,
    this.makerNames = const <String>[],
    this.seriesIds = const <int>[],
  });

  factory SmartPlaylistDraft.fromFilter(SmartPlaylistFilterDto? filter) {
    if (filter == null) return const SmartPlaylistDraft();
    final sort = playlistSortFromApi(filter.sort);
    return SmartPlaylistDraft(
      statuses: filter.statuses.map(MovieStatusFilterX.fromApiValue).toSet(),
      statusMatch: TagMatchModeX.fromApiValue(filter.statusMatch),
      watchStatuses: filter.watchStatuses
          .map(MovieWatchStatusFilterX.fromApiValue)
          .toSet(),
      watchMatch: TagMatchModeX.fromApiValue(filter.watchMatch),
      subtitleStatus: MovieSubtitleStatusFilterX.fromApiValue(
        filter.subtitleStatus,
      ),
      collectionType: MovieCollectionTypeFilterX.fromApiValue(
        filter.collectionType,
      ),
      numberSource: MovieNumberSourceFilterX.fromApiValue(filter.numberSource),
      sortField: sort?.field ?? PlaylistSortField.releaseDate,
      sortDirection: sort?.direction ?? SortDirection.desc,
      years: filter.releaseRecentDays != null
          ? const <int>{}
          : filter.years.toSet(),
      releaseRecentDays: filter.releaseRecentDays,
      addedRecentDays: filter.addedRecentDays,
      resolutions: filter.resolutions
          .map(PlaylistResolutionFilterX.fromApiValue)
          .whereType<PlaylistResolutionFilter>()
          .toSet(),
      interaction: filter.heatMin == null && filter.heatMax == null
          ? MovieInteractionFilter.initial
          : MovieInteractionFilter.initial.withRange(
              MovieInteractionMetric.heat,
              min: filter.heatMin,
              max: filter.heatMax,
            ),
      actorAgeMin: filter.actorAgeMin,
      actorAgeMax: filter.actorAgeMax,
      excludeTagIds: filter.excludeTagIds,
      mediaTagIds: filter.mediaTagIds,
      mediaTagMatch: TagMatchModeX.fromApiValue(filter.mediaTagMatch),
      actorIds: filter.actorIds,
      actorMatch: TagMatchModeX.fromApiValue(filter.actorMatch),
      actorCounts: filter.actorCounts
          .map(PlaylistActorCountFilterX.fromApiValue)
          .whereType<PlaylistActorCountFilter>()
          .toSet(),
      actorSubscription: PlaylistActorSubscriptionFilterX.fromApiValue(
        filter.actorSubscription,
      ),
      makerNames: filter.makerNames,
      seriesIds: filter.seriesIds,
    );
  }

  final Set<MovieStatusFilter> statuses;
  final TagMatchMode statusMatch;
  final Set<MovieWatchStatusFilter> watchStatuses;
  final TagMatchMode watchMatch;
  final MovieSubtitleStatusFilter subtitleStatus;
  final MovieCollectionTypeFilter collectionType;
  final MovieNumberSourceFilter numberSource;
  final PlaylistSortField sortField;
  final SortDirection sortDirection;
  final Set<int> years;
  final int? releaseRecentDays;
  final int? addedRecentDays;
  final Set<PlaylistResolutionFilter> resolutions;
  final MovieInteractionFilter interaction;
  final int? actorAgeMin;
  final int? actorAgeMax;
  final List<int> excludeTagIds;
  final List<int> mediaTagIds;
  final TagMatchMode mediaTagMatch;
  final List<int> actorIds;
  final TagMatchMode actorMatch;
  final Set<PlaylistActorCountFilter> actorCounts;
  final PlaylistActorSubscriptionFilter actorSubscription;
  final List<String> makerNames;
  final List<int> seriesIds;

  /// 分辨率仅在「可播放」状态下生效，与影片库一致。
  bool get isResolutionEnabled => statuses.contains(MovieStatusFilter.playable);

  String get sortExpression =>
      '${sortField.apiValue}:${sortDirection.apiValue}';

  Map<String, dynamic> toFilterJson({
    required List<int> tagIds,
    required TagMatchMode tagMatch,
  }) {
    final includedTags = tagIds.toSet();
    final filterJson = <String, dynamic>{
      'statuses': [
        for (final value in MovieStatusFilter.values)
          if (statuses.contains(value)) value.apiValue,
      ],
      'status_match': statusMatch.apiValue,
      'watch_statuses': [
        for (final value in MovieWatchStatusFilter.values)
          if (watchStatuses.contains(value)) value.apiValue,
      ],
      'watch_match': watchMatch.apiValue,
      'subtitle_status': subtitleStatus.apiValue,
      'collection_type': collectionType.apiValue,
      'number_source': numberSource.apiValue,
      'sort': sortExpression,
      'years': releaseRecentDays != null
          ? const <int>[]
          : (years.toList()..sort()),
      if (releaseRecentDays != null) 'release_recent_days': releaseRecentDays,
      if (addedRecentDays != null) 'added_recent_days': addedRecentDays,
      'resolutions': [
        for (final value in PlaylistResolutionFilter.values)
          if (isResolutionEnabled && resolutions.contains(value))
            value.apiValue,
      ],
      'tag_ids': tagIds,
      'tag_match': tagMatch.apiValue,
      'exclude_tag_ids': [
        for (final id in excludeTagIds)
          if (!includedTags.contains(id)) id,
      ],
      'media_tag_ids': mediaTagIds,
      'media_tag_match': mediaTagMatch.apiValue,
      'actor_ids': actorIds,
      'actor_match': actorMatch.apiValue,
      'actor_counts': [
        for (final value in PlaylistActorCountFilter.values)
          if (actorCounts.contains(value)) value.apiValue,
      ],
      'actor_subscription': actorSubscription.apiValue,
      'maker_names': makerNames,
      'series_ids': seriesIds,
      if (actorAgeMin != null) 'actor_age_min': actorAgeMin,
      if (actorAgeMax != null) 'actor_age_max': actorAgeMax,
    };
    interaction.addQueryParameters(filterJson);
    return filterJson;
  }

  SmartPlaylistDraft copyWith({
    Set<MovieStatusFilter>? statuses,
    TagMatchMode? statusMatch,
    Set<MovieWatchStatusFilter>? watchStatuses,
    TagMatchMode? watchMatch,
    MovieSubtitleStatusFilter? subtitleStatus,
    MovieCollectionTypeFilter? collectionType,
    MovieNumberSourceFilter? numberSource,
    PlaylistSortField? sortField,
    SortDirection? sortDirection,
    Set<int>? years,
    Object? releaseRecentDays = _smartPlaylistDraftUnset,
    Object? addedRecentDays = _smartPlaylistDraftUnset,
    Set<PlaylistResolutionFilter>? resolutions,
    MovieInteractionFilter? interaction,
    Object? actorAgeMin = _smartPlaylistDraftUnset,
    Object? actorAgeMax = _smartPlaylistDraftUnset,
    List<int>? excludeTagIds,
    List<int>? mediaTagIds,
    TagMatchMode? mediaTagMatch,
    List<int>? actorIds,
    TagMatchMode? actorMatch,
    Set<PlaylistActorCountFilter>? actorCounts,
    PlaylistActorSubscriptionFilter? actorSubscription,
    List<String>? makerNames,
    List<int>? seriesIds,
  }) {
    return SmartPlaylistDraft(
      statuses: statuses ?? this.statuses,
      statusMatch: statusMatch ?? this.statusMatch,
      watchStatuses: watchStatuses ?? this.watchStatuses,
      watchMatch: watchMatch ?? this.watchMatch,
      subtitleStatus: subtitleStatus ?? this.subtitleStatus,
      collectionType: collectionType ?? this.collectionType,
      numberSource: numberSource ?? this.numberSource,
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
      years: years ?? this.years,
      releaseRecentDays: identical(releaseRecentDays, _smartPlaylistDraftUnset)
          ? this.releaseRecentDays
          : releaseRecentDays as int?,
      addedRecentDays: identical(addedRecentDays, _smartPlaylistDraftUnset)
          ? this.addedRecentDays
          : addedRecentDays as int?,
      resolutions: resolutions ?? this.resolutions,
      interaction: interaction ?? this.interaction,
      actorAgeMin: identical(actorAgeMin, _smartPlaylistDraftUnset)
          ? this.actorAgeMin
          : actorAgeMin as int?,
      actorAgeMax: identical(actorAgeMax, _smartPlaylistDraftUnset)
          ? this.actorAgeMax
          : actorAgeMax as int?,
      excludeTagIds: excludeTagIds ?? this.excludeTagIds,
      mediaTagIds: mediaTagIds ?? this.mediaTagIds,
      mediaTagMatch: mediaTagMatch ?? this.mediaTagMatch,
      actorIds: actorIds ?? this.actorIds,
      actorMatch: actorMatch ?? this.actorMatch,
      actorCounts: actorCounts ?? this.actorCounts,
      actorSubscription: actorSubscription ?? this.actorSubscription,
      makerNames: makerNames ?? this.makerNames,
      seriesIds: seriesIds ?? this.seriesIds,
    );
  }
}
