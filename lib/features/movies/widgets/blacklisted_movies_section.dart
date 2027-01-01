import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';

enum _BlacklistedMovieAction { copyMovieNumber, unblacklist }

/// 系统设置「屏蔽影片」分类页：自持滚动容器，滚到底自动加载下一页
/// （与其它列表页同一套 `AppPagedLoadMoreScope`）。
class BlacklistedMoviesSection extends ConsumerStatefulWidget {
  const BlacklistedMoviesSection({super.key, required this.active});

  /// 分类页是否可见；非活跃时不订阅列表，也不响应滚动加载。
  final bool active;

  @override
  ConsumerState<BlacklistedMoviesSection> createState() =>
      _BlacklistedMoviesSectionState();
}

class _BlacklistedMoviesSectionState
    extends ConsumerState<BlacklistedMoviesSection> {
  static const _scope = MovieSummaryScope.blacklisted();

  // 首次可见后常驻（IndexedStack 保活），未打开过时不建订阅。
  late bool _activated;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _activated = widget.active;
  }

  @override
  void didUpdateWidget(covariant BlacklistedMoviesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active) {
      _activated = true;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_activated) {
      return const SizedBox.shrink();
    }

    final content = _buildContent(context);
    return widget.active
        ? AppPageRefreshScope(
            onRefresh: () =>
                ref.read(movieSummaryProvider(_scope).notifier).reload(),
            child: content,
          )
        : content;
  }

  Widget _buildContent(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(
      movieSummaryProvider(
        _scope,
      ).select((async) => pagedViewSnapshot(async, (state) => state.paged)),
    );
    final isLoading = view.isInitialLoading;
    final slivers = <Widget>[];

    if (view.initialError case final error?) {
      slivers.add(
        SliverToBoxAdapter(
          child: AppSectionError(
            title: l10n.moviePageBlacklistLoadFailedTitle,
            message: apiErrorMessage(
              error,
              fallback: l10n.moviePageBlacklistLoadFailed,
              l10n: l10n,
            ),
            onRetry: () =>
                ref.read(movieSummaryProvider(_scope).notifier).reload(),
          ),
        ),
      );
    } else {
      // loading 用占位影片渲染真实海报网格，由 [AppSkeletonizer] 灰化。
      slivers.addAll(<Widget>[
        SliverToBoxAdapter(
          child: Text(
            l10n.moviePageBlacklistHint,
            style: context.appText.captionMuted,
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
        MovieSummarySliver(
          items: isLoading ? movieListItemPlaceholders() : view.items,
          emptyMessage: l10n.moviePageBlacklistEmpty,
          actions: MovieSummaryActions(
            enableFeatureActions: true,
            onTap: (movie) => context.push(
              AppPaths.movieDetail(movie.movieNumber),
              extra: desktopMoviesPath,
            ),
            onMenuRequest: (movie, position) =>
                _showMovieActions(movie, position),
          ),
        ),
        // loadMore 页脚独立订阅：翻页 loading / 失败只重建页脚。
        PagedLoadMoreFooterSliver(
          topSpacing: PagedFooterSpacing.lg,
          watchFooter: (ref) => ref.watch(
            movieSummaryProvider(
              _scope,
            ).select((s) => pagedLoadMoreFooterSnapshot(s.value?.paged)),
          ),
          onLoadMore: (ref) =>
              ref.read(movieSummaryProvider(_scope).notifier).loadMore(),
        ),
      ]);
    }

    return AppPagedLoadMoreScope(
      enabled: widget.active,
      canLoadMore: () =>
          ref.read(movieSummaryProvider(_scope)).value?.paged.canAutoLoadMore ??
          false,
      onLoadMore: () =>
          ref.read(movieSummaryProvider(_scope).notifier).loadMore(),
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          AppSkeletonizer.sliver(
            enabled: isLoading,
            child: SliverPadding(
              // 与系统设置其它分类页一致的内边距（右侧 + 底部）。
              padding: EdgeInsets.only(right: spacing.lg, bottom: spacing.xxl),
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _unblacklistMovie(MovieListItemDto movie) async {
    try {
      await ref
          .read(movieSummaryProvider(_scope).notifier)
          .unblacklistMovie(movieNumber: movie.movieNumber);
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.moviePageUnblacklistFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
      return;
    }
    if (mounted) {
      showToast(
        AppLocalizations.of(context).moviePageUnblacklisted,
        tone: AppToastTone.success,
      );
    }
  }

  Future<void> _showMovieActions(
    MovieListItemDto movie,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_BlacklistedMovieAction>(
      context: context,
      globalPosition: globalPosition,
      items: <AppMenuItem<_BlacklistedMovieAction>>[
        AppMenuItem(
          value: _BlacklistedMovieAction.copyMovieNumber,
          label: l10n.commonCopyMovieNumber,
        ),
        AppMenuItem(
          value: _BlacklistedMovieAction.unblacklist,
          label: l10n.moviePageUnblacklistAction,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _BlacklistedMovieAction.copyMovieNumber:
        await copyMovieNumber(context, movie.movieNumber);
      case _BlacklistedMovieAction.unblacklist:
        await _unblacklistMovie(movie);
      case null:
        break;
    }
  }
}
