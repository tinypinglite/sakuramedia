import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/providers/media_library_browse_provider.dart';
import 'package:sakuramedia/features/media/widgets/library_detail_slivers.dart';
import 'package:sakuramedia/features/media/widgets/library_folder_browse_section.dart';
import 'package:sakuramedia/features/media/widgets/unmatched_media_section.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_detail_controls.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/features/videos/widgets/video_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';
import 'package:skeletonizer/skeletonizer.dart';

typedef _LibraryTabSpec = ({String id, String label});

/// 单个媒体库详情浏览页（按 JAV 扫描库 / 普通视频扫描库 / 托管库自适应视图）。
class MediaLibraryDetailPage extends ConsumerStatefulWidget {
  const MediaLibraryDetailPage({
    super.key,
    required this.libraryId,
    required this.mobile,
    this.initialTab,
  });

  final int libraryId;
  final bool mobile;
  final String? initialTab;

  @override
  ConsumerState<MediaLibraryDetailPage> createState() =>
      _MediaLibraryDetailPageState();
}

class _MediaLibraryDetailPageState extends ConsumerState<MediaLibraryDetailPage>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  TabController? _tabController;
  String? _activeTab;
  Timer? _scanPollTimer;
  bool _wasScanning = false;

  MovieSummaryScope get _movieScope =>
      MovieSummaryScope.library(libraryId: widget.libraryId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref
          .read(mediaLibraryDetailProvider(widget.libraryId))
          .value;
      if (current != null) {
        _syncScanPolling(current.isScanning);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MediaLibraryDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.libraryId != widget.libraryId) {
      _scanPollTimer?.cancel();
      _scanPollTimer = null;
      _wasScanning = false;
      _activeTab = null;
      final current = ref
          .read(mediaLibraryDetailProvider(widget.libraryId))
          .value;
      if (current != null) {
        _syncScanPolling(current.isScanning);
      }
    }
  }

  @override
  void dispose() {
    _scanPollTimer?.cancel();
    _tabController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshContentProviders() async {
    ref.invalidate(mediaLibraryOverviewListProvider);
    final tasks = <Future<Object?>>[];
    if (ref.exists(libraryFolderBrowseProvider(widget.libraryId))) {
      tasks.add(
        ref
            .read(libraryFolderBrowseProvider(widget.libraryId).notifier)
            .refresh(),
      );
    }
    if (ref.exists(libraryUnmatchedProvider(widget.libraryId))) {
      tasks.add(
        ref.read(libraryUnmatchedProvider(widget.libraryId).notifier).refresh(),
      );
    }
    if (ref.exists(libraryVideosProvider(widget.libraryId))) {
      tasks.add(
        ref.read(libraryVideosProvider(widget.libraryId).notifier).refresh(),
      );
    }
    if (ref.exists(movieSummaryProvider(_movieScope))) {
      tasks.add(ref.read(movieSummaryProvider(_movieScope).notifier).refresh());
    }
    if (tasks.isNotEmpty) {
      await Future.wait<Object?>(tasks);
    }
  }

  void _syncScanPolling(bool isScanning) {
    if (isScanning) {
      _wasScanning = true;
      _scanPollTimer ??= Timer.periodic(const Duration(seconds: 3), (_) {
        if (!mounted) return;
        ref.invalidate(mediaLibraryDetailProvider(widget.libraryId));
      });
    } else {
      _scanPollTimer?.cancel();
      _scanPollTimer = null;
      if (_wasScanning) {
        _wasScanning = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _refreshContentProviders();
        });
      }
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(mediaLibraryDetailProvider(widget.libraryId));
    await Future.wait<void>([
      ref.read(mediaLibraryDetailProvider(widget.libraryId).future),
      _refreshContentProviders(),
    ]);
  }

  Future<void> _triggerScan() async {
    final l10n = AppLocalizations.of(context);
    try {
      final accepted = await ref
          .read(mediaLibrariesProvider.notifier)
          .triggerScan(widget.libraryId);
      if (!mounted) return;
      showToast(
        l10n.mediaLibraryScanStarted(accepted.taskRunId),
        tone: AppToastTone.success,
      );
      ref.invalidate(mediaLibraryDetailProvider(widget.libraryId));
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaLibraryScanFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  List<_LibraryTabSpec> _tabsFor(
    AppLocalizations l10n,
    MediaLibraryDto library,
  ) {
    if (library.isVideoScan) {
      return <_LibraryTabSpec>[
        (id: 'folders', label: l10n.libraryBrowseTabFolders),
        (id: 'flat', label: l10n.libraryBrowseTabFlat),
      ];
    }
    if (library.isJavScan) {
      final unmatchedCount = library.unmatchedCount ?? 0;
      return <_LibraryTabSpec>[
        (id: 'movies', label: l10n.libraryBrowseTabMovies),
        (id: 'folders', label: l10n.libraryBrowseTabFolders),
        (
          id: 'unmatched',
          label: unmatchedCount > 0
              ? '${l10n.libraryBrowseTabUnmatched} ($unmatchedCount)'
              : l10n.libraryBrowseTabUnmatched,
        ),
      ];
    }
    return <_LibraryTabSpec>[
      (id: 'movies', label: l10n.libraryBrowseTabMovies),
      (id: 'flat', label: l10n.mediaImportTabVideo),
    ];
  }

  String _resolvedTab(MediaLibraryDto library, List<_LibraryTabSpec> tabs) {
    if (_activeTab != null && tabs.any((t) => t.id == _activeTab)) {
      return _activeTab!;
    }
    final initial = widget.initialTab;
    if (initial != null &&
        initial.isNotEmpty &&
        tabs.any((t) => t.id == initial)) {
      return initial;
    }
    if (library.isVideoScan) {
      return library.defaultViewMode == 'flat' ? 'flat' : 'folders';
    }
    return 'movies';
  }

  TabController _ensureTabController(
    List<_LibraryTabSpec> tabs,
    String activeTab,
  ) {
    final activeIndex = tabs.indexWhere((t) => t.id == activeTab);
    final resolvedIndex = activeIndex < 0 ? 0 : activeIndex;
    final existing = _tabController;
    if (existing != null && existing.length == tabs.length) {
      if (existing.index != resolvedIndex) {
        existing.index = resolvedIndex;
      }
      return existing;
    }
    existing?.dispose();
    final created = TabController(
      length: tabs.length,
      initialIndex: resolvedIndex,
      vsync: this,
    );
    _tabController = created;
    return created;
  }

  void _selectTab(String nextTab) {
    if (_activeTab == nextTab) return;
    setState(() => _activeTab = nextTab);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  bool _canLoadMore(String tab) {
    return switch (tab) {
      'folders' =>
        ref
                .read(libraryFolderBrowseProvider(widget.libraryId))
                .value
                ?.paged
                .canAutoLoadMore ??
            false,
      'unmatched' =>
        ref
                .read(libraryUnmatchedProvider(widget.libraryId))
                .value
                ?.paged
                .canAutoLoadMore ??
            false,
      'flat' =>
        ref
                .read(libraryVideosProvider(widget.libraryId))
                .value
                ?.canAutoLoadMore ??
            false,
      _ =>
        ref
                .read(movieSummaryProvider(_movieScope))
                .value
                ?.paged
                .canAutoLoadMore ??
            false,
    };
  }

  Future<void> _loadMore(String tab) {
    return switch (tab) {
      'folders' =>
        ref
            .read(libraryFolderBrowseProvider(widget.libraryId).notifier)
            .loadMore(),
      'unmatched' =>
        ref
            .read(libraryUnmatchedProvider(widget.libraryId).notifier)
            .loadMore(),
      'flat' =>
        ref.read(libraryVideosProvider(widget.libraryId).notifier).loadMore(),
      _ => ref.read(movieSummaryProvider(_movieScope).notifier).loadMore(),
    };
  }

  String _metaSummary(AppLocalizations l10n, MediaLibraryDto library) {
    final parts = <String>[
      library.connectionName.isNotEmpty
          ? library.connectionName
          : library.providerKey,
      l10n.libraryBrowseItemCount(library.itemCount ?? 0),
      if (library.isScanning) l10n.mediaLibraryScanningBadge,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    ref.listen<AsyncValue<MediaLibraryDto>>(
      mediaLibraryDetailProvider(widget.libraryId),
      (_, next) {
        final nextLib = next.value;
        if (nextLib != null) {
          _syncScanPolling(nextLib.isScanning);
        }
      },
    );
    final asyncLibrary = ref.watch(
      mediaLibraryDetailProvider(widget.libraryId),
    );
    final library = asyncLibrary.value;

    if (widget.mobile) {
      syncMobileSubpageTitle(context, library?.name);
    }

    Widget content;
    if (library == null) {
      if (asyncLibrary.hasError) {
        final message = apiErrorMessage(
          asyncLibrary.error!,
          fallback: l10n.mediaLibraryLoadFailedFallback,
          l10n: l10n,
        );
        content = widget.mobile
            ? AppMobileSectionError(
                title: l10n.mediaLibraryLoadFailedTitle,
                message: message,
                onRetry: _refresh,
              )
            : AppSectionError(
                title: l10n.mediaLibraryLoadFailedTitle,
                message: message,
                onRetry: _refresh,
              );
      } else {
        content = _buildLoadingSkeleton(context);
      }
    } else {
      final tabs = _tabsFor(l10n, library);
      final tab = _resolvedTab(library, tabs);
      final controller = _ensureTabController(tabs, tab);
      final metaLabel = _metaSummary(l10n, library);

      final tabBar = AppTabBar(
        controller: controller,
        variant: widget.mobile
            ? AppTabBarVariant.mobileTop
            : AppTabBarVariant.desktop,
        tabAlignment: TabAlignment.start,
        tabs: <Widget>[for (final item in tabs) Tab(text: item.label)],
        onTap: (index) => _selectTab(tabs[index].id),
      );

      final header = widget.mobile
          ? _buildMobileHeader(
              l10n: l10n,
              spacing: spacing,
              library: library,
              metaLabel: metaLabel,
              tabBar: tabBar,
            )
          : _buildDesktopHeader(
              context: context,
              l10n: l10n,
              spacing: spacing,
              library: library,
              metaLabel: metaLabel,
              tabBar: tabBar,
            );

      final slivers = <Widget>[
        _buildBodySliver(library, tab),
        ...bottomSafeAreaSliver(context),
      ];

      final scrollView = widget.mobile
          ? AppAdaptiveRefreshScrollView(
              controller: _scrollController,
              onRefresh: _refresh,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: slivers,
            )
          : CustomScrollView(controller: _scrollController, slivers: slivers);

      content = AppFixedHeaderLayout(
        header: header,
        headerBottomSpacing: widget.mobile ? spacing.md : spacing.lg,
        child: AppPagedLoadMoreScope(
          canLoadMore: () => _canLoadMore(tab),
          onLoadMore: () => _loadMore(tab),
          child: scrollView,
        ),
      );
    }

    return AppPageRefreshScope(onRefresh: _refresh, child: content);
  }

  Widget _buildDesktopHeader({
    required BuildContext context,
    required AppLocalizations l10n,
    required AppSpacing spacing,
    required MediaLibraryDto library,
    required String metaLabel,
    required Widget tabBar,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppGlassListHeader(
          leading: Tooltip(
            message: library.name,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.appLayoutTokens.filterFieldWidthXl,
              ),
              child: Text(
                library.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.title,
              ),
            ),
          ),
          trailingMeta: AppGlassHeaderMetaText(label: metaLabel),
          trailing: library.isExternalScan
              ? AppGlassHeaderGroup(
                  children: <Widget>[
                    AppGlassHeaderButton(
                      icon: Icons.refresh_rounded,
                      label: l10n.mediaLibraryScanNowAction,
                      isLoading: library.isScanning,
                      enabled: !library.isScanning,
                      onTap: _triggerScan,
                    ),
                  ],
                )
              : null,
        ),
        SizedBox(height: spacing.xs),
        tabBar,
      ],
    );
  }

  Widget _buildMobileHeader({
    required AppLocalizations l10n,
    required AppSpacing spacing,
    required MediaLibraryDto library,
    required String metaLabel,
    required Widget tabBar,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppMobileListHeader(
          leading: AppMobileHeaderText(countLabel: metaLabel),
          actions: <Widget>[
            if (library.isExternalScan)
              AppGlassIconButton(
                icon: Icons.refresh_rounded,
                iconWidget: library.isScanning
                    ? const AppInlineSpinner()
                    : null,
                tooltip: l10n.mediaLibraryScanNowAction,
                onPressed: library.isScanning ? null : _triggerScan,
              ),
          ],
        ),
        SizedBox(height: spacing.xs),
        tabBar,
      ],
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context) {
    final spacing = context.appSpacing;
    final landscape =
        widget.initialTab == 'folders' || widget.initialTab == 'flat';
    final header = AppSkeletonizer(
      enabled: true,
      child: widget.mobile
          ? AppMobileListHeader(
              leading: AppMobileHeaderText(countLabel: BoneMock.words(3)),
            )
          : AppGlassListHeader(
              leading: Text(BoneMock.words(2), style: context.appText.title),
              trailingMeta: AppGlassHeaderMetaText(label: BoneMock.words(3)),
            ),
    );
    final bodySliver = landscape
        ? AppSkeletonizer.sliver(
            enabled: true,
            child: AppAdaptiveCardSliver<VideoItemListItemDto>(
              items: videoSummaryPlaceholders(count: widget.mobile ? 6 : 12),
              childAspectRatio: 16 / 9,
              itemBuilder: (context, video, _) =>
                  VideoSummaryCard(video: video),
            ),
          )
        : AppSkeletonizer.sliver(
            enabled: true,
            child: MovieSummarySliver(
              items: movieListItemPlaceholders(count: widget.mobile ? 8 : 12),
              actions: const MovieSummaryActions(),
            ),
          );
    return AppFixedHeaderLayout(
      header: header,
      headerBottomSpacing: widget.mobile ? spacing.md : spacing.lg,
      child: CustomScrollView(slivers: <Widget>[bodySliver]),
    );
  }

  Widget _buildBodySliver(MediaLibraryDto library, String activeTab) {
    if (activeTab == 'folders') {
      return LibraryFolderBrowseSection(
        libraryId: library.id,
        mobile: widget.mobile,
      );
    }
    if (activeTab == 'unmatched' && library.isJavScan) {
      return UnmatchedMediaSection(
        libraryId: library.id,
        mobile: widget.mobile,
        onChanged: () {
          ref.invalidate(mediaLibraryDetailProvider(widget.libraryId));
          _refreshContentProviders();
        },
      );
    }
    if (activeTab == 'flat') {
      return LibraryVideosFlatSliver(
        libraryId: library.id,
        mobile: widget.mobile,
      );
    }
    return LibraryMoviesSliver(libraryId: library.id, mobile: widget.mobile);
  }
}
