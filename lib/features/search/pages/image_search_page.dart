import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/features/search/data/image_search_dto.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_filter_panel.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_actions.dart';
import 'package:sakuramedia/features/search/widgets/image_search_result_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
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

List<ImageSearchResultItemDto> _resultPlaceholders({int count = 8}) =>
    List.generate(
      count,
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
  final _textController = TextEditingController();
  ImageSearchFilterState? _desktopFilterDraft;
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
    _textController.dispose();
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
            SliverToBoxAdapter(
              child: _buildSearchComposer(context, searchState),
            ),
            SliverToBoxAdapter(child: SizedBox(height: context.appSpacing.md)),
            ImageSearchResultSliver(
              items: _resultPlaceholders(count: isMobile ? 6 : 8),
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
      return AppEmptyState(
        icon: Icons.image_search_outlined,
        title: l10n.imageSearchDisabledTitle,
        message: isMobile
            ? l10n.imageSearchDisabledMessageMobile
            : l10n.imageSearchDisabledMessageDesktop,
        onRetry: () => ref.invalidate(serverCapabilitiesProvider),
        retryLabel: l10n.imageSearchRecheck,
      );
    }

    final spacing = context.appSpacing;
    final footer = searchState.hasSource
        ? _buildLoadMoreFooter(context, searchState)
        : null;
    return AppPageRefreshScope(
      onRefresh: () async {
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
                SliverToBoxAdapter(
                  child: _buildSearchComposer(context, searchState),
                ),
                if (searchState.inputKind == ImageSearchInputKind.image &&
                    searchState.hasSource &&
                    searchState.isPreviewExpanded) ...[
                  SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
                  SliverToBoxAdapter(
                    child: AppContentCard(
                      key: const Key('desktop-image-search-preview-panel'),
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

  Widget _buildSearchComposer(
    BuildContext context,
    ImageSearchState searchState,
  ) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final modeSwitch = Container(
      key: const Key('image-search-mode-switch'),
      padding: EdgeInsets.all(spacing.xs),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.smBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(
            key: const Key('image-search-mode-image'),
            label: l10n.imageSearchModeImage,
            icon: const Icon(Icons.image_search_outlined),
            size: AppButtonSize.xSmall,
            variant: AppButtonVariant.secondary,
            isSelected: searchState.inputKind == ImageSearchInputKind.image,
            onPressed: () =>
                _notifier.selectInputKind(ImageSearchInputKind.image),
          ),
          AppButton(
            key: const Key('image-search-mode-text'),
            label: l10n.imageSearchModeText,
            icon: const Icon(Icons.text_fields_rounded),
            size: AppButtonSize.xSmall,
            variant: AppButtonVariant.secondary,
            isSelected: searchState.inputKind == ImageSearchInputKind.text,
            onPressed: () =>
                _notifier.selectInputKind(ImageSearchInputKind.text),
          ),
        ],
      ),
    );
    final input = searchState.inputKind == ImageSearchInputKind.image
        ? _buildImageInput(context, searchState)
        : _buildTextInput(context, searchState);
    final filterButton = _buildFilterControl(context, searchState);

    return AppContentCard(
      key: const Key('desktop-image-search-source-card'),
      title: null,
      padding: EdgeInsets.all(spacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < context.appLayoutTokens.dialogWidthSm) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [modeSwitch, const Spacer(), filterButton]),
                SizedBox(height: spacing.md),
                input,
              ],
            );
          }
          return Row(
            children: [
              modeSwitch,
              SizedBox(width: spacing.md),
              Expanded(child: input),
              SizedBox(width: spacing.sm),
              filterButton,
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterControl(
    BuildContext context,
    ImageSearchState searchState,
  ) {
    final l10n = AppLocalizations.of(context);
    final isBusy =
        searchState.isSearching || searchState.isResolvingActorMovieIds;
    final isEnabled = searchState.hasSource && !isBusy;
    final hasActiveFilter = !searchState.filterState.isDefault;
    final icon = hasActiveFilter
        ? Badge(
            backgroundColor: Theme.of(context).colorScheme.primary,
            smallSize: context.appSpacing.sm,
            child: const Icon(Icons.tune_rounded),
          )
        : const Icon(Icons.tune_rounded);
    final tooltip = isEnabled
        ? l10n.imageSearchAdvancedFilter
        : l10n.imageSearchFilterDisabledHint;

    final platform = AppPlatformScope.maybeOf(context);
    final usesMobileFilter =
        platform == AppPlatform.mobile || (platform == null && widget.mobile);
    if (usesMobileFilter) {
      return AppIconButton(
        key: const Key('desktop-image-search-toggle-filter'),
        tooltip: tooltip,
        semanticLabel: l10n.imageSearchAdvancedFilter,
        icon: icon,
        isSelected: hasActiveFilter,
        onPressed: isEnabled ? _openMobileFilterDrawer : null,
      );
    }

    final draft = _desktopFilterDraft ?? searchState.filterState;
    return AppGlassFilterPopover(
      key: const Key('desktop-image-search-filter-control'),
      panelKey: const Key('desktop-image-search-filter-panel'),
      scrollViewKey: const Key('desktop-image-search-filter-scroll-view'),
      scrollable: true,
      enabled: isEnabled,
      onOpened: () => setState(() {
        _desktopFilterDraft = searchState.filterState;
      }),
      panelBuilder: (_) => ImageSearchFilterPanel(
        filterState: draft,
        currentMovieNumber: widget.currentMovieNumber,
        onChanged: (filter) => setState(() => _desktopFilterDraft = filter),
        onSelectActors: _selectDesktopActors,
      ),
      footerBuilder: (context, close) => ImageSearchFilterFooter(
        filterState: draft,
        isSearching: isBusy,
        onReset: () => setState(
          () => _desktopFilterDraft = const ImageSearchFilterState(),
        ),
        onApply: () {
          close();
          _notifier.updateFilter(draft);
          _runSearch();
        },
      ),
      triggerBuilder: (context, toggle) => AppIconButton(
        key: const Key('desktop-image-search-toggle-filter'),
        tooltip: tooltip,
        semanticLabel: l10n.imageSearchAdvancedFilter,
        icon: icon,
        isSelected: hasActiveFilter,
        onPressed: isEnabled ? toggle : null,
      ),
    );
  }

  Widget _buildImageInput(BuildContext context, ImageSearchState searchState) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    if (!searchState.hasSource) {
      return Material(
        key: const Key('image-search-image-empty-input'),
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.smBorder,
        child: AppInteractiveSurface(
          key: const Key('desktop-image-search-empty-select-button'),
          onTap: _pickAndSearchImage,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: context.appComponentTokens.iconSizeSm,
                  color: context.appTextPalette.secondary,
                ),
                SizedBox(width: spacing.sm),
                Text(
                  l10n.imageSearchPickImage,
                  style: context.appText.bodySoft,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final previewLabel = searchState.isPreviewExpanded
        ? l10n.imageSearchCollapsePreview
        : l10n.imageSearchExpandPreview;
    return Row(
      key: const Key('desktop-image-search-toolbar-group'),
      children: [
        ClipRRect(
          borderRadius: context.appRadius.smBorder,
          child: SizedBox(
            key: const Key('desktop-image-search-source-thumbnail'),
            width: context.appComponentTokens.iconSize4xl * 2,
            child: MoviePlotThumbnail(
              imageProvider: MemoryImage(searchState.fileBytes!),
              maxHeight: context.appComponentTokens.iconSize4xl,
              fit: BoxFit.cover,
              borderRadius: context.appRadius.smBorder,
            ),
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: Text(
            searchState.fileName ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.caption,
          ),
        ),
        SizedBox(width: spacing.sm),
        AppButton(
          key: const Key('desktop-image-search-change-image'),
          label: l10n.imageSearchChangeImage,
          icon: const Icon(Icons.image_search_outlined),
          size: AppButtonSize.xSmall,
          onPressed: _pickAndSearchImage,
        ),
        SizedBox(width: spacing.xs),
        AppIconButton(
          key: const Key('desktop-image-search-toggle-preview'),
          tooltip: previewLabel,
          semanticLabel: previewLabel,
          size: AppIconButtonSize.mini,
          icon: Icon(
            searchState.isPreviewExpanded
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
          ),
          onPressed: _notifier.togglePreviewExpanded,
        ),
      ],
    );
  }

  Widget _buildTextInput(BuildContext context, ImageSearchState searchState) {
    final textQuery = searchState.textQuery;
    if (textQuery != null &&
        textQuery.isNotEmpty &&
        _textController.text != textQuery) {
      _textController.text = textQuery;
    }
    final l10n = AppLocalizations.of(context);
    return CatalogSearchField(
      fieldKey: const Key('image-search-text-source-field'),
      searchButtonKey: const Key('image-search-text-source-search-button'),
      controller: _textController,
      hintText: l10n.imageSearchTextHint,
      searchButtonTooltip: l10n.imageSearchSearchAction,
      isSearching: searchState.isSearching,
      onSearchTap: _searchText,
      onSubmitted: (_) => _searchText(),
    );
  }

  Widget _buildResultSliver(
    BuildContext context,
    ImageSearchState searchState, {
    required bool isMobile,
  }) {
    if (!searchState.hasSource) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    if (searchState.isSearching && searchState.items.isEmpty) {
      return AppSkeletonizer.sliver(
        enabled: true,
        child: ImageSearchResultSliver(
          key: const Key('desktop-image-search-loading-indicator'),
          items: _resultPlaceholders(count: isMobile ? 6 : 8),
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
          retryKey: const Key('image-search-initial-error-retry'),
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
        retryKey: const Key('image-search-load-more-retry'),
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

  Future<void> _autoLoadMoreForViewport() async {
    final baseline = _searchState.items.length;
    await _notifier.loadMore();
    if (!mounted) return;
    if (_searchState.items.length > baseline) {
      _autoLoadNoGrowthStreak = 0;
    } else if (++_autoLoadNoGrowthStreak >= _maxAutoLoadNoGrowthStreak &&
        !_autoLoadHalted) {
      setState(() => _autoLoadHalted = true);
    }
  }

  Future<void> _loadMoreManually() async {
    if (_searchState.isLoadingMore) return;
    final baseline = _searchState.items.length;
    await _notifier.loadMore();
    if (!mounted) return;
    if (_searchState.items.length > baseline) {
      setState(() {
        _autoLoadNoGrowthStreak = 0;
        _autoLoadHalted = false;
      });
    }
  }

  Future<void> _openMobileFilterDrawer() async {
    final filter = await showMobileImageSearchFilterDrawer(
      context,
      initialFilter: _searchState.filterState,
      currentMovieNumber: widget.currentMovieNumber,
      isSearching:
          _searchState.isSearching || _searchState.isResolvingActorMovieIds,
      loadActors: _loadSubscribedActors,
    );
    if (!mounted || filter == null) return;
    _notifier.updateFilter(filter);
    await _runSearch();
  }

  Future<List<ActorListItemDto>?> _loadSubscribedActors() async {
    await _notifier.ensureSubscribedActorsLoaded();
    if (!mounted) return null;
    if (_searchState.subscribedActorsErrorMessage case final error?) {
      showToast(error, tone: AppToastTone.error);
      return null;
    }
    return _searchState.subscribedActors;
  }

  Future<void> _selectDesktopActors() async {
    final actors = await _loadSubscribedActors();
    if (!mounted || actors == null) return;
    final draft = _desktopFilterDraft ?? _searchState.filterState;
    await showActorSelectorDialog(
      context,
      actors: actors,
      initialSelectedActors: draft.selectedActors,
      onSelectionChanged: (selected) {
        if (!mounted) return;
        setState(() {
          _desktopFilterDraft =
              (_desktopFilterDraft ?? _searchState.filterState).copyWith(
                selectedActors: selected,
              );
        });
      },
    );
  }

  Future<void> _pickAndSearchImage() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picker =
          widget.imagePicker ??
          (widget.mobile
              ? (AppLocalizations l) => pickMobileImageSearchFile(l10n: l)
              : (AppLocalizations l) => pickImageSearchFile(l10n: l));
      final pickedFile = await picker(l10n);
      if (pickedFile == null || !mounted) return;
      _notifier.setSource(
        fileBytes: pickedFile.bytes,
        fileName: pickedFile.fileName,
        mimeType: pickedFile.mimeType,
      );
      await _runSearch();
    } on ImageSearchFilePickerException catch (error) {
      if (mounted) showToast(error.message, tone: AppToastTone.error);
    } catch (_) {
      if (mounted) {
        showToast(l10n.imageSearchPickImageFailed, tone: AppToastTone.error);
      }
    }
  }

  Future<void> _searchText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      showToast(
        AppLocalizations.of(context).imageSearchTextRequired,
        tone: AppToastTone.warning,
      );
      return;
    }
    _notifier.setTextSource(text);
    await _runSearch();
  }
}
