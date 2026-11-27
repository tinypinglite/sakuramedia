import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/page_cache_keys.dart';
import 'package:sakuramedia/app/providers/riverpod_page_cache_provider.dart';
import 'package:sakuramedia/app/riverpod_page_cache.dart';
import 'package:sakuramedia/features/movies/presentation/pages/mobile/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/features/tags/presentation/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/tags/presentation/providers/tag_selection_scope.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/domain/movies/movie_sort_menu_button.dart';
import 'package:sakuramedia/widgets/domain/tags/media_tag_filter_section.dart';
import 'package:sakuramedia/widgets/domain/tags/tag_filter_section.dart';

/// 影片库双端共享列表页：按 [mobile] 切换桌面玻璃浮层与移动底部抽屉筛选。
class MoviesPage extends ConsumerStatefulWidget {
  const MoviesPage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<MoviesPage> createState() => _MoviesPageState();
}

class _MoviesPageState extends ConsumerState<MoviesPage> {
  static const _desktopScope = MovieSummaryScope.movies(
    cacheKey: 'desktop:movies:list',
  );
  static const _mobileScope = MovieSummaryScope.movies(
    cacheKey: 'mobile:movies:list',
  );

  /// 影片库的附加标签筛选：选择状态随页面缓存一起保活，避免切页回来后
  /// 「列表按标签过滤、标签面板为空」的不一致；标签数据懒加载。
  static const _desktopTagSelectionScope = TagSelectionScope.custom(
    instanceKey: 'desktop:movies:tags',
    cacheKey: 'desktop:movies:list',
    preload: false,
  );
  static const _mobileTagSelectionScope = TagSelectionScope.custom(
    instanceKey: 'mobile:movies:tags',
    cacheKey: 'mobile:movies:list',
    preload: false,
  );

  MovieSummaryScope get _scope => widget.mobile ? _mobileScope : _desktopScope;
  TagSelectionScope get _tagSelectionScope =>
      widget.mobile ? _mobileTagSelectionScope : _desktopTagSelectionScope;

  late final RiverpodPageHandle _pageCacheHandle;

  /// 供移动筛选抽屉的 footer 实时反映「标签条件是否生效」。
  ValueNotifier<bool>? _tagSelectionActive;

  @override
  void initState() {
    super.initState();
    if (widget.mobile) {
      _tagSelectionActive = ValueNotifier<bool>(false);
    }
    _pageCacheHandle = ref
        .read(riverpodPageCacheProvider)
        .obtain(
          key: widget.mobile
              ? mobileMoviesPageCacheKey()
              : desktopMoviesPageCacheKey(),
          resolveLinks: () {
            final movieLink = ref
                .read(movieSummaryProvider(_scope).notifier)
                .cacheLink;
            final tagLink = ref
                .read(tagSelectionProvider(_tagSelectionScope).notifier)
                .cacheLink;
            return [?movieLink, ?tagLink];
          },
        );
  }

  @override
  void dispose() {
    _tagSelectionActive?.dispose();
    _pageCacheHandle.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.mobile) {
      ref.listen(tagSelectionProvider(_tagSelectionScope), (_, next) {
        _tagSelectionActive?.value = next.hasSelection;
      });
    }
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    return MovieSummaryListContent(
      scope: _scope,
      surfaceColor: widget.mobile
          ? (highContrast
                ? context.appColors.surfacePage
                : context.appColors.surfaceCard.withValues(alpha: 0.9))
          : context.appColors.surfaceElevated,
      contentKey: widget.mobile
          ? const Key('mobile-movies-page')
          : const Key('movies-page'),
      totalKey: widget.mobile
          ? const Key('mobile-movies-page-total')
          : const Key('movies-page-total'),
      scrollStorageKey: widget.mobile
          ? const PageStorageKey<String>('mobile:movies:list')
          : const PageStorageKey<String>('desktop:movies:list'),
      tagSelectionScope: _tagSelectionScope,
      enableMediaTagFilter: !widget.mobile,
      sectionSpacing: widget.mobile
          ? context.appSpacing.md
          : context.appSpacing.lg,
      registerPageRefresh: !widget.mobile,
      enableRefresh: widget.mobile,
      usePinnedMobileHeader: widget.mobile,
      useMobileSelectionLayout: widget.mobile,
      headerBuilder: widget.mobile ? _buildMobileHeader : null,
      mobileHeaderLeading: widget.mobile
          ? AppMobilePageTitle(
              key: const Key('mobile-movies-large-title'),
              title: l10n.routeMoviesTitle,
            )
          : null,
      onMovieTap: (context, movieNumber) =>
          (widget.mobile
                  ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                  : DesktopRoutes.movieDetail(
                      movieNumber: movieNumber,
                      fallbackPath: desktopMoviesPath,
                    ))
              .push(context),
    );
  }

  Widget _buildMobileHeader(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
  ) {
    final l10n = AppLocalizations.of(context);
    final filterLabel = movieFilterSummaryLabel(
      l10n: l10n,
      filter: args.filterState,
      tagSelection: args.tagSelection,
    );
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: const Key('mobile-movies-total'),
        title: l10n.moviePageAllMoviesTitle,
        countLabel: l10n.moviePageMovieCount(args.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: const Key('mobile-movies-filter-button'),
          summary: filterLabel,
          isActive:
              args.filterState.hasActiveFilters ||
              (args.tagSelection?.hasSelection ?? false),
          onPressed: () => _openFilterDrawer(context, args),
        ),
        MovieSortMenuButton(
          triggerKey: const Key('mobile-movies-sort-trigger'),
          drawerKey: const Key('mobile-movies-sort-drawer'),
          filterState: args.filterState,
          onChanged: args.onApply,
          useDrawer: true,
          iconOnly: true,
        ),
      ],
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  Future<void> _openFilterDrawer(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
  ) async {
    // 抽屉内容是打开那一刻的快照，且页面缓存恢复时 listener 不会补发；
    // 打开前显式同步一次标签生效状态，避免 footer 初始判断错误。
    final tagSelectionActive = _tagSelectionActive!;
    tagSelectionActive.value = ref
        .read(tagSelectionProvider(_tagSelectionScope))
        .hasSelection;
    await showMobileMovieFilterDrawer(
      context,
      current: args.filterState,
      onChanged: args.onApply,
      tagSection: TagFilterSection(scope: _tagSelectionScope),
      // 分节必须挂在抽屉自己的本地筛选状态上：抽屉其它分节改状态时基于
      // `local.copyWith(...)` 重建，若媒体标签仍用打开抽屉时的快照，
      // 两边的条件会互相覆盖。
      mediaTagSectionBuilder: (context, local, onApply) =>
          MediaTagFilterSection(
            mediaTagIds: local.mediaTagIds,
            mediaTagMatch: local.mediaTagMatch,
            onChanged: (ids, matchMode) => onApply(
              local.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
            ),
          ),
      extraActive: tagSelectionActive,
      onResetExtra: () {
        ref.read(tagSelectionProvider(_tagSelectionScope).notifier).clear();
      },
    );
  }
}
