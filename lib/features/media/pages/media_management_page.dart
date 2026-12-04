import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/pages/media_import_page.dart';
import 'package:sakuramedia/features/media/providers/duplicate_media_provider.dart';
import 'package:sakuramedia/features/media/providers/invalid_media_provider.dart';
import 'package:sakuramedia/features/media/providers/media_browse_provider.dart';
import 'package:sakuramedia/features/media/providers/media_import_providers.dart';
import 'package:sakuramedia/features/media/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/media/providers/multi_version_movies_provider.dart';
import 'package:sakuramedia/features/media/widgets/duplicate_media_section.dart';
import 'package:sakuramedia/features/media/widgets/invalid_media_section.dart';
import 'package:sakuramedia/features/media/widgets/media_list_section.dart';
import 'package:sakuramedia/features/media/widgets/multi_version_movies_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 只让分页加载的启用状态跟随当前 tab，避免 tab 切换时重建整页内容。
class _TabLoadMoreScope extends StatelessWidget {
  const _TabLoadMoreScope({
    required this.controller,
    required this.tabIndex,
    required this.canLoadMore,
    required this.onLoadMore,
    required this.child,
  });

  final TabController controller;
  final int tabIndex;
  final bool Function() canLoadMore;
  final Future<void> Function() onLoadMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) => AppPagedLoadMoreScope(
        enabled: controller.index == tabIndex,
        canLoadMore: canLoadMore,
        onLoadMore: onLoadMore,
        child: child!,
      ),
    );
  }
}

/// 「媒体管理」双端共享页：媒体列表、重复媒体、多版本影片和失效媒体（桌面另含资源导入标签页）。
class MediaManagementContent extends ConsumerStatefulWidget {
  const MediaManagementContent({super.key, this.mobile = false, this.initialTab});

  final bool mobile;
  final String? initialTab;

  @override
  ConsumerState<MediaManagementContent> createState() =>
      _MediaManagementContentState();
}

