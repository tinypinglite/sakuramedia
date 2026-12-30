import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 影片摘要分页列表的来源与实例边界。
enum MovieSummarySource {
  latest,
  movies,
  tags,
  subscribedActorsLatest,
  recentlySubscribed,
  blacklisted,
  actor,
  playlist,
  series,
  maker,
  director,
  rated,
  library,
}

@immutable
class MovieSummaryScope {
  const MovieSummaryScope._({
    required this.source,
    required this.pageSize,
    this.initialLoadErrorTextOverride,
    this.resourceId,
    this.instanceKey,
    this.filterText,
    this.initialTagIds = const <int>[],
    this.initialTagMatch = TagMatchMode.or,
    this.initialMovieFilter,
    this.initialPlaylistFilter,
  });

  const MovieSummaryScope.latest({int pageSize = 24})
    : this._(source: MovieSummarySource.latest, pageSize: pageSize);

  const MovieSummaryScope.movies({String? instanceKey, int pageSize = 24})
    : this._(
        source: MovieSummarySource.movies,
        instanceKey: instanceKey,
        pageSize: pageSize,
      );

  const MovieSummaryScope.subscribedActorsLatest({
    int pageSize = 24,
    String? initialLoadErrorTextOverride,
  }) : this._(
         source: MovieSummarySource.subscribedActorsLatest,
         pageSize: pageSize,
         initialLoadErrorTextOverride: initialLoadErrorTextOverride,
       );

  const MovieSummaryScope.recentlySubscribed({int pageSize = 24})
    : this._(source: MovieSummarySource.recentlySubscribed, pageSize: pageSize);

  const MovieSummaryScope.blacklisted({int pageSize = 24})
    : this._(source: MovieSummarySource.blacklisted, pageSize: pageSize);

  const MovieSummaryScope.tags({
    required String instanceKey,
    int pageSize = 24,
    List<int> initialTagIds = const <int>[],
    TagMatchMode initialTagMatch = TagMatchMode.or,
  }) : this._(
         source: MovieSummarySource.tags,
         instanceKey: instanceKey,
         pageSize: pageSize,
         initialTagIds: initialTagIds,
         initialTagMatch: initialTagMatch,
       );

  const MovieSummaryScope.actor({required int actorId, int pageSize = 24})
    : this._(
        source: MovieSummarySource.actor,
        resourceId: actorId,
        pageSize: pageSize,
      );

  const MovieSummaryScope.playlist({
    required int playlistId,
    int pageSize = 24,
    MovieFilterState? initialMovieFilter,
    PlaylistFilterState? initialPlaylistFilter,
    List<int> initialTagIds = const <int>[],
    TagMatchMode initialTagMatch = TagMatchMode.or,
  }) : this._(
         source: MovieSummarySource.playlist,
         resourceId: playlistId,
         pageSize: pageSize,
         initialMovieFilter: initialMovieFilter,
         initialPlaylistFilter: initialPlaylistFilter,
         initialTagIds: initialTagIds,
         initialTagMatch: initialTagMatch,
       );

  const MovieSummaryScope.series({required int seriesId, int pageSize = 24})
    : this._(
        source: MovieSummarySource.series,
        resourceId: seriesId,
        pageSize: pageSize,
      );

  const MovieSummaryScope.maker({required String makerName, int pageSize = 24})
    : this._(
        source: MovieSummarySource.maker,
        filterText: makerName,
        pageSize: pageSize,
      );

  const MovieSummaryScope.director({
    required String directorName,
    int pageSize = 24,
  }) : this._(
         source: MovieSummarySource.director,
         filterText: directorName,
         pageSize: pageSize,
       );

  const MovieSummaryScope.rated({int pageSize = 24})
    : this._(
        source: MovieSummarySource.rated,
        pageSize: pageSize,
        initialMovieFilter: const MovieFilterState(
          collectionType: MovieCollectionTypeFilter.all,
          sortField: MovieSortField.myScore,
        ),
      );

  static const MovieSummaryScope ratedList = MovieSummaryScope.rated();

  const MovieSummaryScope.library({required int libraryId, int pageSize = 24})
    : this._(
        source: MovieSummarySource.library,
        resourceId: libraryId,
        pageSize: pageSize,
      );

  final MovieSummarySource source;
  final int? resourceId;
  final String? instanceKey;
  final String? filterText;
  final int pageSize;
  final String? initialLoadErrorTextOverride;
  final List<int> initialTagIds;
  final TagMatchMode initialTagMatch;
  final MovieFilterState? initialMovieFilter;
  final PlaylistFilterState? initialPlaylistFilter;

