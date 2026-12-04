import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

MovieInteractionFilter _range(
  MovieInteractionMetric metric, {
  num? min,
  num? max,
}) {
  return MovieInteractionFilter.initial.withRange(metric, min: min, max: max);
}

void main() {
  final zh = AppLocalizationsZh();

  group('滑块极值 → 不限映射', () {
    test('互动数下限 0 与上限到顶映射为 null，中间值透传', () {
      const maxValue = 10839.0;
      expect(MovieInteractionMetric.heat.minFromSlider(0), isNull);
      expect(MovieInteractionMetric.heat.minFromSlider(1000), 1000);
      expect(
        MovieInteractionMetric.heat.maxFromSlider(maxValue, maxValue),
        isNull,
      );
      expect(
        MovieInteractionMetric.heat.maxFromSlider(maxValue - 1, maxValue),
        10838,
      );
    });

    test('出演年龄下限 18 与上限 50 映射为 null，中间值透传', () {
      expect(movieActorAgeMinFromSlider(movieFilterActorAgeSliderMin), isNull);
      expect(movieActorAgeMinFromSlider(25), 25);
      expect(movieActorAgeMaxFromSlider(movieFilterActorAgeSliderMax), isNull);
      expect(movieActorAgeMaxFromSlider(49), 49);
    });

    test('视觉吸引力分下限 0 与上限 100 映射为 null，范围文案与筛选/排序联动正常', () {
      expect(movieAppealMinFromSlider(0), isNull);
      expect(movieAppealMinFromSlider(75), 75.0);
      expect(movieAppealMaxFromSlider(100), isNull);
      expect(movieAppealMaxFromSlider(92), 92.0);
      expect(movieAppealRangeLabel(null, null, zh), '不限');
      expect(movieAppealRangeLabel(75, null, zh), '≥ 75');
      expect(movieAppealRangeLabel(null, 60, zh), '≤ 60');
      expect(movieAppealRangeLabel(75, 92.5, zh), '75 ~ 92.5');

      const coverFiltered = MovieFilterState(
        coverAppealMin: 80,
        sortField: MovieSortField.coverAppealScore,
      );
      expect(coverFiltered.hasActiveFilters, isTrue);
      expect(coverFiltered.triggerLabel(zh), '封面 ≥ 80');
      expect(coverFiltered.sortExpression, 'cover_appeal_score:desc');

      const coverRangeFiltered = MovieFilterState(
        coverAppealMin: 70,
        coverAppealMax: 95,
        sortField: MovieSortField.coverAppealScore,
        sortDirection: SortDirection.asc,
      );
      expect(coverRangeFiltered.hasActiveFilters, isTrue);
      expect(coverRangeFiltered.triggerLabel(zh), '封面 70 ~ 95');
      expect(coverRangeFiltered.sortExpression, 'cover_appeal_score:asc');

      final reset = coverRangeFiltered.resetFilters();
      expect(reset.hasActiveFilters, isFalse);
      expect(reset.sortField, MovieSortField.coverAppealScore);
      expect(reset.sortDirection, SortDirection.asc);
    });
  });

  group('movieFilterYearsLabel', () {
    test('空集返回空串；1 个直出，2 个相连，3 个及以上折叠为最新年份加总数', () {
      expect(movieFilterYearsLabel(const <int>{}, zh), '');

      final single = movieFilterYearsLabel(<int>{2024}, zh);
      final pair = movieFilterYearsLabel(<int>{2023, 2024}, zh);
      final folded = movieFilterYearsLabel(<int>{2022, 2024, 2023}, zh);

      expect(single, '2024');
      expect(pair, contains('2023'));
      expect(pair, contains('2024'));
      expect(folded, '2024 等 3 个年份');
    });
  });

  group('triggerLabel 优先级与筛选重置', () {
    test('优先级：年份 > 互动数 > 出演年龄 > 状态，附带文件标签计数', () {
      final ageOnly = const MovieFilterState(actorAgeMax: 25);
      final ageAndHeat = ageOnly.copyWith(
        interaction: _range(MovieInteractionMetric.heat, min: 1000),
      );
      final allThree = ageAndHeat.copyWith(years: <int>{2024});
      final withMediaTags = const MovieFilterState(
        mediaTagIds: <int>[3, 8],
        mediaTagMatch: TagMatchMode.and,
      );

      expect(ageOnly.triggerLabel(zh), '≤ 25 岁');
      expect(ageAndHeat.triggerLabel(zh), '热度 ≥ 1000');
      expect(allThree.triggerLabel(zh), '2024');
      expect(withMediaTags.triggerLabel(zh), '全部 · 文件标签 2');
    });

    test('hasActiveFilters 不含排序；resetFilters 清空筛选但保留排序', () {
      const sorted = MovieFilterState(
        sortField: MovieSortField.heat,
        sortDirection: SortDirection.asc,
      );
      expect(sorted.hasActiveFilters, isFalse);

      final filtered = sorted.copyWith(
        status: MovieStatusFilter.subscribed,
        mediaTagIds: const <int>[3, 8],
        mediaTagMatch: TagMatchMode.and,
      );
      final reset = filtered.resetFilters();

      expect(reset.hasActiveFilters, isFalse);
      expect(reset.mediaTagIds, isEmpty);
      expect(reset.mediaTagMatch, TagMatchMode.or);
      expect(reset.sortField, MovieSortField.heat);
      expect(reset.sortDirection, SortDirection.asc);
    });
  });

  group('dimensionSortId 排序覆盖', () {
    test('维度排序覆盖普通排序字段，清空后回落原字段', () {
      const base = MovieFilterState(sortField: MovieSortField.myScore);
      expect(base.sortExpression, 'my_score:desc');

      final byDimension = base.copyWith(
        dimensionSortId: 7,
        sortDirection: SortDirection.asc,
      );
      expect(byDimension.sortExpression, 'dimension_7:asc');
      expect(
        byDimension.copyWith(dimensionSortId: null).sortExpression,
        'my_score:asc',
      );
    });
  });

  group('withoutStatsFeatures', () {
    test('清空热度范围并把热度排序回退到默认排序，非热度排序原样返回', () {
      final heatFilter = MovieFilterState.initial.copyWith(
        sortField: MovieSortField.heat,
        interaction: _range(MovieInteractionMetric.heat, min: 1000),
      );
      final sanitized = heatFilter.withoutStatsFeatures();
      expect(sanitized.sortField, MovieSortField.releaseDate);
      expect(sanitized.interaction.isDefault, isTrue);

      const nonHeatFilter = MovieFilterState(sortField: MovieSortField.myScore);
      expect(nonHeatFilter.withoutStatsFeatures(), same(nonHeatFilter));
    });
  });
}