class _MediaManagementContentState extends ConsumerState<MediaManagementContent>
    with SingleTickerProviderStateMixin {
  static const int _duplicateTabIndex = 1;
  static const int _versionsTabIndex = 2;
  static const int _importTabIndex = 4;

  late final TabController _tabController;
  MediaListItemKind _duplicateKind = MediaListItemKind.jav;
  // 各个 tab 保活期间各自持独立 ScrollController，避免多视图共用同一控制器。
  final ScrollController _listScrollController = ScrollController();
  final ScrollController _duplicateScrollController = ScrollController();
  final ScrollController _versionsScrollController = ScrollController();
  final ScrollController _invalidScrollController = ScrollController();
  final ScrollController _importScrollController = ScrollController();
  bool _importTabVisited = false;
  String? _refreshError;

  @override
  void initState() {
    super.initState();
    final initialIndex = !widget.mobile && widget.initialTab == 'import'
        ? _importTabIndex
        : 0;
    _importTabVisited = initialIndex == _importTabIndex;
    _tabController = TabController(
      length: widget.mobile ? 4 : 5,
      initialIndex: initialIndex,
      vsync: this,
    )..addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (!widget.mobile &&
        _tabController.index == _importTabIndex &&
        !_importTabVisited) {
      setState(() => _importTabVisited = true);
    }
  }

  @override
  void didUpdateWidget(covariant MediaManagementContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.mobile &&
        widget.initialTab == 'import' &&
        widget.initialTab != oldWidget.initialTab) {
      if (!_importTabVisited) {
        setState(() => _importTabVisited = true);
      }
      if (_tabController.index != _importTabIndex) {
        _tabController.animateTo(_importTabIndex);
      }
    }
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    _listScrollController.dispose();
    _duplicateScrollController.dispose();
    _versionsScrollController.dispose();
    _invalidScrollController.dispose();
    _importScrollController.dispose();
    super.dispose();
  }

  void _openMovieDetail(BuildContext context, String movieNumber) {
    context.push(AppPaths.movieDetail(movieNumber, mobile: widget.mobile));
  }

  void _openVideoCollectionDetail(BuildContext context, int collectionId) {
    context.push(
      AppPaths.videoCollectionDetail(collectionId, mobile: widget.mobile),
    );
  }

  Future<void> _refreshAll() async {
    final currentTab = _tabController.index;
    if (!widget.mobile && currentTab == _importTabIndex) {
      if (_refreshError != null) {
        setState(() => _refreshError = null);
      }
      await ref.read(mediaImportHistoryProvider.notifier).refresh();
      return;
    }
    final refreshImports =
        !widget.mobile &&
        _importTabVisited &&
        (ref.read(mediaImportHistoryProvider).value?.hasActiveRuns ?? false);
    final refreshImportsFuture = refreshImports
        ? ref
              .read(mediaImportHistoryProvider.notifier)
              .refresh()
              .catchError((_) => null)
        : null;
    final versionsQuery = ref.read(multiVersionMoviesQueryProvider);
    final refreshes = <Future<String?>>[
      ref.read(mediaBrowseProvider.notifier).refresh(),
      ref.read(invalidMediaProvider.notifier).refresh(),
      ref.read(mediaLibrariesProvider.notifier).refresh(),
      if (currentTab == _duplicateTabIndex)
        ref.read(duplicateMediaProvider(_duplicateKind).notifier).refresh()
      else if (currentTab == _versionsTabIndex)
        ref.read(multiVersionMoviesProvider(versionsQuery).notifier).refresh(),
    ];
    final results = await Future.wait<String?>(refreshes);
    await refreshImportsFuture;
    if (!mounted) return;
    setState(() {
      _refreshError = switch (currentTab) {
        _duplicateTabIndex || _versionsTabIndex => results[3],
        3 => results[1],
        _ => null,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mobile = widget.mobile;
    final versionsProvider = multiVersionMoviesProvider(
      ref.watch(multiVersionMoviesQueryProvider),
    );

    return AppPageRefreshScope(
      onRefresh: _refreshAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTabBar(
            controller: _tabController,
            tabs: [
              Tab(text: l10n.mediaListTabList),
              Tab(text: l10n.mediaListTabDuplicates),
              Tab(text: l10n.mediaListTabVersions),
              Tab(text: l10n.mediaListTabInvalid),
              if (!mobile)
                Tab(
                  key: const Key('media-management-tab-import'),
                  child: _importTabVisited
                      ? Consumer(
                          builder: (context, ref, _) {
                            final hasActive = ref.watch(
                              mediaImportHistoryProvider.select(
                                (async) => async.value?.hasActiveRuns ?? false,
                              ),
                            );
                            return _ImportTabLabel(
                              label: l10n.routeMediaImportTitle,
                              hasActive: hasActive,
                            );
                          },
                        )
                      : Text(l10n.routeMediaImportTitle),
                ),
            ],
          ),
          SizedBox(height: context.appSpacing.lg),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: 0,
                  canLoadMore: () =>
                      ref
                          .read(mediaBrowseProvider)
                          .value
                          ?.paged
                          .canAutoLoadMore ??
                      false,
                  onLoadMore: () =>
                      ref.read(mediaBrowseProvider.notifier).loadMore(),
                  child: AppKeepAlive(
                    child: MediaListSection(
                      scrollController: _listScrollController,
                      mobile: mobile,
                      onRefresh: _refreshAll,
                      onOpenMovieDetail: _openMovieDetail,
                    ),
                  ),
                ),
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: _duplicateTabIndex,
                  canLoadMore: () =>
                      ref
                          .read(duplicateMediaProvider(_duplicateKind))
                          .value
                          ?.canAutoLoadMore ??
                      false,
                  onLoadMore: () => ref
                      .read(duplicateMediaProvider(_duplicateKind).notifier)
                      .loadMore(),
                  child: AppKeepAlive(
                    child: DuplicateMediaSection(
                      scrollController: _duplicateScrollController,
                      kind: _duplicateKind,
                      onKindChanged: (next) {
                        if (_duplicateKind == next) return;
                        setState(() => _duplicateKind = next);
                        if (_duplicateScrollController.hasClients) {
                          _duplicateScrollController.animateTo(
                            0,
                            duration: context.appMotion.fast,
                            curve: context.appMotion.standard,
                          );
                        }
                      },
                      mobile: mobile,
                      onRefresh: _refreshAll,
                      refreshError: _refreshError,
                      onOpenMovieDetail: _openMovieDetail,
                      onOpenVideoCollectionDetail: _openVideoCollectionDetail,
                    ),
                  ),
                ),
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: _versionsTabIndex,
                  canLoadMore: () =>
                      ref.read(versionsProvider).value?.canAutoLoadMore ??
                      false,
                  onLoadMore: () =>
                      ref.read(versionsProvider.notifier).loadMore(),
                  child: AppKeepAlive(
                    child: MultiVersionMoviesSection(
                      scrollController: _versionsScrollController,
                      mobile: mobile,
                      onOpenMovieDetail: _openMovieDetail,
                      refreshError: _refreshError,
                      onRefresh: _refreshAll,
                    ),
                  ),
                ),
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: 3,
                  canLoadMore: () =>
                      ref
                          .read(invalidMediaProvider)
                          .value
                          ?.paged
                          .canAutoLoadMore ??
                      false,
                  onLoadMore: () =>
                      ref.read(invalidMediaProvider.notifier).loadMore(),
                  child: AppKeepAlive(
                    child: InvalidMediaSection(
                      scrollController: _invalidScrollController,
                      onOpenMovieDetail: _openMovieDetail,
                      mobile: mobile,
                      refreshError: _refreshError,
                      onRefresh: _refreshAll,
                    ),
                  ),
                ),
                if (!mobile)
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, child) => TickerMode(
                      enabled:
                          TickerMode.valuesOf(context).enabled &&
                          _tabController.index == _importTabIndex,
                      child: child!,
                    ),
                    child: AppKeepAlive(
                      child: _importTabVisited
                          ? MediaImportPage(
                              scrollController: _importScrollController,
                              registerPageRefresh: false,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportTabLabel extends StatelessWidget {
  const _ImportTabLabel({required this.label, required this.hasActive});

  final String label;
  final bool hasActive;

  @override
  Widget build(BuildContext context) {
    if (!hasActive) {
      return Text(label);
    }
    final spacing = context.appSpacing;
    final dotSize = spacing.xs + spacing.xs / 2;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        SizedBox(width: spacing.xs),
        Container(
          key: const Key('media-management-import-active-dot'),
          width: dotSize,
          height: dotSize,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}