  @override
  bool operator ==(Object other) {
    return other is MovieSummaryScope &&
        other.source == source &&
        other.resourceId == resourceId &&
        other.instanceKey == instanceKey &&
        other.filterText == filterText &&
        other.pageSize == pageSize &&
        other.initialLoadErrorTextOverride == initialLoadErrorTextOverride &&
        listEquals(other.initialTagIds, initialTagIds) &&
        other.initialTagMatch == initialTagMatch &&
        (other.initialMovieFilter == null) == (initialMovieFilter == null) &&
        (other.initialMovieFilter == null ||
            other.initialMovieFilter!.matches(initialMovieFilter!)) &&
        (other.initialPlaylistFilter == null) ==
            (initialPlaylistFilter == null) &&
        (other.initialPlaylistFilter == null ||
            other.initialPlaylistFilter!.matches(initialPlaylistFilter!));
  }

  @override
  int get hashCode => Object.hash(
    source,
    resourceId,
    instanceKey,
    filterText,
    pageSize,
    initialLoadErrorTextOverride,
    Object.hashAll(initialTagIds),
    initialTagMatch,
    initialMovieFilter?.sortExpression,
    initialMovieFilter?.watchStatus,
    initialMovieFilter?.subtitleStatus,
    initialPlaylistFilter?.hashCode,
  );
}

extension MovieSummaryScopeX on MovieSummaryScope {
  String errorText(AppLocalizations l10n) {
    final override = initialLoadErrorTextOverride;
    if (override != null) {
      return override;
    }
    return switch (source) {
      MovieSummarySource.latest => l10n.errorLatestMovieListLoadFailed,
      MovieSummarySource.movies ||
      MovieSummarySource.actor ||
      MovieSummarySource.playlist ||
      MovieSummarySource.library => l10n.errorMovieListLoadFailed,
      MovieSummarySource.tags => l10n.errorTagMovieListLoadFailed,
      MovieSummarySource.subscribedActorsLatest =>
        l10n.errorFollowedMovieListLoadFailed,
      MovieSummarySource.recentlySubscribed =>
        l10n.errorRecentlySubscribedMovieListLoadFailed,
      MovieSummarySource.blacklisted =>
        l10n.errorBlacklistedMovieListLoadFailed,
      MovieSummarySource.series => l10n.errorSeriesMovieListLoadFailed,
      MovieSummarySource.maker => l10n.errorMakerMovieListLoadFailed,
      MovieSummarySource.director => l10n.errorDirectorMovieListLoadFailed,
      MovieSummarySource.rated => l10n.errorMyRatingMovieListLoadFailed,
    };
  }
}

/// 影片摘要列表的筛选值。两类筛选共用同一个值对象，以便同一 family 既可服务
/// `/movies`，也可服务播放列表端点，而不把筛选状态留在页面 State 里。
@immutable
class MovieSummaryFilter {
  const MovieSummaryFilter({
    this.movie = MovieFilterState.initial,
    this.playlist = PlaylistFilterState.initial,
    this.tagIds = const <int>[],
    this.tagMatch = TagMatchMode.or,
  });

  static const MovieSummaryFilter initial = MovieSummaryFilter();

  final MovieFilterState movie;
  final PlaylistFilterState playlist;
  final List<int> tagIds;
  final TagMatchMode tagMatch;

  MovieSummaryFilter copyWith({
    MovieFilterState? movie,
    PlaylistFilterState? playlist,
    List<int>? tagIds,
    TagMatchMode? tagMatch,
  }) {
    return MovieSummaryFilter(
      movie: movie ?? this.movie,
      playlist: playlist ?? this.playlist,
      tagIds: tagIds ?? this.tagIds,
      tagMatch: tagMatch ?? this.tagMatch,
    );
  }

  MovieSummaryFilter withoutStatsFeatures() => copyWith(
    movie: movie.withoutStatsFeatures(),
    playlist: playlist.withoutStatsFeatures(),
  );

  @override
  bool operator ==(Object other) {
    return other is MovieSummaryFilter &&
        movie.matches(other.movie) &&
        playlist.matches(other.playlist) &&
        listEquals(tagIds, other.tagIds) &&
        tagMatch == other.tagMatch;
  }

  @override
  int get hashCode => Object.hash(
    movie.status,
    movie.watchStatus,
    movie.subtitleStatus,
    movie.collectionType,
    movie.numberSource,
    movie.sortField,
    movie.sortDirection,
    movie.dimensionSortId,
    Object.hashAllUnordered(movie.years),
    movie.resolution,
    Object.hashAll(movie.mediaTagIds),
    movie.mediaTagMatch,
    playlist.hashCode,
    Object.hashAll(tagIds),
    tagMatch,
  );
}
