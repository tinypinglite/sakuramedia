import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/actors/data/dto/actor_list_item_dto.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/recent_views_api.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/subscriptions/presentation/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_scroll_rail.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';
import 'package:sakuramedia/widgets/domain/actors/actor_summary_card.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_summary_card.dart';

/// 「最近浏览」条目卡：影片 / 女优都直接复用全站标准海报卡。
///
/// 订阅心走跨列表的标准 toggle provider，历史顺序不因订阅状态变化而增删；
/// 影片卡保留右键操作菜单。
class RecentViewCard extends ConsumerWidget {
  const RecentViewCard({
    super.key,
    required this.entry,
    required this.onMovieTap,
    required this.onActorTap,
  });

  final RecentViewEntryDto entry;
  final ValueChanged<String> onMovieTap;
  final ValueChanged<int> onActorTap;

  static Key keyFor(RecentViewEntryDto entry) {
    final movie = entry.movie;
    if (movie != null) {
      return Key('recent-view-card-movie-${movie.movieNumber}');
    }
    return Key('recent-view-card-actor-${entry.actor!.id}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movie = entry.movie;
    if (movie != null) {
      return MovieSummaryCard(
        key: keyFor(entry),
        movie: movie,
        onTap: () => onMovieTap(movie.movieNumber),
        onRequestMenu: (globalPosition) => requestMovieCollectionMenu(
          context,
          movie.movieNumber,
          globalPosition,
          isSubscribed: movie.isSubscribed,
        ),
        onSubscriptionTap: () =>
            unawaited(_toggleMovieSubscription(ref, context, movie)),
        isSubscriptionUpdating: ref
            .watch(movieSubscriptionToggleProvider)
            .contains(movie.movieNumber),
      );
    }
    final actor = entry.actor!;
    return ActorSummaryCard(
      key: keyFor(entry),
      actor: actor,
      onTap: () => onActorTap(actor.id),
      onSubscriptionTap: () =>
          unawaited(_toggleActorSubscription(ref, context, actor)),
      isSubscriptionUpdating: ref
          .watch(actorSubscriptionToggleProvider)
          .contains(actor.id),
    );
  }
}

Future<void> _toggleMovieSubscription(
  WidgetRef ref,
  BuildContext context,
  MovieListItemDto movie,
) async {
  final result = await ref
      .read(movieSubscriptionToggleProvider.notifier)
      .toggle(movieNumber: movie.movieNumber, isSubscribed: movie.isSubscribed);
  if (context.mounted) {
    showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }
}

Future<void> _toggleActorSubscription(
  WidgetRef ref,
  BuildContext context,
  ActorListItemDto actor,
) async {
  final result = await ref
      .read(actorSubscriptionToggleProvider.notifier)
      .toggle(actorId: actor.id, isSubscribed: actor.isSubscribed);
  if (context.mounted) {
    showActorSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
  }
}

/// 「最近浏览」更多页的四态网格（sliver 版）：加载 / 错误 / 空 / 内容。
///
/// 影片与女优混排进同一张自适应海报卡网格，卡片比例与「最近添加」页一致；
/// 加载态用占位卡渲染真实网格再骨架化。
class RecentViewsGridSliver extends ConsumerWidget {
  const RecentViewsGridSliver({
    super.key,
    required this.onRetry,
    required this.onMovieTap,
    required this.onActorTap,
  });

  final VoidCallback onRetry;
  final ValueChanged<String> onMovieTap;
  final ValueChanged<int> onActorTap;

