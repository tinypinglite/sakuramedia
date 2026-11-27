import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_back_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_desktop_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';

const double _imageSearchFilterDrawerMaxHeightFactor = 0.72;

Future<ImageSearchFilterState?> showMobileImageSearchFilterDrawer(
  BuildContext context, {
  required ImageSearchFilterState initialFilter,
  required Future<List<ActorListItemDto>?> Function() loadActors,
  required bool isSearching,
  String? currentMovieNumber,
}) {
  return showAppBottomDrawer<ImageSearchFilterState>(
    context: context,
    drawerKey: const Key('mobile-image-search-filter-drawer'),
    maxHeightFactor: _imageSearchFilterDrawerMaxHeightFactor,
    builder: (_) => _MobileImageSearchFilterDrawer(
      initialFilter: initialFilter,
      currentMovieNumber: currentMovieNumber,
      loadActors: loadActors,
      isSearching: isSearching,
    ),
  );
}

class _MobileImageSearchFilterDrawer extends StatefulWidget {
  const _MobileImageSearchFilterDrawer({
    required this.initialFilter,
    required this.loadActors,
    required this.isSearching,
    this.currentMovieNumber,
  });

  final ImageSearchFilterState initialFilter;
  final Future<List<ActorListItemDto>?> Function() loadActors;
  final bool isSearching;
  final String? currentMovieNumber;

  @override
  State<_MobileImageSearchFilterDrawer> createState() =>
      _MobileImageSearchFilterDrawerState();
}

class _MobileImageSearchFilterDrawerState
    extends State<_MobileImageSearchFilterDrawer> {
  late ImageSearchFilterState _draft;
  List<ActorListItemDto> _actors = const <ActorListItemDto>[];
  bool _isLoadingActors = false;
  bool _isSelectingActors = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilter;
  }

  @override
  Widget build(BuildContext context) {
    if (_isSelectingActors) {
      return ImageSearchActorSelectorBody(
        actors: _actors,
        initialSelectedActors: _draft.selectedActors,
        isBottomDrawer: true,
        onBack: () => setState(() => _isSelectingActors = false),
        onSelectionChanged: (selectedActors) => setState(
          () => _draft = _draft.copyWith(selectedActors: selectedActors),
        ),
      );
    }

    return AppMobileFilterDrawerScaffold(
      scrollViewKey: const Key('mobile-image-search-filter-scroll-view'),
      footer: ImageSearchFilterFooter(
        filterState: _draft,
        isSearching: widget.isSearching,
        onReset: () => setState(() {
          _draft = const ImageSearchFilterState();
        }),
        onApply: () => Navigator.of(context).pop(_draft),
      ),
      child: ImageSearchFilterPanel(
        key: const Key('mobile-image-search-filter-panel'),
        filterState: _draft,
        currentMovieNumber: widget.currentMovieNumber,
        isLoadingActors: _isLoadingActors,
        onChanged: (filter) => setState(() => _draft = filter),
        onSelectActors: _openActorSelector,
      ),
    );
  }

  Future<void> _openActorSelector() async {
    setState(() => _isLoadingActors = true);
    final actors = await widget.loadActors();
    if (!mounted) return;
    setState(() {
      _isLoadingActors = false;
      if (actors != null) {
        _actors = actors;
        _isSelectingActors = true;
      }
    });
  }
}

class ImageSearchFilterPanel extends StatelessWidget {
  const ImageSearchFilterPanel({
    super.key,
    required this.filterState,
    required this.onChanged,
    required this.onSelectActors,
    this.currentMovieNumber,
    this.isLoadingActors = false,
  });

  final ImageSearchFilterState filterState;
  final ValueChanged<ImageSearchFilterState> onChanged;
  final VoidCallback onSelectActors;
  final String? currentMovieNumber;
  final bool isLoadingActors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final hasCurrentMovie =
        currentMovieNumber != null && currentMovieNumber!.trim().isNotEmpty;

