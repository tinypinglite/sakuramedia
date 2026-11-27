import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/duplicate_media_provider.dart';
import 'package:sakuramedia/features/media/providers/invalid_media_provider.dart';
import 'package:sakuramedia/features/media/providers/media_browse_provider.dart';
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

/// 「媒体管理」双端共享页：媒体列表、重复媒体、多版本影片和失效媒体四个标签页。
class MediaManagementContent extends ConsumerStatefulWidget {
  const MediaManagementContent({
    super.key,
    String? keyPrefix,
    Key? rootKey,
    this.onOpenMovieDetail,
    this.onOpenVideoCollectionDetail,
    this.mobile = false,
  }) : keyPrefix =
           keyPrefix ??
           (mobile ? 'mobile-media-management' : 'media-management'),
       rootKey =
           rootKey ??
           (mobile
               ? const Key('mobile-media-management-page')
               : const Key('desktop-media-management-page'));

  final String keyPrefix;
  final Key rootKey;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;
  final void Function(BuildContext context, int collectionId)?
  onOpenVideoCollectionDetail;
  final bool mobile;

  @override
  ConsumerState<MediaManagementContent> createState() =>
      _MediaManagementContentState();
}

class _MediaManagementContentState extends ConsumerState<MediaManagementContent>
    with SingleTickerProviderStateMixin {
  static const int _duplicateTabIndex = 1;
  static const int _versionsTabIndex = 2;

  late final TabController _tabController;
  MediaListItemKind _duplicateKind = MediaListItemKind.jav;
  final ValueNotifier<bool> _includeVr = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _includeFc2 = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _includeProcessed = ValueNotifier<bool>(false);
  // 四个 tab 保活期间各自持独立 ScrollController，避免多视图共用同一控制器。
  final ScrollController _listScrollController = ScrollController();
  final ScrollController _duplicateScrollController = ScrollController();
  final ScrollController _versionsScrollController = ScrollController();
  final ScrollController _invalidScrollController = ScrollController();
  String? _refreshError;

  MultiVersionMoviesQuery get _versionsQuery => (
    includeVr: _includeVr.value,
    includeFc2: _includeFc2.value,
    includeProcessed: _includeProcessed.value,
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _includeVr.addListener(_onVersionsFilterChanged);
    _includeFc2.addListener(_onVersionsFilterChanged);
    _includeProcessed.addListener(_onVersionsFilterChanged);
  }

  @override
  void dispose() {
    for (final notifier in [_includeVr, _includeFc2, _includeProcessed]) {
      notifier
        ..removeListener(_onVersionsFilterChanged)
        ..dispose();
    }
    _tabController.dispose();
    _listScrollController.dispose();
    _duplicateScrollController.dispose();
    _versionsScrollController.dispose();
    _invalidScrollController.dispose();
    super.dispose();
  }

  void _onVersionsFilterChanged() => setState(() {});

  void _openMovieDetail(BuildContext context, String movieNumber) {
    final override = widget.onOpenMovieDetail;
    if (override != null) {
      override(context, movieNumber);
      return;
    }
    (widget.mobile
            ? MobileRoutes.movieDetail(movieNumber: movieNumber)
            : DesktopRoutes.movieDetail(movieNumber: movieNumber))
        .push(context);
  }

  void _openVideoCollectionDetail(BuildContext context, int collectionId) {
    final override = widget.onOpenVideoCollectionDetail;
    if (override != null) {
      override(context, collectionId);
      return;
    }
    (widget.mobile
            ? MobileRoutes.videoCollectionDetail(collectionId: collectionId)
            : DesktopRoutes.videoCollectionDetail(collectionId: collectionId))
        .push(context);
  }

  Future<void> _refreshAll() async {
    final currentTab = _tabController.index;
    final refreshes = <Future<String?>>[
      ref.read(mediaBrowseProvider.notifier).refresh(),
      ref.read(invalidMediaProvider.notifier).refresh(),
      ref.read(mediaLibrariesProvider.notifier).refresh(),
      if (currentTab == _duplicateTabIndex)
        ref.read(duplicateMediaProvider(_duplicateKind).notifier).refresh()
      else if (currentTab == _versionsTabIndex)
        ref.read(multiVersionMoviesProvider(_versionsQuery).notifier).refresh(),
    ];
    final results = await Future.wait<String?>(refreshes);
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
    final keyPrefix = widget.keyPrefix;
    final mobile = widget.mobile;
    final versionsProvider = multiVersionMoviesProvider(_versionsQuery);

    return AppPageRefreshScope(
      onRefresh: _refreshAll,
      child: Column(
        key: widget.rootKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTabBar(
            controller: _tabController,
            tabs: [
              Tab(key: Key('$keyPrefix-tab-list'), text: l10n.mediaListTabList),
              Tab(
                key: Key('$keyPrefix-tab-duplicates'),
                text: l10n.mediaListTabDuplicates,
              ),
              Tab(
                key: Key('$keyPrefix-tab-versions'),
                text: l10n.mediaListTabVersions,
              ),
              Tab(
                key: Key('$keyPrefix-tab-maintenance'),
                text: l10n.mediaListTabInvalid,
              ),
            ],
          ),
          SizedBox(height: context.appSpacing.lg),
          Expanded(
            child: TabBarView(
              key: Key('$keyPrefix-tab-view'),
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
                      keyPrefix: keyPrefix,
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
                      key: Key('$keyPrefix-duplicate-media-section'),
                      scrollController: _duplicateScrollController,
                      kind: _duplicateKind,
                      onKindChanged: (next) {
                        if (_duplicateKind == next) return;
                        setState(() => _duplicateKind = next);
                        if (_duplicateScrollController.hasClients) {
                          unawaited(
                            _duplicateScrollController.animateTo(
                              0,
                              duration: context.appMotion.fast,
                              curve: context.appMotion.standard,
                            ),
                          );
                        }
                      },
                      keyPrefix: keyPrefix,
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
                      includeVr: _includeVr,
                      includeFc2: _includeFc2,
                      includeProcessed: _includeProcessed,
                      scrollController: _versionsScrollController,
                      keyPrefix: keyPrefix,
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
                      key: Key('$keyPrefix-invalid-media-section'),
                      scrollController: _invalidScrollController,
                      onOpenMovieDetail: _openMovieDetail,
                      mobile: mobile,
                      refreshError: _refreshError,
                      onRefresh: _refreshAll,
                    ),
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
