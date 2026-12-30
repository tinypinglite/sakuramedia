import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/core/format/sort_direction.dart'
    show SortDirection, SortDirectionX;
export 'package:sakuramedia/features/movies/data/movie_filter_state.dart'
    show
        MovieStatusFilter,
        MovieStatusFilterX,
        MovieSubtitleStatusFilter,
        MovieSubtitleStatusFilterX,
        MovieWatchStatusFilter,
        MovieWatchStatusFilterX,
        TagMatchMode,
        TagMatchModeX;
export 'package:sakuramedia/features/playlists/data/playlist_dto.dart'
    show
        PlaylistActorCountFilter,
        PlaylistActorCountFilterX,
        PlaylistActorSubscriptionFilter,
        PlaylistActorSubscriptionFilterX,
        PlaylistResolutionFilter,
        PlaylistResolutionFilterX;

extension PlaylistActorCountFilterLabelX on PlaylistActorCountFilter {
  String labelWith(AppLocalizations l10n) => switch (this) {
    PlaylistActorCountFilter.one => l10n.smartPlaylistActorCountOne,
    PlaylistActorCountFilter.two => l10n.smartPlaylistActorCountTwo,
    PlaylistActorCountFilter.three => l10n.smartPlaylistActorCountThree,
    PlaylistActorCountFilter.fourPlus => l10n.smartPlaylistActorCountFourPlus,
  };
}

extension PlaylistActorSubscriptionFilterLabelX
    on PlaylistActorSubscriptionFilter {
  String labelWith(AppLocalizations l10n) => switch (this) {
    PlaylistActorSubscriptionFilter.all => l10n.sharedInteractionUnlimited,
    PlaylistActorSubscriptionFilter.subscribed => l10n.movieWidgetSubscribed,
    PlaylistActorSubscriptionFilter.unsubscribed =>
      l10n.actorSubscriptionStatusUnsubscribed,
  };
}

/// 播放列表影片排序字段。普通列表与智能列表共用同一套。
enum PlaylistSortField {
  heat,
  bitrate,
  addedAt,
  releaseDate,
  subscribedAt,
  myScore,
}

List<PlaylistSortField> visiblePlaylistSortFields({
  required bool statsEnabled,
}) => [
  for (final field in PlaylistSortField.values)
    if (statsEnabled || field != PlaylistSortField.heat) field,
];

PlaylistSortField visiblePlaylistSortField(
  PlaylistSortField field, {
  required bool statsEnabled,
}) => !statsEnabled && field == PlaylistSortField.heat
    ? PlaylistSortField.releaseDate
    : field;

extension PlaylistSortFieldX on PlaylistSortField {
  String get apiValue => switch (this) {
    PlaylistSortField.heat => 'heat',
    PlaylistSortField.bitrate => 'bitrate',
    PlaylistSortField.addedAt => 'added_at',
    PlaylistSortField.releaseDate => 'release_date',
    PlaylistSortField.subscribedAt => 'subscribed_at',
    PlaylistSortField.myScore => 'my_score',
  };

  String label(AppLocalizations l10n) => switch (this) {
    PlaylistSortField.heat => l10n.playlistSortHeat,
    PlaylistSortField.bitrate => l10n.playlistSortBitrate,
    PlaylistSortField.addedAt => l10n.playlistSortAddedAt,
    PlaylistSortField.releaseDate => l10n.playlistSortReleaseDate,
    PlaylistSortField.subscribedAt => l10n.subscriptionSortFieldSubscribedAt,
    PlaylistSortField.myScore => l10n.movieSortMyScore,
  };
}

({PlaylistSortField field, SortDirection direction})? playlistSortFromApi(
  String? sort,
) {
  final normalized = sort?.trim() ?? '';
  if (normalized.isEmpty) return null;
  final parts = normalized.split(':');
  final field = PlaylistSortField.values
      .where((value) => value.apiValue == parts.first.trim())
      .firstOrNull;
  if (field == null) return null;
  final direction = parts.length > 1 && parts[1].trim().toLowerCase() == 'asc'
      ? SortDirection.asc
      : SortDirection.desc;
  return (field: field, direction: direction);
}