  static const int _placeholderCount = 24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recentViewsProvider);
    final entries = async.value;
    final l10n = AppLocalizations.of(context);
    if (async.hasError && entries == null) {
      return SliverToBoxAdapter(
        child: AppErrorState(
          key: const Key('recent-views-error'),
          title: l10n.baseActionFailed,
          message: l10n.recentLoadFailed,
          onRetry: onRetry,
          retryKey: const Key('recent-views-retry-button'),
        ),
      );
    }
    final isInitialLoading = async.isLoading && entries == null;
    final grid = AppSkeletonizer.sliver(
      enabled: isInitialLoading,
      child: AppAdaptiveCardSliver<RecentViewEntryDto>(
        gridKey: const Key('recent-views-grid'),
        items: isInitialLoading
            ? _placeholderEntries(_placeholderCount)
            : entries ?? const <RecentViewEntryDto>[],
        emptyMessage: l10n.recentEmpty,
        itemBuilder: (context, entry, index) => RecentViewCard(
          entry: entry,
          onMovieTap: onMovieTap,
          onActorTap: onActorTap,
        ),
      ),
    );
    if (!async.hasError || entries == null) {
      return grid;
    }
    return SliverMainAxisGroup(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: context.appSpacing.md),
            child: AppInlineErrorBanner(
              key: const Key('recent-views-refresh-error'),
              message: l10n.recentRefreshFailed,
              onRetry: () async => onRetry(),
              retryKey: const Key('recent-views-refresh-retry'),
            ),
          ),
        ),
        grid,
      ],
    );
  }
}

List<RecentViewEntryDto> _placeholderEntries(int count) {
  return [
    for (final movie in movieListItemPlaceholders(count: count))
      RecentViewEntryDto(
        entityType: RecentViewEntityType.movie,
        viewedAt: DateTime(2026, 1, 1),
        movie: movie,
      ),
  ];
}

/// 「最近浏览」横向 rail：影片/女优混排，卡宽与其他预览 rail 同档
/// （移动 `mobileLatestMovieCardWidth`，桌面 `movieCardTargetWidth` 的 0.75）。
///
/// 卡片直接复用 [RecentViewCard]：订阅心、热度角标、ⓘ 检查器与悬停面板都随
/// 卡片自带。
class RecentViewsRail extends StatelessWidget {
  const RecentViewsRail({
    super.key,
    required this.entries,
    required this.onMovieTap,
    required this.onActorTap,
  });

  final List<RecentViewEntryDto> entries;
  final ValueChanged<String> onMovieTap;
  final ValueChanged<int> onActorTap;

  static const double _desktopCardWidthFactor = 0.75;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final cardWidth = isMobile
        ? tokens.mobileLatestMovieCardWidth
        : tokens.movieCardTargetWidth * _desktopCardWidthFactor;
    final cardHeight = cardWidth / tokens.movieCardAspectRatio;
    return AppScrollRail(
      scrollViewKey: const Key('recent-views-rail'),
      height: cardHeight,
      itemCount: entries.length,
      itemBuilder: (context, index) => SizedBox(
        width: cardWidth,
        child: RecentViewCard(
          entry: entries[index],
          onMovieTap: onMovieTap,
          onActorTap: onActorTap,
        ),
      ),
    );
  }
}

/// 概览/「我的」tab 的「最近浏览」区块：与其他预览区块同款的横向 rail
/// （影片/女优混排标准卡片）。
///
/// 无记录（含加载失败）时整块隐藏，和「最近播放」缺省时的行为一致。
class RecentViewsSection extends ConsumerWidget {
  const RecentViewsSection({
    super.key,
    required this.onMoreTap,
    required this.onMovieTap,
    required this.onActorTap,
    this.actionSize = AppTextButtonSize.small,
    this.actionKey,
    this.spacingBefore = 0,
  });

  final VoidCallback onMoreTap;
  final ValueChanged<String> onMovieTap;
  final ValueChanged<int> onActorTap;
  final AppTextButtonSize actionSize;
  final Key? actionKey;

  /// 区块上方的间距；无记录整块隐藏时一并收起。
  final double spacingBefore;

  /// 区块只预览一屏多一点；更全的列表走「更多」页。
  /// 数据源是共享的单实例列表，这里只做展示截断。
  static const int previewLimit = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all =
        ref.watch(recentViewsProvider).value ?? const <RecentViewEntryDto>[];
    final entries = all.take(previewLimit).toList(growable: false);
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (spacingBefore > 0) SizedBox(height: spacingBefore),
        AppSectionHeader(
          title: l10n.recentSectionTitle,
          actionLabel: l10n.recentMore,
          actionSize: actionSize,
          actionKey: actionKey,
          onActionTap: onMoreTap,
        ),
        SizedBox(height: context.appSpacing.xs),
        RecentViewsRail(
          entries: entries,
          onMovieTap: onMovieTap,
          onActorTap: onActorTap,
        ),
      ],
    );
  }
}
