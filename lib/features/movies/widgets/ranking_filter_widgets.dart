import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/features/movies/providers/ranking_summary_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/data/movie_interaction_filter.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 排行榜加载态占位数据：真实 DTO + [BoneMock] 文案，
/// 供 `AppSkeletonizer` 渲染与真实卡片同形的静态骨架。
List<RankedMovieListItemDto> rankedMoviePlaceholders({int count = 8}) {
  return List<RankedMovieListItemDto>.generate(
    count,
    (index) => RankedMovieListItemDto(
      rank: index + 1,
      movieNumber: 'ABC-${(index + 1).toString().padLeft(3, '0')}',
      title: BoneMock.words(3),
      coverImage: null,
      releaseDate: null,
      durationMinutes: 120,
      heat: 0,
      isSubscribed: false,
      canPlay: false,
    ),
    growable: false,
  );
}

/// 切换来源、榜单列表还在飞时的占位项，供筛选面板的榜单分节渲染骨架。
List<RankingBoardDto> rankingBoardPlaceholders({int count = 3}) {
  return List<RankingBoardDto>.generate(
    count,
    (index) => RankingBoardDto(
      sourceKey: 'placeholder-source',
      boardKey: 'placeholder-board-$index',
      name: BoneMock.words(index.isEven ? 1 : 2),
      supportedPeriods: const <String>[],
      defaultPeriod: null,
    ),
    growable: false,
  );
}

/// 榜单周期占位：真实周期标签长度相近，骨架宽度不跳。
List<String> rankingPeriodPlaceholders() {
  return const <String>['daily', 'weekly', 'monthly'];
}

/// 榜单筛选的四个动作。桌面浮层和移动抽屉共用同一组入口，避免各自
/// 直接读 provider 后再补一遍相同的同值守卫。
typedef RankingsFilterActions = ({
  ValueChanged<RankingSourceDto> selectSource,
  ValueChanged<RankingBoardDto> selectBoard,
  ValueChanged<String> selectPeriod,
  ValueChanged<MovieInteractionFilter> selectInteraction,
});

/// 榜单筛选面板，桌面浮层和移动抽屉共用。
class RankingsFilterPanel extends ConsumerWidget {
  const RankingsFilterPanel({
    super.key,
    required this.filters,
    required this.actions,
  });

  final RankingFilterState filters;
  final RankingsFilterActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final isBoardLoading = filters.isLoading;
    final boardOptions = isBoardLoading
        ? rankingBoardPlaceholders()
        : filters.boards;
    final periodOptions = isBoardLoading
        ? rankingPeriodPlaceholders()
        : filters.selectedBoard?.supportedPeriods ?? const <String>[];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterOptionSection<RankingSourceDto>(
          title: l10n.rankingFilterSource,
          options: filters.sources,
          selectedValue: filters.selectedSource,
          labelBuilder: (value) => value.name,
          onSelected: actions.selectSource,
        ),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<RankingBoardDto>(
          title: l10n.rankingFilterBoard,
          options: boardOptions,
          selectedValue: filters.selectedBoard,
          isLoading: isBoardLoading,
          labelBuilder: (value) => value.name,
          onSelected: actions.selectBoard,
        ),
        SizedBox(height: context.appSpacing.lg),
        AppFilterOptionSection<String>(
          title: l10n.rankingFilterPeriod,
          options: periodOptions,
          selectedValue: filters.selectedPeriod,
          isLoading: isBoardLoading,
          labelBuilder: (value) => rankingPeriodLabel(value, l10n),
          onSelected: actions.selectPeriod,
        ),
        if (statsEnabled) ...[
          SizedBox(height: context.appSpacing.lg),
          MovieInteractionRangeFilterSectionGroup(
            filter: filters.interaction,
            onChanged: actions.selectInteraction,
          ),
        ],
      ],
    );
  }
}

/// 弹出移动端榜单筛选底部抽屉。
///
/// chip 选中态即时更新；榜单结果由 Provider 统一防抖刷新。
/// 抽屉没有“确定”按钮，关闭仅靠下拉或点遮罩。
Future<void> showMobileRankingFilterDrawer(
  BuildContext context, {
  required RankingSummaryScope scope,
  required RankingsFilterActions actions,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('mobile-rankings-filter-drawer'),
    maxHeightFactor: 0.6,
    builder: (sheetContext) => Consumer(
      builder: (context, ref, _) {
        final filters =
            ref.watch(rankingSummaryProvider(scope)).value?.filters ??
            RankingFilterState.initial;
        return AppMobileFilterDrawerScaffold(
          // 榜单没有「恢复默认」语义（来源/榜单必须二选一），故不带 footer。
          scrollViewKey: const Key('mobile-rankings-filter-scroll-view'),
          child: RankingsFilterPanel(filters: filters, actions: actions),
        );
      },
    ),
  );
}