String? playlistSortLabel(String? sort, AppLocalizations l10n) {
  final parsed = playlistSortFromApi(sort);
  if (parsed == null) return null;
  return '${parsed.field.label(l10n)} ${parsed.direction.symbol}';
}

/// 智能列表保存条件的单行摘要文案。
String smartPlaylistFilterSummary(
  SmartPlaylistFilterDto filter,
  AppLocalizations l10n,
) {
  final statusLabels = [
    for (final raw in filter.statuses)
      if (MovieStatusFilterX.fromApiValue(raw) case final v
          when v != MovieStatusFilter.all)
        v.labelWith(l10n),
  ];
  final watchLabels = [
    for (final raw in filter.watchStatuses)
      if (MovieWatchStatusFilterX.fromApiValue(raw) case final v
          when v != MovieWatchStatusFilter.all)
        v.labelWith(l10n),
  ];
  final resolutionLabels = [
    for (final raw in filter.resolutions)
      if (PlaylistResolutionFilterX.fromApiValue(raw) case final v?) v.label,
  ];
  final collectionType = MovieCollectionTypeFilterX.fromApiValue(
    filter.collectionType,
  );
  final subtitleStatus = MovieSubtitleStatusFilterX.fromApiValue(
    filter.subtitleStatus,
  );
  final numberSource = MovieNumberSourceFilterX.fromApiValue(
    filter.numberSource,
  );
  final actorCountLabels = [
    for (final raw in filter.actorCounts)
      if (PlaylistActorCountFilterX.fromApiValue(raw) case final v?)
        v.labelWith(l10n),
  ];
  final actorSubscription = PlaylistActorSubscriptionFilterX.fromApiValue(
    filter.actorSubscription,
  );

  final parts = [
    if (statusLabels.isNotEmpty)
      summarizePlaylistLabels(statusLabels, l10n, maxVisible: 1),
    if (watchLabels.isNotEmpty)
      summarizePlaylistLabels(watchLabels, l10n, maxVisible: 1),
    if (subtitleStatus != MovieSubtitleStatusFilter.all)
      subtitleStatus.labelWith(l10n),
    if (filter.releaseRecentDays != null)
      l10n.smartPlaylistRecentReleaseSummary(filter.releaseRecentDays!)
    else if (filter.years.isNotEmpty)
      movieFilterYearsLabel(filter.years.toSet(), l10n),
    if (filter.addedRecentDays != null)
      l10n.smartPlaylistRecentAddedSummary(filter.addedRecentDays!),
    if (resolutionLabels.isNotEmpty)
      summarizePlaylistLabels(resolutionLabels, l10n, maxVisible: 1),
    if (filter.tagIds.isNotEmpty)
      l10n.moviePageTagFilterCount(filter.tagIds.length),
    if (filter.excludeTagIds.isNotEmpty)
      l10n.smartPlaylistExcludeTagCount(filter.excludeTagIds.length),
    if (filter.mediaTagIds.isNotEmpty)
      l10n.moviePageMediaTagCount(filter.mediaTagIds.length),
    if (filter.actorIds.isNotEmpty)
      l10n.playlistSavedActorCount(filter.actorIds.length),
    if (actorCountLabels.isNotEmpty)
      summarizePlaylistLabels(actorCountLabels, l10n, maxVisible: 2),
    if (actorSubscription == PlaylistActorSubscriptionFilter.subscribed)
      l10n.smartPlaylistActorSubscriptionSubscribedSummary
    else if (actorSubscription == PlaylistActorSubscriptionFilter.unsubscribed)
      l10n.smartPlaylistActorSubscriptionUnsubscribedSummary,
    if (filter.makerNames.length == 1)
      filter.makerNames.first
    else if (filter.makerNames.length > 1)
      l10n.smartPlaylistMakerCount(filter.makerNames.length),
    if (filter.seriesIds.isNotEmpty)
      l10n.smartPlaylistSeriesCount(filter.seriesIds.length),
    if (filter.actorAgeMin != null || filter.actorAgeMax != null)
      movieActorAgeRangeLabel(filter.actorAgeMin, filter.actorAgeMax, l10n),
    if (filter.heatMin != null || filter.heatMax != null)
      '${l10n.sharedInteractionHeat} '
          '${movieInteractionRangeLabel(MovieInteractionMetric.heat, filter.heatMin, filter.heatMax, l10n)}',
    if (collectionType != MovieCollectionTypeFilter.all)
      collectionType.labelWith(l10n),
    if (numberSource != MovieNumberSourceFilter.all)
      numberSource.labelWith(l10n),
  ];
  return parts.isEmpty ? l10n.playlistFilterAll : parts.join(' · ');
}

