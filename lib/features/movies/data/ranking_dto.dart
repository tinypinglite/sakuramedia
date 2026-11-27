import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/core/format/sort_direction.dart'
    show SortDirection, SortDirectionX;

class RankingSourceDto {
  const RankingSourceDto({required this.sourceKey, required this.name});

  final String sourceKey;
  final String name;

  factory RankingSourceDto.fromJson(Map<String, dynamic> json) {
    return RankingSourceDto(
      sourceKey: json['source_key'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }
}

class RankingBoardDto {
  const RankingBoardDto({
    required this.sourceKey,
    required this.boardKey,
    required this.name,
    required this.supportedPeriods,
    required this.defaultPeriod,
  });

  final String sourceKey;
  final String boardKey;
  final String name;
  final List<String> supportedPeriods;
  final String? defaultPeriod;

  factory RankingBoardDto.fromJson(Map<String, dynamic> json) {
    final rawSupportedPeriods = json['supported_periods'];
    final supportedPeriods = rawSupportedPeriods is List
        ? rawSupportedPeriods
              .whereType<Object>()
              .map((item) => item.toString())
              .where((item) => item.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    final defaultPeriod = json['default_period'] as String?;
    return RankingBoardDto(
      sourceKey: json['source_key'] as String? ?? '',
      boardKey: json['board_key'] as String? ?? '',
      name: json['name'] as String? ?? '',
      supportedPeriods: supportedPeriods,
      defaultPeriod: defaultPeriod != null && defaultPeriod.isNotEmpty
          ? defaultPeriod
          : null,
    );
  }
}

/// 榜单周期的展示文案，按当前语言渲染。
String rankingPeriodLabel(String period, AppLocalizations l10n) {
  switch (period) {
    case 'daily':
      return l10n.rankingPeriodDaily;
    case 'weekly':
      return l10n.rankingPeriodWeekly;
    case 'monthly':
      return l10n.rankingPeriodMonthly;
    // 部分来源用固定子榜和年份作为周期。
    case 'all':
      return l10n.rankingPeriodAll;
    case 'censored':
      return l10n.rankingPeriodCensored;
    case 'uncensored':
      return l10n.rankingPeriodUncensored;
    case 'fc2':
      return 'FC2';
  }
  if (period.length == 4 && int.tryParse(period) != null) {
    return l10n.rankingPeriodYear(period);
  }
  return period;
}

enum RankingSortField { rank, heat }

extension RankingSortFieldX on RankingSortField {
  String get apiValue => switch (this) {
    RankingSortField.rank => 'rank',
    RankingSortField.heat => 'heat',
  };

  /// 排序字段的展示文案，按当前语言渲染。
  String label(AppLocalizations l10n) => switch (this) {
    RankingSortField.rank => l10n.rankingSortFieldRank,
    RankingSortField.heat => l10n.sharedInteractionHeat,
  };
}

class RankedMovieListItemDto
    implements SubscriptionMovieListItem<RankedMovieListItemDto> {
  const RankedMovieListItemDto({
    required this.rank,
    this.maxMediaWidth = 0,
    required this.movieNumber,
    required this.title,
    required this.coverImage,
    this.thinCoverImage,
    required this.releaseDate,
    required this.durationMinutes,
    required this.heat,
    required this.isSubscribed,
    this.isBlacklisted = false,
    required this.canPlay,
  });

  final int rank;
  final int maxMediaWidth;
  @override
  final String movieNumber;
  final String title;
  final MovieImageDto? coverImage;
  final MovieImageDto? thinCoverImage;
  final DateTime? releaseDate;
  final int durationMinutes;
  final int heat;
  @override
  final bool isSubscribed;
  final bool isBlacklisted;
  final bool canPlay;

  RankedMovieListItemDto copyWith({
    int? rank,
    String? movieNumber,
    String? title,
    MovieImageDto? coverImage,
    MovieImageDto? thinCoverImage,
    DateTime? releaseDate,
    int? durationMinutes,
    int? heat,
    bool? isSubscribed,
    bool? isBlacklisted,
    bool? canPlay,
  }) {
    return RankedMovieListItemDto(
      rank: rank ?? this.rank,
      maxMediaWidth: maxMediaWidth,
      movieNumber: movieNumber ?? this.movieNumber,
      title: title ?? this.title,
      coverImage: coverImage ?? this.coverImage,
      thinCoverImage: thinCoverImage ?? this.thinCoverImage,
      releaseDate: releaseDate ?? this.releaseDate,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      heat: heat ?? this.heat,
      isSubscribed: isSubscribed ?? this.isSubscribed,
      isBlacklisted: isBlacklisted ?? this.isBlacklisted,
      canPlay: canPlay ?? this.canPlay,
    );
  }

  @override
  RankedMovieListItemDto copyWithSubscriptionStatus(bool isSubscribed) =>
      copyWith(
        isSubscribed: isSubscribed,
        isBlacklisted: isSubscribed ? false : null,
      );

  MovieListItemDto toMovieListItem() {
    return MovieListItemDto(
      movieNumber: movieNumber,
      title: title,
      coverImage: coverImage,
      thinCoverImage: thinCoverImage,
      releaseDate: releaseDate,
      durationMinutes: durationMinutes,
      heat: heat,
      isSubscribed: isSubscribed,
      isBlacklisted: isBlacklisted,
      canPlay: canPlay,
      maxMediaWidth: maxMediaWidth,
    );
  }

  factory RankedMovieListItemDto.fromJson(Map<String, dynamic> json) {
    final movie = MovieListItemDto.fromJson(json);
    return RankedMovieListItemDto(
      rank: json['rank'] as int? ?? 0,
      maxMediaWidth: movie.maxMediaWidth,
      movieNumber: movie.movieNumber,
      title: movie.title,
      coverImage: movie.coverImage,
      thinCoverImage: movie.thinCoverImage,
      releaseDate: movie.releaseDate,
      durationMinutes: movie.durationMinutes,
      heat: movie.heat,
      isSubscribed: movie.isSubscribed,
      isBlacklisted: movie.isBlacklisted,
      canPlay: movie.canPlay,
    );
  }
}
