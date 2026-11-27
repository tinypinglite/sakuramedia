import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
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
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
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
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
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
    final draft = ref.read(imageSearchDraftStoreProvider).get(draftId);
    if (platform == AppPlatform.desktop) {
      return ImageSearchContent(
        surfaceColor: context.appColors.surfaceElevated,
        fallbackPath: fallbackPath,
        initialFileName: draft?.fileName,
        initialFileBytes: draft?.bytes,
        initialMimeType: draft?.mimeType,
        currentMovieNumber: currentMovieNumber,
        initialCurrentMovieScope: initialCurrentMovieScope,
        initialInputKind: initialInputKind,
      );
    }
    return MobileImageSearchPage(
      initialFileName: draft?.fileName,
      initialFileBytes: draft?.bytes,
      initialMimeType: draft?.mimeType,
      currentMovieNumber: currentMovieNumber,
      initialCurrentMovieScope: initialCurrentMovieScope,
      initialInputKind: initialInputKind,
    );
  }
}

/// 移动画面搜索入口：复用 [ImageSearchContent] 并将动作与预览切换为移动端形态。
class MobileImageSearchPage extends StatelessWidget {
  const MobileImageSearchPage({
    super.key,
    this.initialFileName,
    this.initialFileBytes,
    this.initialMimeType,
    this.currentMovieNumber,
    this.initialCurrentMovieScope = ImageSearchCurrentMovieScope.all,
    this.initialInputKind = ImageSearchInputKind.image,
  });

  final String? initialFileName;
  final Uint8List? initialFileBytes;
  final String? initialMimeType;
  final String? currentMovieNumber;
  final ImageSearchCurrentMovieScope initialCurrentMovieScope;
  final ImageSearchInputKind initialInputKind;

  @override
  Widget build(BuildContext context) {
    return ImageSearchContent(
      mobile: true,
      surfaceColor: context.appColors.surfaceCard,
      initialFileName: initialFileName,
      initialFileBytes: initialFileBytes,
      initialMimeType: initialMimeType,
      currentMovieNumber: currentMovieNumber,
      initialCurrentMovieScope: initialCurrentMovieScope,
      initialInputKind: initialInputKind,
      imagePicker: (l10n) => pickMobileImageSearchFile(l10n: l10n),
      resultPreviewPresentation: AppAdaptiveModalVariant.drawer,
    );
  }
}

Future<ImageSearchPickedFile?> _defaultImageSearchFilePicker(
  AppLocalizations l10n,
) => pickImageSearchFile(l10n: l10n);

List<ImageSearchResultItemDto> _imageSearchResultPlaceholders({int count = 8}) {
  return List<ImageSearchResultItemDto>.generate(
    count,
    (index) => ImageSearchResultItemDto(
      thumbnailId: index + 1,
      mediaId: 0,
      movieId: 0,
      movieNumber: BoneMock.words(1),
      offsetSeconds: 0,
      score: 0.9,
      image: const MovieImageDto(id: 0, origin: ''),
    ),
    growable: false,
  );
}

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
    this.imagePicker = _defaultImageSearchFilePicker,
    this.onSearchSimilar,
    this.onOpenPlayer,
    this.onOpenMovieDetail,
    this.onOpenActorDetail,
    this.resultPreviewPresentation = AppAdaptiveModalVariant.dialog,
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
  final LocalizedImageSearchFilePicker imagePicker;
  final Future<bool> Function(
    BuildContext context,
    ImageSearchResultItemDto item,
  )?
  onSearchSimilar;
  final void Function(BuildContext context, ImageSearchResultItemDto item)?
  onOpenPlayer;
  final void Function(BuildContext context, ImageSearchResultItemDto item)?
  onOpenMovieDetail;
  final void Function(BuildContext context, int actorId)? onOpenActorDetail;
  final AppAdaptiveModalVariant resultPreviewPresentation;

  @override
  ConsumerState<ImageSearchContent> createState() => _ImageSearchContentState();
}

class _ImageSearchContentState extends ConsumerState<ImageSearchContent> {
  static const int _maxAutoLoadNoGrowthStreak = 2;

  late final ImageSearchScope _scope;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  ImageSearchFilterState? _desktopFilterDraft;
  int _autoLoadNoGrowthStreak = 0;
  bool _autoLoadHalted = false;

  ImageSearchState get _searchState => ref.read(imageSearchProvider(_scope));
  ImageSearch get _notifier => ref.read(imageSearchProvider(_scope).notifier);
  ImageSearchFilterState get _filterState => _searchState.filterState;

