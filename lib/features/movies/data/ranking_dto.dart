import 'package:sakuramedia/core/json/json_parse.dart';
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
              .toList()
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

/// 排行榜条目：保留名次 [rank]，影片卡片字段直接复用 [MovieListItemDto]。
class RankedMovieListItemDto
    implements SubscriptionMovieListItem<RankedMovieListItemDto> {
  const RankedMovieListItemDto({required this.rank, required this.movie});

  final int rank;
  final MovieListItemDto movie;

  @override
  String get movieNumber => movie.movieNumber;

  @override
  bool get isSubscribed => movie.isSubscribed;

  RankedMovieListItemDto copyWith({int? rank, MovieListItemDto? movie}) {
    return RankedMovieListItemDto(
      rank: rank ?? this.rank,
      movie: movie ?? this.movie,
    );
  }

  @override
  RankedMovieListItemDto copyWithSubscriptionStatus(bool isSubscribed) =>
      copyWith(movie: movie.copyWithSubscriptionStatus(isSubscribed));

  factory RankedMovieListItemDto.fromJson(Map<String, dynamic> json) {
    return RankedMovieListItemDto(
      rank: asInt(json['rank']),
      movie: MovieListItemDto.fromJson(json),
    );
  }
}
