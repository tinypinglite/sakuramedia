import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/image_search_composer.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_actions.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_card.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:skeletonizer/skeletonizer.dart';

class ImageSearchDraftPage extends ConsumerWidget {
  const ImageSearchDraftPage({
    super.key,
    required this.platform,
    this.draftId,
    this.fallbackPath,
    this.currentMovieNumber,
    this.initialCurrentMovieScope = ImageSearchCurrentMovieScope.all,
    this.initialInputKind = ImageSearchInputKind.image,
  });

  final AppPlatform platform;
  final String? draftId;
  final String? fallbackPath;
  final String? currentMovieNumber;
  final ImageSearchCurrentMovieScope initialCurrentMovieScope;
  final ImageSearchInputKind initialInputKind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = platform == AppPlatform.mobile;
    final draft = ref.read(imageSearchDraftStoreProvider).get(draftId);
    return ImageSearchContent(
      mobile: mobile,
      surfaceColor: mobile
          ? context.appColors.surfaceCard
          : context.appColors.surfaceElevated,
      fallbackPath: mobile ? null : fallbackPath,
      initialFileName: draft?.fileName,
      initialFileBytes: draft?.bytes,
      initialMimeType: draft?.mimeType,
      currentMovieNumber: currentMovieNumber,
      initialCurrentMovieScope: initialCurrentMovieScope,
      initialInputKind: initialInputKind,
    );
  }
}

List<ImageSearchResultItemDto> _resultPlaceholders({required bool isMobile}) =>
    List.generate(
      isMobile ? 6 : 8,
      (i) => ImageSearchResultItemDto(
        thumbnailId: i + 1,
        mediaId: 0,
        movieId: 0,
        movieNumber: BoneMock.words(1),
        offsetSeconds: 0,
        score: 0.9,
        image: const MovieImageDto(id: 0, origin: ''),
      ),
    );

class ImageSearchContent extends ConsumerStatefulWidget {
  const ImageSearchContent({
    super.key,
    required this.surfaceColor,
    this.mobile = false,
    this.fallbackPath,
    this.initialFileName,
    this.initialFileBytes,
    this.initialMimeType,
    this.currentMovieNumber,
    this.initialCurrentMovieScope = ImageSearchCurrentMovieScope.all,
    this.initialInputKind = ImageSearchInputKind.image,
    this.imagePicker,
  });

  final Color surfaceColor;
  final bool mobile;
  final String? fallbackPath;
  final String? initialFileName;
  final Uint8List? initialFileBytes;
  final String? initialMimeType;
  final String? currentMovieNumber;
  final ImageSearchCurrentMovieScope initialCurrentMovieScope;
  final ImageSearchInputKind initialInputKind;
  final LocalizedImageSearchFilePicker? imagePicker;

  @override
  ConsumerState<ImageSearchContent> createState() => _ImageSearchContentState();
}

class _ImageSearchContentState extends ConsumerState<ImageSearchContent> {
  static const _maxAutoLoadNoGrowthStreak = 2;

  late final String _scopeKey;
  final _scrollController = ScrollController();
  int _autoLoadNoGrowthStreak = 0;
  bool _autoLoadHalted = false;

  ImageSearchState get _searchState => ref.read(imageSearchProvider(_scopeKey));
  ImageSearch get _notifier =>
      ref.read(imageSearchProvider(_scopeKey).notifier);
  ImageSearchResultActions get _actions => ImageSearchResultActions(
    mobile: widget.mobile,
    fallbackPath: widget.fallbackPath,
  );

  @override
  void initState() {
    super.initState();
    _scopeKey = _resolveStateKey();
    _scheduleBootstrap(initialize: true);
  }