const Object _playlistFilterUnset = Object();

/// 播放列表详情页的临时筛选。
@immutable
class PlaylistFilterState {
  const PlaylistFilterState({
    this.sortField,
    this.sortDirection = SortDirection.desc,
    this.statuses = const <MovieStatusFilter>{},
    this.statusMatch = TagMatchMode.or,
    this.watchStatuses = const <MovieWatchStatusFilter>{},
    this.watchMatch = TagMatchMode.or,
    this.subtitleStatus = MovieSubtitleStatusFilter.all,
    this.years = const <int>{},
    this.resolutions = const <PlaylistResolutionFilter>{},
    this.mediaTagIds = const <int>[],
    this.mediaTagMatch = TagMatchMode.or,
  });

  factory PlaylistFilterState.fromSmartFilter(SmartPlaylistFilterDto? filter) {
    if (filter == null) return PlaylistFilterState.initial;
    return PlaylistFilterState(
      statuses: {
        for (final raw in filter.statuses)
          if (MovieStatusFilterX.fromApiValue(raw) case final v
              when v != MovieStatusFilter.all)
            v,
      },
      statusMatch: TagMatchModeX.fromApiValue(filter.statusMatch),
      watchStatuses: {
        for (final raw in filter.watchStatuses)
          if (MovieWatchStatusFilterX.fromApiValue(raw) case final v
              when v != MovieWatchStatusFilter.all)
            v,
      },
      watchMatch: TagMatchModeX.fromApiValue(filter.watchMatch),
      subtitleStatus: MovieSubtitleStatusFilterX.fromApiValue(
        filter.subtitleStatus,
      ),
      years: filter.years.toSet(),
      resolutions: {
        for (final raw in filter.resolutions)
          ?PlaylistResolutionFilterX.fromApiValue(raw),
      },
      mediaTagIds: List.of(filter.mediaTagIds),
      mediaTagMatch: TagMatchModeX.fromApiValue(filter.mediaTagMatch),
    );
  }

  final PlaylistSortField? sortField;
  final SortDirection sortDirection;
  final Set<MovieStatusFilter> statuses;
  final TagMatchMode statusMatch;
  final Set<MovieWatchStatusFilter> watchStatuses;
  final TagMatchMode watchMatch;
  final MovieSubtitleStatusFilter subtitleStatus;
  final Set<int> years;
  final Set<PlaylistResolutionFilter> resolutions;
  final List<int> mediaTagIds;
  final TagMatchMode mediaTagMatch;

  static const PlaylistFilterState initial = PlaylistFilterState();

  /// 是否存在生效的筛选条件（不含排序）。
  bool get hasActiveFilters =>
      statuses.isNotEmpty ||
      watchStatuses.isNotEmpty ||
      subtitleStatus != MovieSubtitleStatusFilter.all ||
      years.isNotEmpty ||
      resolutions.isNotEmpty ||
      mediaTagIds.isNotEmpty;

  String? get sortExpression => sortField == null
      ? null
      : '${sortField!.apiValue}:${sortDirection.apiValue}';

  PlaylistFilterState withoutStatsFeatures() =>
      sortField == PlaylistSortField.heat ? copyWith(sortField: null) : this;

