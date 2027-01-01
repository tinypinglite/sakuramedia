import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/duplicate_media_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_file_group_card.dart';
import 'package:sakuramedia/features/media/widgets/media_group_batch_selection.dart';
import 'package:sakuramedia/features/media/widgets/media_group_filter_header.dart';
import 'package:sakuramedia/features/media/widgets/media_placeholders.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_chips.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

class DuplicateMediaSection extends ConsumerStatefulWidget {
  const DuplicateMediaSection({
    super.key,
    required this.scrollController,
    required this.kind,
    required this.onKindChanged,
    required this.mobile,
    required this.onRefresh,
    this.refreshError,
    required this.onOpenVideoCollectionDetail,
    this.onOpenMovieDetail,
  });

  final ScrollController scrollController;
  final MediaListItemKind kind;
  final ValueChanged<MediaListItemKind> onKindChanged;
  final bool mobile;
  final Future<void> Function() onRefresh;
  final String? refreshError;
  final void Function(BuildContext context, int collectionId)
  onOpenVideoCollectionDetail;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;

  @override
  ConsumerState<DuplicateMediaSection> createState() =>
      _DuplicateMediaSectionState();
}

class _DuplicateMediaSectionState extends ConsumerState<DuplicateMediaSection> {
  late final MediaGroupBatchSelectionController<DuplicateMediaGroupDto>
  _selection;
  late final ValueNotifier<MediaListItemKind> _selectedKind =
      ValueNotifier<MediaListItemKind>(widget.kind);

  @override
  void initState() {
    super.initState();
    _selection = MediaGroupBatchSelectionController<DuplicateMediaGroupDto>(
      currentGroups: () =>
          ref.read(duplicateMediaProvider(widget.kind)).value?.items ??
          const [],
      itemsOf: (group) => group.mediaItems,
    )..addListener(_onSelectionChanged);
  }

