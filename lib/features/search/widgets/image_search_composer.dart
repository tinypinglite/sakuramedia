import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_filter_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 以图搜片顶部查询卡片：图搜/文搜模式切换、选图/输入框、高级筛选入口。
class ImageSearchComposerCard extends ConsumerStatefulWidget {
  const ImageSearchComposerCard({
    super.key,
    required this.scopeKey,
    required this.mobile,
    required this.onRunSearch,
    this.currentMovieNumber,
    this.imagePicker,
  });

  final String scopeKey;
  final bool mobile;
  final Future<void> Function() onRunSearch;
  final String? currentMovieNumber;
  final LocalizedImageSearchFilePicker? imagePicker;

  @override
  ConsumerState<ImageSearchComposerCard> createState() =>
      _ImageSearchComposerCardState();
}

class _ImageSearchComposerCardState
    extends ConsumerState<ImageSearchComposerCard> {
  final _textController = TextEditingController();
  ImageSearchFilterState? _desktopFilterDraft;

  ImageSearchState get _searchState =>
      ref.read(imageSearchProvider(widget.scopeKey));
  ImageSearch get _notifier =>
      ref.read(imageSearchProvider(widget.scopeKey).notifier);

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final searchState = ref.watch(imageSearchProvider(widget.scopeKey));
    final modeSwitch = Container(
      padding: EdgeInsets.all(spacing.xs),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.smBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (kind, label, icon) in [
            (
              ImageSearchInputKind.image,
              l10n.imageSearchModeImage,
              Icons.image_search_outlined,
            ),
            (
              ImageSearchInputKind.text,
              l10n.imageSearchModeText,
              Icons.text_fields_rounded,
            ),
          ])
            AppButton(
              label: label,
              icon: Icon(icon),
              size: AppButtonSize.xSmall,
              variant: AppButtonVariant.secondary,
              isSelected: searchState.inputKind == kind,
              onPressed: () => _notifier.selectInputKind(kind),
            ),
        ],
      ),
    );
    final input = searchState.inputKind == ImageSearchInputKind.image
        ? _buildImageInput(context, searchState)
        : _buildTextInput(context, searchState);
    final filterButton = _buildFilterControl(context, searchState);

    return AppContentCard(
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
          widget.onRunSearch();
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
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.smBorder,
        child: AppInteractiveSurface(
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
      children: [
        ClipRRect(
          borderRadius: context.appRadius.smBorder,
          child: SizedBox(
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
          label: l10n.imageSearchChangeImage,
          icon: const Icon(Icons.image_search_outlined),
          size: AppButtonSize.xSmall,
          onPressed: _pickAndSearchImage,
        ),
        SizedBox(width: spacing.xs),
        AppIconButton(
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
      controller: _textController,
      hintText: l10n.imageSearchTextHint,
      searchButtonTooltip: l10n.imageSearchSearchAction,
      isSearching: searchState.isSearching,
      onSearchTap: _searchText,
      onSubmitted: (_) => _searchText(),
    );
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
    await widget.onRunSearch();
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
      await widget.onRunSearch();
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
    await widget.onRunSearch();
  }
}