  String triggerLabel(AppLocalizations l10n) {
    if (!hasActiveFilters) return l10n.playlistFilterAll;
    final parts = [
      if (watchStatuses.isNotEmpty)
        summarizePlaylistLabels([
          for (final v in watchStatuses) v.labelWith(l10n),
        ], l10n),
      if (statuses.isNotEmpty)
        summarizePlaylistLabels([
          for (final v in statuses) v.labelWith(l10n),
        ], l10n),
      if (subtitleStatus != MovieSubtitleStatusFilter.all)
        subtitleStatus.labelWith(l10n),
      if (years.isNotEmpty) movieFilterYearsLabel(years, l10n),
      if (resolutions.isNotEmpty)
        summarizePlaylistLabels([for (final v in resolutions) v.label], l10n),
      if (mediaTagIds.isNotEmpty)
        l10n.moviePageMediaTagCount(mediaTagIds.length),
    ];
    return summarizePlaylistLabels(parts, l10n);
  }

  /// 重置筛选条件但保留当前排序。
  PlaylistFilterState resetFilters() => PlaylistFilterState.initial.copyWith(
    sortField: sortField,
    sortDirection: sortDirection,
  );

  bool matches(PlaylistFilterState other) =>
      matchesFilters(other) &&
      sortField == other.sortField &&
      sortDirection == other.sortDirection;

  bool matchesFilters(PlaylistFilterState other) =>
      setEquals(statuses, other.statuses) &&
      statusMatch == other.statusMatch &&
      setEquals(watchStatuses, other.watchStatuses) &&
      watchMatch == other.watchMatch &&
      subtitleStatus == other.subtitleStatus &&
      setEquals(years, other.years) &&
      setEquals(resolutions, other.resolutions) &&
      listEquals(mediaTagIds, other.mediaTagIds) &&
      mediaTagMatch == other.mediaTagMatch;

  PlaylistFilterState copyWith({
    Object? sortField = _playlistFilterUnset,
    SortDirection? sortDirection,
    Set<MovieStatusFilter>? statuses,
    TagMatchMode? statusMatch,
    Set<MovieWatchStatusFilter>? watchStatuses,
    TagMatchMode? watchMatch,
    MovieSubtitleStatusFilter? subtitleStatus,
    Set<int>? years,
    Set<PlaylistResolutionFilter>? resolutions,
    List<int>? mediaTagIds,
    TagMatchMode? mediaTagMatch,
  }) {
    return PlaylistFilterState(
      sortField: identical(sortField, _playlistFilterUnset)
          ? this.sortField
          : sortField as PlaylistSortField?,
      sortDirection: sortDirection ?? this.sortDirection,
      statuses: statuses ?? this.statuses,
      statusMatch: statusMatch ?? this.statusMatch,
      watchStatuses: watchStatuses ?? this.watchStatuses,
      watchMatch: watchMatch ?? this.watchMatch,
      subtitleStatus: subtitleStatus ?? this.subtitleStatus,
      years: years ?? this.years,
      resolutions: resolutions ?? this.resolutions,
      mediaTagIds: mediaTagIds ?? this.mediaTagIds,
      mediaTagMatch: mediaTagMatch ?? this.mediaTagMatch,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlaylistFilterState && matches(other);

  @override
  int get hashCode => Object.hash(
    sortField,
    sortDirection,
    Object.hashAllUnordered(statuses),
    statusMatch,
    Object.hashAllUnordered(watchStatuses),
    watchMatch,
    subtitleStatus,
    Object.hashAllUnordered(years),
    Object.hashAllUnordered(resolutions),
    Object.hashAll(mediaTagIds),
    mediaTagMatch,
  );
}

String summarizePlaylistLabels(
  List<String> labels,
  AppLocalizations l10n, {
  int maxVisible = 2,
}) {
  if (labels.isEmpty) return l10n.playlistFilterAll;
  if (labels.length <= maxVisible) return labels.join(' · ');
  return l10n.playlistFilterSummary(
    labels.take(maxVisible).join(' · '),
    labels.length - maxVisible,
  );
}