  @override
  void didUpdateWidget(covariant DuplicateMediaSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind && _selectedKind.value != widget.kind) {
      _selectedKind.value = widget.kind;
    }
  }

  @override
  void dispose() {
    _selectedKind.dispose();
    _selection
      ..removeListener(_onSelectionChanged)
      ..dispose();
    super.dispose();
  }

  void _onSelectionChanged() => setState(() {});

  void _applyKind(MediaListItemKind next) {
    setState(() => _selectedKind.value = next);
    _selection.exitSelection();
    widget.onKindChanged(next);
  }

  Widget _filterSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<MediaListItemKind>(
      valueListenable: _selectedKind,
      builder: (context, selected, _) =>
          AppFilterChoiceSection<MediaListItemKind>(
            title: l10n.mediaListDuplicateKindTitle,
            items: <AppSegmentedItem<MediaListItemKind>>[
              for (final option in const [
                MediaListItemKind.jav,
                MediaListItemKind.video,
              ])
                AppSegmentedItem(
                  value: option,
                  label: option.labelWith(l10n: l10n),
                ),
            ],
            selected: selected,
            onChanged: _applyKind,
          ),
    );
  }

  Widget _filterFooter(BuildContext context) =>
      ValueListenableBuilder<MediaListItemKind>(
        valueListenable: _selectedKind,
        builder: (context, selected, _) => AppGlassFilterFooter(
          isDefault: selected == MediaListItemKind.jav,
          onReset: () => _applyKind(MediaListItemKind.jav),
        ),
      );

  Future<void> _deleteSelected(List<DuplicateMediaGroupDto> groups) {
    final l10n = AppLocalizations.of(context);
    return _selection.deleteSelected(
      context: context,
      ref: ref,
      groups: groups,
      confirmTitle: l10n.mediaListDuplicateBatchDeleteTitle,
      confirmMessage: l10n.mediaListDuplicateBatchDeleteMessage,
      changedMessage: l10n.mediaListDuplicateChanged,
    );
  }

  Future<void> _deleteMedia(
    DuplicateMediaGroupDto group,
    MediaListItemDto item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final remainingCount = group.mediaItems.length - 1;
    final remainingHint = remainingCount >= 2
        ? l10n.mediaListDuplicateRemainingHint(remainingCount)
        : l10n.mediaListDuplicateNoLongerHint;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaListDuplicateDeleteTitle,
      message: l10n.mediaListDuplicateDeleteMessage(
        item.fileName,
        remainingHint,
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
      onConfirm: () => ref
          .read(duplicateMediaProvider(widget.kind).notifier)
          .deleteDuplicateMedia(mediaId: item.id),
      failureFallback: l10n.mediaListDuplicateDeleteFailed,
    );
    if (confirmed && mounted) {
      showToast(l10n.mediaListDuplicateDeleted, tone: AppToastTone.success);
    }
  }

  Widget _buildGroup(BuildContext context, DuplicateMediaGroupDto group) {
    if (group.mediaItems.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final onOpenMovieDetail = widget.onOpenMovieDetail;
    final first = group.mediaItems.first;
    final firstMovieNumber = first.javMovieNumber;
    return MediaFileGroupCard(
      items: group.mediaItems,
      countLabel: l10n.mediaListDuplicateCopiesCount(group.mediaCount),
      deleteLabel: l10n.mediaListDuplicateDeleteItem,
      mobile: widget.mobile,
      onOpen: firstMovieNumber != null && onOpenMovieDetail != null
          ? () => onOpenMovieDetail(context, firstMovieNumber)
          : null,
      onDelete: (item) => _deleteMedia(group, item),
      selectedIds: _selection.selectionMode ? _selection.selectedIds : null,
      onToggle: _selection.toggle,
      itemSupplement: (item) {
        final headingDiffers =
            item.displayHeading(l10n) != first.displayHeading(l10n);
        final showCollections = item.isVideo && item.collections.isNotEmpty;
        if (!headingDiffers && !showCollections) return null;
        final itemMovieNumber = item.javMovieNumber;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (headingDiffers)
              if (itemMovieNumber != null && onOpenMovieDetail != null)
                AppTextButton(
                  label: item.displayHeading(l10n),
                  size: AppTextButtonSize.xxSmall,
                  onPressed: () => onOpenMovieDetail(context, itemMovieNumber),
                )
              else
                Text(
                  item.displayHeading(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMid,
                ),
            if (headingDiffers && showCollections) SizedBox(width: spacing.sm),
            if (showCollections)
              VideoCollectionChips(
                collections: item.collections,
                onCollectionTap: (collection) =>
                    widget.onOpenVideoCollectionDetail(context, collection.id),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kind = widget.kind;
    final mobile = widget.mobile;
    final provider = duplicateMediaProvider(kind);
    final asyncState = ref.watch(
      provider.select(
        (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
      ),
    );
    final header = ref.watch(
      provider.select(
        (asyncValue) => (
          total: asyncValue.value?.total ?? 0,
          isInitialLoading: asyncValue.isLoading && !asyncValue.hasValue,
        ),
      ),
    );
    final groups = asyncState.value?.items ?? const <DuplicateMediaGroupDto>[];
    final selectedCount = _selection.selectedItems(groups).length;

    final content = AppFixedHeaderLayout(
      header: _selection.selectionMode
          ? _selection.buildHeader(
              context,
              mobile: mobile,
              selectedCount: selectedCount,
              onDeleteSelected: () => _deleteSelected(groups),
            )
          : MediaGroupFilterHeader(
              mobile: mobile,
              totalLabel: l10n.mediaListTotalGroups(header.total),
              filterLabel: _selectedKind.value.labelWith(l10n: l10n),
              isFilterActive: _selectedKind.value != MediaListItemKind.jav,
              desktopLeading: AppGlassSegmentedStrip<MediaListItemKind>(
                items: <AppSegmentedItem<MediaListItemKind>>[
                  for (final option in const [
                    MediaListItemKind.jav,
                    MediaListItemKind.video,
                  ])
                    AppSegmentedItem(
                      value: option,
                      label: option.labelWith(l10n: l10n),
                    ),
                ],
                selected: _selectedKind.value,
                onChanged: _applyKind,
              ),
              filterPanelBuilder: _filterSection,
              filterFooterBuilder: _filterFooter,
              onSelect: groups.isEmpty ? null : _selection.enterSelection,
              onRefresh: widget.onRefresh,
              isRefreshing: header.isInitialLoading,
              refreshLabel: header.isInitialLoading
                  ? l10n.mediaListRefreshing
                  : l10n.commonRefresh,
              refreshError: widget.refreshError,
            ),
      headerBottomSpacing: context.appSpacing.lg,
      child: CustomScrollView(
        controller: widget.scrollController,
        slivers: mediaGroupPagedSlivers<DuplicateMediaGroupDto>(
          context: context,
          description: _selection.selectionMode
              ? l10n.mediaListDuplicateSelectionHint
              : l10n.mediaListDuplicateDescription,
          asyncState: asyncState,
          skeletonItems: duplicateMediaGroupPlaceholders(),
          itemBuilder: (context, group, index) => _buildGroup(context, group),
          initialErrorMessage: l10n.errorDuplicateMediaLoadFailed,
          emptyMessage: l10n.mediaListDuplicateEmpty,
          onReload: () => ref.read(provider.notifier).reload(),
          onLoadMore: () => ref.read(provider.notifier).loadMore(),
          watchFooter: (ref) => ref.watch(
            duplicateMediaProvider(
              kind,
            ).select((s) => pagedLoadMoreFooterSnapshot(s.value)),
          ),
          footerLoadMore: (ref) =>
              ref.read(duplicateMediaProvider(kind).notifier).loadMore(),
        ),
      ),
    );
    return Column(
      children: [
        Expanded(child: content),
        if (mobile && _selection.selectionMode)
          _selection.buildBottomBar(
            context,
            selectedCount: selectedCount,
            onDeleteSelected: () => _deleteSelected(groups),
          ),
      ],
    );
  }
}