    return Column(
      key: const Key('image-search-filter-sections'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterChoiceSection<ImageSearchTarget>(
          title: l10n.imageSearchMaterialTitle,
          items: [
            for (final target in ImageSearchTarget.values)
              AppSegmentedItem<ImageSearchTarget>(
                value: target,
                label: target.label(l10n),
                key: Key('image-search-filter-target-${target.name}'),
              ),
          ],
          selected: filterState.searchTarget,
          onChanged: (target) =>
              onChanged(filterState.copyWith(searchTarget: target)),
        ),
        if (hasCurrentMovie) ...[
          SizedBox(height: spacing.md),
          AppFilterChoiceSection<ImageSearchCurrentMovieScope>(
            title: l10n.imageSearchMovieScopeTitle,
            items: [
              for (final scope in ImageSearchCurrentMovieScope.values)
                AppSegmentedItem<ImageSearchCurrentMovieScope>(
                  value: scope,
                  label: scope.label(l10n),
                  key: Key('image-search-filter-movie-${scope.name}'),
                ),
            ],
            selected: filterState.currentMovieScope,
            onChanged: (scope) =>
                onChanged(filterState.copyWith(currentMovieScope: scope)),
          ),
        ],
        SizedBox(height: spacing.md),
        AppFilterChoiceSection<ImageSearchActorFilterMode>(
          title: l10n.imageSearchActorScopeTitle,
          items: [
            for (final mode in ImageSearchActorFilterMode.values)
              AppSegmentedItem<ImageSearchActorFilterMode>(
                value: mode,
                label: mode.label(l10n),
                key: Key('image-search-filter-actor-${mode.name}'),
              ),
          ],
          selected: filterState.actorFilterMode,
          onChanged: (mode) =>
              onChanged(filterState.copyWith(actorFilterMode: mode)),
        ),
        if (filterState.requiresActorSelection) ...[
          SizedBox(height: spacing.md),
          AppButton(
            key: const Key('image-search-filter-select-actors'),
            label: filterState.selectedActors.isEmpty
                ? l10n.imageSearchSelectSubscribedActors
                : l10n.imageSearchSelectedActorsCount(
                    filterState.selectedActors.length,
                  ),
            icon: const Icon(Icons.groups_2_outlined),
            trailingIcon: const Icon(Icons.chevron_right_rounded),
            size: AppButtonSize.small,
            variant: AppButtonVariant.secondary,
            isLoading: isLoadingActors,
            onPressed: isLoadingActors ? null : onSelectActors,
          ),
          if (filterState.selectedActors.isEmpty) ...[
            SizedBox(height: spacing.xs),
            Text(
              l10n.imageSearchSelectAtLeastOneActor,
              style: context.appText.captionError,
            ),
          ],
        ],
      ],
    );
  }
}

class ImageSearchFilterFooter extends StatelessWidget {
  const ImageSearchFilterFooter({
    super.key,
    required this.filterState,
    required this.onReset,
    required this.onApply,
    this.isSearching = false,
  });

  final ImageSearchFilterState filterState;
  final VoidCallback onReset;
  final VoidCallback onApply;
  final bool isSearching;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        AppButton(
          key: const Key('image-search-filter-reset'),
          label: l10n.imageSearchReset,
          size: AppButtonSize.xSmall,
          variant: AppButtonVariant.secondary,
          onPressed: filterState.isDefault ? null : onReset,
        ),
        const Spacer(),
        AppButton(
          key: const Key('image-search-filter-apply'),
          label: l10n.imageSearchApplyAndSearch,
          icon: const Icon(Icons.search_rounded),
          size: AppButtonSize.small,
          variant: AppButtonVariant.primary,
          isLoading: isSearching,
          onPressed:
              isSearching ||
                  (filterState.requiresActorSelection &&
                      filterState.selectedActors.isEmpty)
              ? null
              : onApply,
        ),
      ],
    );
  }
}

