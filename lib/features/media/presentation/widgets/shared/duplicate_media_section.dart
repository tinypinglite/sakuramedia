import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/features/media/data/duplicate_media_group_dto.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/presentation/media_placeholders.dart';
import 'package:sakuramedia/features/media/presentation/providers/duplicate_media_provider.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_group_batch_selection.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_file_group_card.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_group_paged_slivers.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/features/videos/presentation/widgets/listing/video_collection_chips.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

class DuplicateMediaSection extends ConsumerStatefulWidget {
  const DuplicateMediaSection({
    super.key,
    required this.scrollController,
    required this.kind,
    required this.onKindChanged,
    required this.keyPrefix,
    required this.mobile,
    required this.onRefresh,
    this.refreshError,
    required this.onOpenVideoCollectionDetail,
    this.onOpenMovieDetail,
  });

  final ScrollController scrollController;
  final MediaListItemKind kind;
  final ValueChanged<MediaListItemKind> onKindChanged;
  final String keyPrefix;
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

  String get _selectionKeyBase => '${widget.keyPrefix}-duplicates';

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
  void dispose() {
    _selection.removeListener(_onSelectionChanged);
    _selection.dispose();
    super.dispose();
  }

  void _onSelectionChanged() => setState(() {});

  Future<void> _deleteSelected(List<DuplicateMediaGroupDto> groups) {
    final l10n = AppLocalizations.of(context);
    return _selection.deleteSelected(
      context: context,
      ref: ref,
      groups: groups,
      keyBase: _selectionKeyBase,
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
    final keyPrefix = widget.keyPrefix;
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
      dialogKey: Key('$keyPrefix-duplicate-delete-dialog-${item.id}'),
      confirmKey: Key('$keyPrefix-duplicate-delete-confirm-button-${item.id}'),
      cancelKey: Key('$keyPrefix-duplicate-delete-cancel-button-${item.id}'),
      onConfirm: () async {
        await ref
            .read(duplicateMediaProvider(widget.kind).notifier)
            .deleteDuplicateMedia(mediaId: item.id);
      },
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
    final keyPrefix = widget.keyPrefix;
    final onOpenMovieDetail = widget.onOpenMovieDetail;
    final first = group.mediaItems.first;
    return MediaFileGroupCard(
      key: Key('$keyPrefix-duplicate-group-${first.id}'),
      items: group.mediaItems,
      countLabel: l10n.mediaListDuplicateCopiesCount(group.mediaCount),
      headerKey: Key('$keyPrefix-duplicate-cover-tap-${first.id}'),
      deleteLabel: l10n.mediaListDuplicateDeleteItem,
      keyPrefix: '$keyPrefix-duplicate',
      mobile: widget.mobile,
      onOpen:
          first.isJav && first.movieNumber != null && onOpenMovieDetail != null
          ? () => onOpenMovieDetail(context, first.movieNumber!)
          : null,
      onDelete: (item) => unawaited(_deleteMedia(group, item)),
      selectedIds: _selection.selectionMode ? _selection.selectedIds : null,
      onToggle: _selection.toggle,
      itemSupplement: (item) {
        final headingDiffers =
            item.displayHeading(l10n) != first.displayHeading(l10n);
        final showCollections = item.isVideo && item.collections.isNotEmpty;
        if (!headingDiffers && !showCollections) {
          return null;
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (headingDiffers)
              if (item.isJav &&
                  item.movieNumber != null &&
                  onOpenMovieDetail != null)
                AppTextButton(
                  label: item.displayHeading(l10n),
                  size: AppTextButtonSize.xxSmall,
                  onPressed: () =>
                      onOpenMovieDetail(context, item.movieNumber!),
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
    final keyPrefix = widget.keyPrefix;
    final mobile = widget.mobile;
    final provider = duplicateMediaProvider(kind);
    // 列表本体忽略 loadMore 状态：翻页 loading/失败只重建独立页脚。
    final asyncState = ref.watch(
      provider.select(
        (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
      ),
    );
    final groups = asyncState.value?.items ?? const <DuplicateMediaGroupDto>[];
    final spacing = context.appSpacing;
    final selectedCount = _selection.selectedItems(groups).length;

    final content = AppFixedHeaderLayout(
      header: _selection.selectionMode
          ? _selection.buildHeader(
              context,
              mobile: mobile,
              keyBase: _selectionKeyBase,
              selectedCount: selectedCount,
              onDeleteSelected: () => _deleteSelected(groups),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DuplicateMediaHeader(
                  mobile: mobile,
                  kind: kind,
                  keyPrefix: keyPrefix,
                  onKindChanged: (next) {
                    _selection.exitSelection();
                    widget.onKindChanged(next);
                  },
                  onRefresh: widget.onRefresh,
                  onSelect: groups.isEmpty ? null : _selection.enterSelection,
                ),
                if (widget.refreshError case final message?)
                  Padding(
                    padding: EdgeInsets.only(top: spacing.sm),
                    child: AppInlineErrorBanner(
                      message: message,
                      onRetry: widget.onRefresh,
                    ),
                  ),
              ],
            ),
      headerBottomSpacing: context.appSpacing.lg,
      child: CustomScrollView(
        key: Key('$keyPrefix-duplicate-scroll-view'),
        controller: widget.scrollController,
        slivers: mediaGroupPagedSlivers<DuplicateMediaGroupDto>(
          context: context,
          description: _selection.selectionMode
              ? l10n.mediaListDuplicateSelectionHint
              : l10n.mediaListDuplicateDescription,
          descriptionKey: Key('$keyPrefix-duplicate-description'),
          asyncState: asyncState,
          skeletonItems: duplicateMediaGroupPlaceholders(),
          itemBuilder: (context, group, index) => _buildGroup(context, group),
          initialErrorMessage: l10n.errorDuplicateMediaLoadFailed,
          emptyMessage: l10n.mediaListDuplicateEmpty,
          initialRetryKey: Key('$keyPrefix-duplicate-initial-retry-button'),
          onReload: () => unawaited(ref.read(provider.notifier).reload()),
          onLoadMore: () => unawaited(ref.read(provider.notifier).loadMore()),
          watchFooter: (ref) => ref.watch(
            duplicateMediaProvider(
              kind,
            ).select((s) => pagedLoadMoreFooterSnapshot(s.value)),
          ),
          footerLoadMore: (ref) => unawaited(
            ref.read(duplicateMediaProvider(kind).notifier).loadMore(),
          ),
        ),
      ),
    );
    return Column(
      children: [
        Expanded(child: content),
        if (mobile && _selection.selectionMode)
          _selection.buildBottomBar(
            context,
            keyBase: _selectionKeyBase,
            selectedCount: selectedCount,
            onDeleteSelected: () => _deleteSelected(groups),
          ),
      ],
    );
  }
}

class _DuplicateMediaHeader extends ConsumerStatefulWidget {
  const _DuplicateMediaHeader({
    required this.mobile,
    required this.kind,
    required this.keyPrefix,
    required this.onKindChanged,
    required this.onRefresh,
    required this.onSelect,
  });

  final bool mobile;
  final MediaListItemKind kind;
  final String keyPrefix;
  final ValueChanged<MediaListItemKind> onKindChanged;
  final Future<void> Function() onRefresh;
  final VoidCallback? onSelect;

  @override
  ConsumerState<_DuplicateMediaHeader> createState() =>
      _DuplicateMediaHeaderState();
}

class _DuplicateMediaHeaderState extends ConsumerState<_DuplicateMediaHeader> {
  late final ValueNotifier<MediaListItemKind> _selectedKind;

  @override
  void initState() {
    super.initState();
    _selectedKind = ValueNotifier<MediaListItemKind>(widget.kind);
  }

  @override
  void didUpdateWidget(covariant _DuplicateMediaHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind && _selectedKind.value != widget.kind) {
      _selectedKind.value = widget.kind;
    }
  }

  @override
  void dispose() {
    _selectedKind.dispose();
    super.dispose();
  }

  void _applyKind(MediaListItemKind next) {
    setState(() => _selectedKind.value = next);
    widget.onKindChanged(next);
  }

  Widget _filterSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    return ValueListenableBuilder<MediaListItemKind>(
      valueListenable: _selectedKind,
      builder: (context, selected, _) =>
          AppFilterChoiceSection<MediaListItemKind>(
            title: l10n.mediaListDuplicateKindTitle,
            controlKey: Key('$keyPrefix-duplicates-kind-filter'),
            items: <AppSegmentedItem<MediaListItemKind>>[
              for (final option in [
                MediaListItemKind.jav,
                MediaListItemKind.video,
              ])
                AppSegmentedItem(
                  value: option,
                  label: option.labelWith(l10n: l10n),
                  key: Key('$keyPrefix-duplicate-kind-${option.name}'),
                ),
            ],
            selected: selected,
            onChanged: _applyKind,
          ),
    );
  }

  Widget _filterFooter() => ValueListenableBuilder<MediaListItemKind>(
    valueListenable: _selectedKind,
    builder: (context, selected, _) => AppGlassFilterFooter(
      isDefault: selected == MediaListItemKind.jav,
      onReset: () => _applyKind(MediaListItemKind.jav),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    // 头部只订阅总数与首载状态：翻页 loading/失败不重建头部。
    final header = ref.watch(
      duplicateMediaProvider(widget.kind).select(
        (asyncState) => (
          total: asyncState.value?.total ?? 0,
          isInitialLoading: asyncState.isLoading && !asyncState.hasValue,
        ),
      ),
    );
    final total = header.total;
    final isInitialLoading = header.isInitialLoading;

    if (!widget.mobile) {
      return AppGlassListHeader(
        leading: AppGlassFilterPopover(
          panelKey: Key('$keyPrefix-duplicates-filter-panel'),
          footerBuilder: (context, close) => _filterFooter(),
          triggerKey: Key('$keyPrefix-duplicates-filter'),
          label: _selectedKind.value.labelWith(l10n: l10n),
          info: <Widget>[
            AppGlassHeaderText(
              key: Key('$keyPrefix-duplicate-total-text'),
              label: l10n.mediaListTotalGroups(total),
            ),
          ],
          panelBuilder: _filterSection,
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            AppGlassHeaderButton(
              key: Key('$keyPrefix-duplicates-select'),
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              enabled: widget.onSelect != null,
              onTap: widget.onSelect ?? () {},
            ),
            AppGlassHeaderButton(
              key: Key('$keyPrefix-duplicate-refresh-button'),
              icon: Icons.refresh_rounded,
              label: isInitialLoading
                  ? l10n.mediaListRefreshing
                  : l10n.commonRefresh,
              enabled: !isInitialLoading,
              onTap: isInitialLoading
                  ? () {}
                  : () => unawaited(widget.onRefresh()),
            ),
          ],
        ),
      );
    }

    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: Key('$keyPrefix-duplicate-total-text'),
        countLabel: l10n.mediaListTotalGroups(total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: Key('$keyPrefix-duplicates-filter'),
          summary: _selectedKind.value.labelWith(l10n: l10n),
          isActive: _selectedKind.value != MediaListItemKind.jav,
          onPressed: () => showAppBottomDrawer(
            context: context,
            drawerKey: Key('$keyPrefix-duplicates-filter-drawer'),
            maxHeightFactor: 0.8,
            builder: (context) => AppMobileFilterDrawerScaffold(
              footer: _filterFooter(),
              child: _filterSection(context),
            ),
          ),
        ),
        AppGlassIconButton(
          key: Key('$keyPrefix-duplicates-select'),
          tooltip: l10n.baseSelect,
          icon: Icons.check_circle_outline,
          onPressed: widget.onSelect,
        ),
        AppGlassIconButton(
          key: Key('$keyPrefix-duplicate-refresh-button'),
          tooltip: isInitialLoading
              ? l10n.mediaListRefreshing
              : l10n.commonRefresh,
          icon: Icons.refresh_rounded,
          onPressed: isInitialLoading ? null : widget.onRefresh,
        ),
      ],
    );
  }
}