  ImageSearchResultActions get _resultActions => ImageSearchResultActions(
    mobile: widget.mobile,
    fallbackPath: widget.fallbackPath,
    resultPreviewPresentation: widget.resultPreviewPresentation,
    onSearchSimilar: widget.onSearchSimilar,
    onOpenPlayer: widget.onOpenPlayer,
    onOpenMovieDetail: widget.onOpenMovieDetail,
    onOpenActorDetail: widget.onOpenActorDetail,
  );

  @override
  void initState() {
    super.initState();
    _scope = ImageSearchScope(_resolveStateKey());
    _scheduleInitialSourceBootstrap(initialize: true);
  }

  @override
  void didUpdateWidget(covariant ImageSearchContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialInputKind != widget.initialInputKind) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifier.selectInputKind(widget.initialInputKind);
      });
    }
    if (oldWidget.initialFileName == widget.initialFileName &&
        oldWidget.initialFileBytes == widget.initialFileBytes &&
        oldWidget.initialMimeType == widget.initialMimeType) {
      return;
    }
    _scheduleInitialSourceBootstrap();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _scheduleInitialSourceBootstrap({bool initialize = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final capabilities = await ref.read(serverCapabilitiesProvider.future);
        if (!mounted || !capabilities.imageSearch) return;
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
      _filterState.copyWith(currentMovieScope: widget.initialCurrentMovieScope),
    );
    _notifier.setSource(
      fileBytes: bytes,
      fileName: fileName,
      mimeType: widget.initialMimeType,
      bootstrappedSourceSignature: signature,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_runSearch());
    });
  }

  Future<void> _handleTopBarRefresh() async {
    if (_searchState.hasSource) {
      await _runSearch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final searchState = ref.watch(imageSearchProvider(_scope));
    final capabilities = ref.watch(serverCapabilitiesProvider);
    if (capabilities.isLoading) {
      return _buildCapabilitiesLoading(context, isMobile: isMobile);
    }
    Future<void> retryCapabilities() async {
      ref.invalidate(serverCapabilitiesProvider);
      _scheduleInitialSourceBootstrap(initialize: true);
    }

    if (capabilities.hasError) {
      return isMobile
          ? AppMobileSectionError(
              title: l10n.imageSearchCapabilitiesLoadFailed,
              message: l10n.imageSearchCapabilitiesLoadFailedMessage,
              onRetry: retryCapabilities,
            )
          : AppSectionError(
              title: l10n.imageSearchCapabilitiesLoadFailed,
              message: l10n.imageSearchCapabilitiesLoadFailedMessage,
              onRetry: retryCapabilities,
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
    final loadMoreFooter = searchState.hasSource
        ? _buildLoadMoreFooter(context, searchState)
        : null;
    return AppPageRefreshScope(
      onRefresh: _handleTopBarRefresh,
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
              key: PageStorageKey<String>('image-search-scroll:${_scope.key}'),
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
                _buildResultSectionSliver(
                  context,
                  searchState,
                  isMobile: isMobile,
                ),
                if (loadMoreFooter != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: spacing.md),
                      child: loadMoreFooter,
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

  Widget _buildCapabilitiesLoading(
    BuildContext context, {
    required bool isMobile,
  }) {
    final spacing = context.appSpacing;
    return AppSkeletonizer(
      enabled: true,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _buildSearchComposer(context, _searchState),
          ),
          SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
          ImageSearchResultSliver(
            items: _imageSearchResultPlaceholders(count: isMobile ? 6 : 8),
            onItemTap: _ignoreResult,
          ),
        ],
      ),
    );
  }

  static void _ignoreResult(ImageSearchResultItemDto _) {}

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
    final searchInput = searchState.inputKind == ImageSearchInputKind.image
        ? _buildImageSearchInput(context, searchState)
        : _buildTextSearchInput(context, searchState);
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
                searchInput,
              ],
            );
          }
          return Row(
            children: [
              modeSwitch,
              SizedBox(width: spacing.md),
              Expanded(child: searchInput),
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
        platform == AppPlatform.mobile ||
        (platform == null &&
            widget.resultPreviewPresentation == AppAdaptiveModalVariant.drawer);
    if (usesMobileFilter) {
      return AppIconButton(
        key: const Key('desktop-image-search-toggle-filter'),
        tooltip: tooltip,
        semanticLabel: l10n.imageSearchAdvancedFilter,
        icon: icon,
        isSelected: hasActiveFilter,
        onPressed: isEnabled
            ? () => unawaited(_openMobileFilterDrawer())
            : null,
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
        onSelectActors: () => unawaited(_selectDesktopActors()),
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
          unawaited(_runSearch());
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

  Widget _buildImageSearchInput(
    BuildContext context,
    ImageSearchState searchState,
  ) {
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

  Widget _buildTextSearchInput(
    BuildContext context,
    ImageSearchState searchState,
  ) {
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

  Widget _buildResultSectionSliver(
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
          items: _imageSearchResultPlaceholders(count: isMobile ? 6 : 8),
          onItemTap: _ignoreResult,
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
          onRetry: () => unawaited(_runSearch()),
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

    final actions = _resultActions;
    return ImageSearchResultSliver(
      items: searchState.items,
      onItemTap: (item) =>
          unawaited(actions.openPreviewDialog(context, ref, item)),
      onItemMenuRequested: (item, pos) =>
          unawaited(actions.showContextMenu(context, ref, item, pos)),
      onItemSearchSimilar: (item) =>
          unawaited(actions.searchSimilar(context, item)),
      onItemSaveToLocal: (item) =>
          unawaited(actions.saveToLocal(context, ref, item)),
      onItemPlay: (item) => actions.openPlayer(context, item),
      onItemMovieDetail: (item) => actions.openMovieDetail(context, item),
    );
  }

  Widget? _buildLoadMoreFooter(
    BuildContext context,
    ImageSearchState searchState,
  ) {
    if (searchState.items.isEmpty) return null;
    final hasLoadMoreError = searchState.isLoadMoreFailed;
    if (searchState.isLoadingMore || hasLoadMoreError) {
      return AppPagedLoadMoreFooter(
        isLoading: searchState.isLoadingMore,
        errorMessage: hasLoadMoreError ? searchState.errorMessage : null,
        retryKey: const Key('image-search-load-more-retry'),
        onRetry: () => unawaited(_notifier.loadMore()),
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
      filter: _filterState,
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
    final location =
        routeLocation ?? widget.fallbackPath ?? desktopImageSearchPath;
    return 'desktop:image-search:$location';
  }

  bool _canAutoLoadMore() {
    final searchState = _searchState;
    final hasLoadMoreError =
        searchState.isLoadMoreFailed && searchState.items.isNotEmpty;
    if (!searchState.hasMore ||
        searchState.isSearching ||
        searchState.isLoadingMore ||
        _autoLoadHalted ||
        hasLoadMoreError) {
      return false;
    }
    if (searchState.items.isEmpty) {
      final currentMovieNumber = widget.currentMovieNumber?.trim();
      return _filterState.currentMovieScope !=
              ImageSearchCurrentMovieScope.all &&
          currentMovieNumber != null &&
          currentMovieNumber.isNotEmpty;
    }
    return true;
  }

  Future<void> _autoLoadMoreForViewport() async {
    final baseline = _searchState.items.length;
    await _notifier.loadMore();
    if (!mounted) return;
    if (_searchState.items.length > baseline) {
      _autoLoadNoGrowthStreak = 0;
    } else {
      _autoLoadNoGrowthStreak += 1;
      if (_autoLoadNoGrowthStreak >= _maxAutoLoadNoGrowthStreak &&
          !_autoLoadHalted) {
        setState(() => _autoLoadHalted = true);
      }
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
      initialFilter: _filterState,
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
    if (_searchState.subscribedActorsErrorMessage case final errorMessage?) {
      showToast(errorMessage, tone: AppToastTone.error);
      return null;
    }
    return _searchState.subscribedActors;
  }

  Future<void> _selectDesktopActors() async {
    final actors = await _loadSubscribedActors();
    if (!mounted || actors == null) return;
    final draft = _desktopFilterDraft ?? _filterState;
    await showActorSelectorDialog(
      context,
      actors: actors,
      initialSelectedActors: draft.selectedActors,
      onSelectionChanged: (selectedActors) {
        if (!mounted) return;
        setState(() {
          _desktopFilterDraft = (_desktopFilterDraft ?? _filterState).copyWith(
            selectedActors: selectedActors,
          );
        });
      },
    );
  }

  Future<void> _pickAndSearchImage() async {
    try {
      final pickedFile = await widget.imagePicker(AppLocalizations.of(context));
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
        showToast(
          AppLocalizations.of(context).imageSearchPickImageFailed,
          tone: AppToastTone.error,
        );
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