/// 桌面端以图搜图「选择女优」弹窗。
Future<void> showActorSelectorDialog(
  BuildContext context, {
  required List<ActorListItemDto> actors,
  required List<ActorListItemDto> initialSelectedActors,
  required ValueChanged<List<ActorListItemDto>> onSelectionChanged,
}) {
  return showAppDialog<void>(
    context: context,
    builder: (_) => AppDesktopDialog(
      dialogKey: const Key('image-search-actor-picker-dialog'),
      width: context.appComponentTokens.playlistDialogWidth,
      closeButtonKey: const Key('image-search-actor-close-button'),
      child: ImageSearchActorSelectorBody(
        actors: actors,
        initialSelectedActors: initialSelectedActors,
        onSelectionChanged: onSelectionChanged,
      ),
    ),
  );
}

class ImageSearchActorSelectorBody extends StatefulWidget {
  const ImageSearchActorSelectorBody({
    super.key,
    required this.actors,
    required this.initialSelectedActors,
    required this.onSelectionChanged,
    this.isBottomDrawer = false,
    this.onBack,
  });

  final List<ActorListItemDto> actors;
  final List<ActorListItemDto> initialSelectedActors;
  final ValueChanged<List<ActorListItemDto>> onSelectionChanged;
  final bool isBottomDrawer;
  final VoidCallback? onBack;

  @override
  State<ImageSearchActorSelectorBody> createState() =>
      _ImageSearchActorSelectorBodyState();
}

class _ImageSearchActorSelectorBodyState
    extends State<ImageSearchActorSelectorBody> {
  final ScrollController _scrollController = ScrollController();
  late final Set<int> _selectedActorIds;

  @override
  void initState() {
    super.initState();
    _selectedActorIds = widget.initialSelectedActors
        .map((actor) => actor.id)
        .toSet();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final list = widget.actors.isEmpty
        ? AppPickerIosState(message: l10n.imageSearchNoSubscribedActors)
        : SingleChildScrollView(
            key: const Key('image-search-actor-list'),
            controller: _scrollController,
            child: AppPickerIosSection(
              dividerIndent: 68,
              header: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.commonSelectedCount(_selectedActorIds.length),
                      key: const Key('image-search-actor-selected-count'),
                      style: context.appText.captionMuted,
                    ),
                  ),
                  AppPickerIosActionButton(
                    key: const Key('image-search-actor-clear-button'),
                    label: l10n.imageSearchClearSelection,
                    onPressed: _selectedActorIds.isEmpty
                        ? null
                        : _clearSelection,
                  ),
                ],
              ),
              children: [
                for (final actor in widget.actors)
                  AppPickerIosRow(
                    selected: _selectedActorIds.contains(actor.id),
                    showCheckmark: true,
                    onTap: () => _toggleActor(actor),
                    title: actor.displayName,
                    leading: ActorAvatar(
                      imageUrl: actor.profileImage?.origin,
                      size: context.appComponentTokens.iconSize2xl,
                      placeholderKey: Key(
                        'image-search-actor-avatar-placeholder-${actor.id}',
                      ),
                    ),
                    optionKey: Key('image-search-actor-option-${actor.id}'),
                  ),
              ],
            ),
          );
    final body = widget.isBottomDrawer && widget.actors.isNotEmpty
        ? AppBottomDrawerScrollRegion(
            controller: _scrollController,
            builder: (context, controller) => list,
          )
        : list;

    return Column(
      mainAxisSize: widget.isBottomDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.onBack != null) ...[
          AppBackButton(
            key: const Key('image-search-actor-back-button'),
            size: AppBackButtonSize.touch,
            onPressed: widget.onBack!,
          ),
          SizedBox(height: spacing.sm),
        ],
        if (!widget.isBottomDrawer) SizedBox(height: spacing.lg),
        AppPickerListFrame(isDrawer: widget.isBottomDrawer, child: body),
      ],
    );
  }

  void _toggleActor(ActorListItemDto actor) {
    setState(() {
      if (!_selectedActorIds.remove(actor.id)) {
        _selectedActorIds.add(actor.id);
      }
    });
    _notifySelectionChanged();
  }

  void _clearSelection() {
    setState(_selectedActorIds.clear);
    _notifySelectionChanged();
  }

  void _notifySelectionChanged() {
    widget.onSelectionChanged(
      widget.actors
          .where((actor) => _selectedActorIds.contains(actor.id))
          .toList(growable: false),
    );
  }
}