  @override
  void didUpdateWidget(covariant ImageSearchContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialInputKind != widget.initialInputKind) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifier.selectInputKind(widget.initialInputKind);
      });
    }
    if (oldWidget.initialFileName != widget.initialFileName ||
        oldWidget.initialFileBytes != widget.initialFileBytes ||
        oldWidget.initialMimeType != widget.initialMimeType) {
      _scheduleBootstrap();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleBootstrap({bool initialize = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final caps = await ref.read(serverCapabilitiesProvider.future);
        if (!mounted || !caps.imageSearch) return;
      } catch (_) {
        return;
      }
      if (initialize) {
        _notifier.initialize(
          widget.initialCurrentMovieScope,
          initialInputKind: widget.initialInputKind,
        );
      }
      _bootstrapInitialSource();
    });
  }

  void _bootstrapInitialSource() {
    final bytes = widget.initialFileBytes;
    final fileName = widget.initialFileName;
    if (bytes == null ||
        bytes.isEmpty ||
        fileName == null ||
        fileName.isEmpty) {
      return;
    }
    final signature = Object.hash(
      fileName,
      widget.initialMimeType,
      bytes.length,
    );
    if (_searchState.bootstrappedSourceSignature == signature) return;
    _notifier.updateFilter(
      _searchState.filterState.copyWith(
        currentMovieScope: widget.initialCurrentMovieScope,
      ),
    );
    _notifier.setSource(
      fileBytes: bytes,
      fileName: fileName,
      mimeType: widget.initialMimeType,
      bootstrappedSourceSignature: signature,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _runSearch();
    });
  }

  Widget _buildComposer() => ImageSearchComposerCard(
    scopeKey: _scopeKey,
    mobile: widget.mobile,
    currentMovieNumber: widget.currentMovieNumber,
    imagePicker: widget.imagePicker,
    onRunSearch: _runSearch,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final searchState = ref.watch(imageSearchProvider(_scopeKey));
    final capabilities = ref.watch(serverCapabilitiesProvider);

    if (capabilities.isLoading) {
      return AppSkeletonizer(
        enabled: true,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildComposer()),
            SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.md)),
            ImageSearchResultSliver(
              items: _resultPlaceholders(isMobile: isMobile),
              onItemTap: (_) {},
            ),
          ],
        ),
      );
    }

    if (capabilities.hasError) {
      Future<void> retry() async {
        ref.invalidate(serverCapabilitiesProvider);
        _scheduleBootstrap(initialize: true);
      }

      return isMobile
          ? AppMobileSectionError(
              title: l10n.imageSearchCapabilitiesLoadFailed,
              message: l10n.imageSearchCapabilitiesLoadFailedMessage,
              onRetry: retry,
            )
          : AppSectionError(
              title: l10n.imageSearchCapabilitiesLoadFailed,
              message: l10n.imageSearchCapabilitiesLoadFailedMessage,
              onRetry: retry,
            );
    }

    if (capabilities.value?.imageSearch == false) {
      final setupHint = isMobile
          ? l10n.imageSearchDisabledMessageMobile
          : l10n.imageSearchDisabledMessageDesktop;
      return SingleChildScrollView(
        child: FeatureEmptyGuide(
          icon: Icons.image_search_outlined,
          title: l10n.imageSearchDisabledTitle,
          description: '${l10n.imageSearchGuideIntro}\n$setupHint',
          highlights: <String>[
            l10n.imageSearchGuideHighlightImage,
            l10n.imageSearchGuideHighlightText,
            l10n.imageSearchGuideHighlightPlayer,
          ],
          footnote: l10n.imageSearchGuideIndexBoundary,
          actions: <Widget>[
            if (!isMobile)
              AppButton(
                label: l10n.imageSearchOpenAdvancedSettings,
                variant: AppButtonVariant.primary,
                onPressed: () {
                  ref
                      .read(configurationTabRequestProvider.notifier)
                      .request('configuration-tab-advanced');
                  context.go(desktopConfigurationPath);
                },
              ),
            AppButton(
              label: l10n.imageSearchRecheck,
              variant: isMobile
                  ? AppButtonVariant.primary
                  : AppButtonVariant.tonal,
              onPressed: () => ref.invalidate(serverCapabilitiesProvider),
            ),
            AppTextButton(
              label: l10n.featureGuideDocsAction,
              icon: const Icon(Icons.menu_book_outlined),
              emphasis: AppTextButtonEmphasis.secondary,
              onPressed: () =>
                  openWikiGuide(context, ref, 'manual/image-search'),
            ),
          ],
        ),
      );
    }

    final spacing = context.appSpacing;
    final imageSearchStatus = ref.watch(imageSearchStatusProvider).value;
    final indexingBanner = _buildIndexingStatusBanner(
      context,
      imageSearchStatus,
    );
    final footer = searchState.hasSource
        ? _buildLoadMoreFooter(context, searchState)
        : null;
    return AppPageRefreshScope(
      onRefresh: () async {
        ref.invalidate(imageSearchStatusProvider);
        if (_searchState.hasSource) await _runSearch();
      },
      child: Material(
        color: Colors.transparent,
        child: AppPagedLoadMoreScope(
          canLoadMore: _canAutoLoadMore,
          onLoadMore: _autoLoadMoreForViewport,
          child: AppFilterResultLoadingOverlay(
            surfaceColor: widget.surfaceColor,
            isLoading: searchState.isSearching && searchState.items.isNotEmpty,
            hasPreviousItems: searchState.items.isNotEmpty,
            child: CustomScrollView(
              key: PageStorageKey('image-search-scroll:$_scopeKey'),
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(child: _buildComposer()),
                if (searchState.inputKind == ImageSearchInputKind.image &&
                    searchState.hasSource &&
                    searchState.isPreviewExpanded) ...[
                  SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
                  SliverToBoxAdapter(
                    child: AppContentCard(
                      title: l10n.imageSearchPreviewTitle,
                      child: Center(
                        child: MoviePlotThumbnail(
                          imageProvider: MemoryImage(searchState.fileBytes!),
                          maxHeight: context.appLayoutTokens.dialogWidthSm,
                          fit: BoxFit.contain,
                          borderRadius: context.appRadius.mdBorder,
                        ),
                      ),
                    ),
                  ),
                ],
                if (indexingBanner != null) ...[
                  SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
                  SliverToBoxAdapter(child: indexingBanner),
                ],
                SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
                _buildResultSliver(context, searchState, isMobile: isMobile),
                if (footer != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: spacing.md),
                      child: footer,
                    ),
                  ),
                ...bottomSafeAreaSliver(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget? _buildIndexingStatusBanner(
    BuildContext context,
    StatusImageSearchDto? status,
  ) {
    if (status == null) return null;
    final l10n = AppLocalizations.of(context);
    final (bool isWarning, String message) = switch ((
      status.indexSpace.isRebuilding,
      status.indexSpace.requiresRebuild,
      status.indexing.pendingThumbnails > 0,
    )) {
      (true, _, _) => (false, l10n.imageSearchStatusRebuildingBanner),
      (_, true, _) => (true, l10n.imageSearchStatusRebuildRequiredBanner),
      (_, _, true) => (
        false,
        l10n.imageSearchStatusPendingBanner(
          formatAppCount(status.indexing.pendingThumbnails),
        ),
      ),
      _ => (false, ''),
    };
    if (message.isEmpty) return null;

    final spacing = context.appSpacing;
    final colors = context.appColors;
    final palette = context.appTextPalette;
    final surfaceColor = isWarning ? colors.warningSurface : colors.infoSurface;
    final iconColor = isWarning ? palette.warning : palette.info;
    final icon = isWarning
        ? Icons.warning_amber_rounded
        : Icons.info_outline_rounded;
    final textStyle = isWarning
        ? context.appText.captionWarning
        : context.appText.caption.copyWith(color: palette.info);

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: context.appComponentTokens.iconSizeXs,
            color: iconColor,
          ),
          SizedBox(width: spacing.sm),
          Expanded(child: Text(message, style: textStyle)),
        ],
      ),
    );
  }

  Widget _buildResultSliver(
    BuildContext context,
    ImageSearchState searchState, {
    required bool isMobile,
  }) {
    if (!searchState.hasSource) {
      final l10n = AppLocalizations.of(context);
      return SliverToBoxAdapter(
        child: FeatureEmptyGuide(
          icon: Icons.image_search_outlined,
          title: l10n.imageSearchIdleGuideTitle,
          description: l10n.imageSearchGuideIntro,
          highlights: <String>[
            l10n.imageSearchGuideHighlightImage,
            l10n.imageSearchGuideHighlightText,
            l10n.imageSearchGuideHighlightPlayer,
          ],
          footnote: l10n.imageSearchGuideIndexBoundary,
          actions: <Widget>[
            AppTextButton(
              label: l10n.featureGuideUsageDocsAction,
              icon: const Icon(Icons.menu_book_outlined),
              emphasis: AppTextButtonEmphasis.accent,
              onPressed: () =>
                  openWikiGuide(context, ref, 'manual/image-search'),
            ),
          ],
        ),
      );
    }
    if (searchState.isSearching && searchState.items.isEmpty) {
      return AppSkeletonizer.sliver(
        enabled: true,
        child: ImageSearchResultSliver(
          items: _resultPlaceholders(isMobile: isMobile),
          onItemTap: (_) {},
        ),
      );
    }
    if (searchState.errorMessage != null && searchState.items.isEmpty) {
      return SliverToBoxAdapter(
        child: AppErrorState(
          title: AppLocalizations.of(context).baseActionFailed,
          message: searchState.errorMessage!,
          variant: AppStatePanelVariant.section,
          onRetry: _runSearch,
        ),
      );
    }
    if (searchState.items.isEmpty) {
      return SliverToBoxAdapter(
        child: AppEmptyState(
          message: AppLocalizations.of(context).imageSearchEmpty,
        ),
      );
    }

    final actions = _actions;
    return ImageSearchResultSliver(
      items: searchState.items,
      onItemTap: (item) => actions.openPreviewDialog(context, ref, item),
      onItemMenuRequested: (item, pos) =>
          actions.showContextMenu(context, ref, item, pos),
      onItemSearchSimilar: (item) => actions.searchSimilar(context, item),
      onItemSaveToLocal: (item) => actions.saveToLocal(context, ref, item),
      onItemPlay: (item) => actions.openPlayer(context, item),
      onItemMovieDetail: (item) => actions.openMovieDetail(context, item),
    );
  }

  Widget? _buildLoadMoreFooter(
    BuildContext context,
    ImageSearchState searchState,
  ) {
    if (searchState.items.isEmpty) return null;
    if (searchState.isLoadingMore || searchState.isLoadMoreFailed) {
      return AppPagedLoadMoreFooter(
        isLoading: searchState.isLoadingMore,
        errorMessage: searchState.isLoadMoreFailed
            ? searchState.errorMessage
            : null,
        onRetry: _notifier.loadMore,
      );
    }
    if (!_autoLoadHalted || !searchState.hasMore) return null;

    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.appColors.surfaceMuted,
          borderRadius: context.appRadius.mdBorder,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.lg,
            vertical: spacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.imageSearchAutoLoadPaused,
                style: context.appText.caption,
              ),
              SizedBox(width: spacing.sm),
              AppTextButton(
                label: l10n.imageSearchContinueLoading,
                onPressed: _loadMoreManually,
                size: AppTextButtonSize.xSmall,
                emphasis: AppTextButtonEmphasis.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _runSearch() {
    _autoLoadNoGrowthStreak = 0;
    _autoLoadHalted = false;
    return _notifier.search(
      filter: _searchState.filterState,
      currentMovieNumber: widget.currentMovieNumber,
    );
  }

  String _resolveStateKey() {
    String? routeLocation;
    try {
      routeLocation = GoRouterState.of(context).uri.toString();
    } catch (_) {
      routeLocation = null;
    }
    if (routeLocation != null && routeLocation.startsWith('/mobile/')) {
      return 'mobile:image-search:$routeLocation';
    }
    if ((widget.fallbackPath ?? '').startsWith('/mobile/')) {
      return 'mobile:image-search:${widget.fallbackPath!}';
    }
    return 'desktop:image-search:${routeLocation ?? widget.fallbackPath ?? desktopImageSearchPath}';
  }

  bool _canAutoLoadMore() {
    final s = _searchState;
    if (!s.hasMore ||
        s.isSearching ||
        s.isLoadingMore ||
        _autoLoadHalted ||
        (s.isLoadMoreFailed && s.items.isNotEmpty)) {
      return false;
    }
    if (s.items.isEmpty) {
      final movieNumber = widget.currentMovieNumber?.trim();
      return s.filterState.currentMovieScope !=
              ImageSearchCurrentMovieScope.all &&
          movieNumber != null &&
          movieNumber.isNotEmpty;
    }
    return true;
  }

  Future<void> _autoLoadMoreForViewport() => _loadMoreAndTrackGrowth(
    onGrowth: () => _autoLoadNoGrowthStreak = 0,
    onNoGrowth: () {
      if (++_autoLoadNoGrowthStreak >= _maxAutoLoadNoGrowthStreak &&
          !_autoLoadHalted) {
        setState(() => _autoLoadHalted = true);
      }
    },
  );

  Future<void> _loadMoreManually() async {
    if (_searchState.isLoadingMore) return;
    await _loadMoreAndTrackGrowth(
      onGrowth: () => setState(() {
        _autoLoadNoGrowthStreak = 0;
        _autoLoadHalted = false;
      }),
    );
  }

  Future<void> _loadMoreAndTrackGrowth({
    required VoidCallback onGrowth,
    VoidCallback? onNoGrowth,
  }) async {
    final baseline = _searchState.items.length;
    await _notifier.loadMore();
    if (!mounted) return;
    if (_searchState.items.length > baseline) {
      onGrowth();
    } else {
      onNoGrowth?.call();
    }
  }
}
