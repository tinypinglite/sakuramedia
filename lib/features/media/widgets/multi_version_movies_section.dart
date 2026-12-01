import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/providers/multi_version_movies_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_file_group_card.dart';
import 'package:sakuramedia/features/media/widgets/media_group_batch_selection.dart';
import 'package:sakuramedia/features/media/widgets/media_placeholders.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

class MultiVersionMoviesSection extends ConsumerStatefulWidget {
  const MultiVersionMoviesSection({
    super.key,
    required this.scrollController,
    required this.mobile,
    required this.onOpenMovieDetail,
    this.onRefresh,
    this.refreshError,
  });

  final ScrollController scrollController;
  final bool mobile;
  final void Function(BuildContext, String) onOpenMovieDetail;
  final Future<void> Function()? onRefresh;
  final String? refreshError;

  @override
  ConsumerState<MultiVersionMoviesSection> createState() =>
      _MultiVersionMoviesSectionState();
}

class _MultiVersionMoviesSectionState
    extends ConsumerState<MultiVersionMoviesSection> {
  late final MediaGroupBatchSelectionController<MultiVersionMovieDto>
  _selection;
  String? _updatingMovieNumber;

  MultiVersionMoviesQuery get _query =>
      ref.read(multiVersionMoviesQueryProvider);

  @override
  void initState() {
    super.initState();
    _selection = MediaGroupBatchSelectionController<MultiVersionMovieDto>(
      currentGroups: () =>
          ref.read(multiVersionMoviesProvider(_query)).value?.items ?? const [],
      itemsOf: (group) => group.mediaItems,
    )..addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _selection
      ..removeListener(_onStateChanged)
      ..dispose();
    super.dispose();
  }

  void _onStateChanged() => setState(() {});

  void _scrollToTop() {
    if (!widget.scrollController.hasClients) return;
    widget.scrollController.animateTo(
      0,
      duration: context.appMotion.fast,
      curve: context.appMotion.standard,
    );
  }

  Future<void> _refresh() async {
    final callback = widget.onRefresh;
    if (callback != null) {
      await callback();
      return;
    }
    await ref.read(multiVersionMoviesProvider(_query).notifier).refresh();
  }

  Future<void> _deleteSelected(List<MultiVersionMovieDto> groups) {
    final l10n = AppLocalizations.of(context);
    return _selection.deleteSelected(
      context: context,
      ref: ref,
      groups: groups,
      confirmTitle: l10n.mediaListVersionsBatchDeleteTitle,
      confirmMessage: l10n.mediaListVersionsBatchDeleteMessage,
      changedMessage: l10n.mediaListVersionsChanged,
    );
  }

  Future<void> _deleteVersion(
    MultiVersionMovieDto group,
    MediaListItemDto item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final provider = multiVersionMoviesProvider(_query);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaListVersionsDeleteTitle,
      message: l10n.mediaListVersionsDeleteMessage(
        item.fileName,
        group.mediaCount - 1,
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
      onConfirm: () => ref.read(provider.notifier).deleteVersion(item),
      failureFallback: l10n.mediaListVersionsDeleteFailed,
    );
    if (confirmed && mounted) {
      showToast(l10n.mediaListVersionsDeleted, tone: AppToastTone.success);
    }
  }

  Future<void> _setProcessed(MultiVersionMovieDto group, bool processed) async {
    if (_updatingMovieNumber != null) return;
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(multiVersionMoviesProvider(_query).notifier);
    setState(() => _updatingMovieNumber = group.movieNumber);
    try {
      await (processed
          ? notifier.markProcessed(group)
          : notifier.clearProcessed(group));
      if (mounted) {
        showToast(
          processed
              ? l10n.mediaListVersionsMarkedProcessed
              : l10n.mediaListVersionsMarkedPending,
          tone: AppToastTone.success,
        );
      }
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaListVersionsProcessFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _updatingMovieNumber = null);
    }
  }

  Widget _filterOptions(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Consumer(
      builder: (context, ref, _) {
        final query = ref.watch(multiVersionMoviesQueryProvider);
        void toggleQuery(MultiVersionMoviesQuery next) {
          _selection.exitSelection();
          ref.read(multiVersionMoviesQueryProvider.notifier).update(next);
          _scrollToTop();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.mediaListVersionsFilterTitle,
              style: context.appText.captionMid,
            ),
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: [
                AppFilterChip(
                  label: l10n.mediaListVersionsIncludeVr,
                  selected: query.includeVr,
                  onPressed: () => toggleQuery((
                    includeVr: !query.includeVr,
                    includeFc2: query.includeFc2,
                    includeProcessed: query.includeProcessed,
                  )),
                ),
                AppFilterChip(
                  label: l10n.mediaListVersionsIncludeFc2,
                  selected: query.includeFc2,
                  onPressed: () => toggleQuery((
                    includeVr: query.includeVr,
                    includeFc2: !query.includeFc2,
                    includeProcessed: query.includeProcessed,
                  )),
                ),
                AppFilterChip(
                  label: l10n.mediaListVersionsIncludeProcessed,
                  selected: query.includeProcessed,
                  onPressed: () => toggleQuery((
                    includeVr: query.includeVr,
                    includeFc2: query.includeFc2,
                    includeProcessed: !query.includeProcessed,
                  )),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _filterFooter() => Consumer(
    builder: (context, ref, _) {
      final query = ref.watch(multiVersionMoviesQueryProvider);
      return AppGlassFilterFooter(
        isDefault: query == kDefaultMultiVersionMoviesQuery,
        onReset: () {
          ref.read(multiVersionMoviesQueryProvider.notifier).reset();
          _scrollToTop();
        },
      );
    },
  );

  Widget _buildGroup(BuildContext context, MultiVersionMovieDto group) {
    final l10n = AppLocalizations.of(context);
    final updating = _updatingMovieNumber == group.movieNumber;
    return MediaFileGroupCard(
      items: group.mediaItems,
      countLabel: l10n.mediaListVersionsCount(group.mediaCount),
      deleteLabel: l10n.mediaListVersionsDeleteItem,
      mobile: widget.mobile,
      onOpen: () => widget.onOpenMovieDetail(context, group.movieNumber),
      onDelete: (item) => _deleteVersion(group, item),
      selectedIds: _selection.selectionMode ? _selection.selectedIds : null,
      statusLabel: group.isProcessed
          ? l10n.mediaListVersionsProcessedBadge
          : null,
      footer: AppTextButton(
        label: group.isProcessed
            ? l10n.mediaListVersionsMarkPending
            : l10n.mediaListVersionsMarkProcessed,
        icon: Icon(
          group.isProcessed
              ? Icons.undo_rounded
              : Icons.check_circle_outline_rounded,
        ),
        size: AppTextButtonSize.xSmall,
        isLoading: updating,
        onPressed: _updatingMovieNumber != null || _selection.deleting
            ? null
            : () => _setProcessed(group, !group.isProcessed),
      ),
      onToggle: _selection.toggle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mobile = widget.mobile;
    final query = ref.watch(multiVersionMoviesQueryProvider);
    final provider = multiVersionMoviesProvider(query);
    final asyncState = ref.watch(
      provider.select(
        (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
      ),
    );
    final groups = asyncState.value?.items ?? const <MultiVersionMovieDto>[];
    final selectedCount = _selection.selectedItems(groups).length;

    final filterParts = <String>[
      if (query.includeVr) 'VR',
      if (query.includeFc2) 'FC2',
      if (query.includeProcessed) l10n.mediaListVersionsIncludeProcessed,
    ];
    final filterLabel = filterParts.isEmpty
        ? l10n.mediaListFilterTooltip
        : filterParts.join(' / ');
    final totalLabel = l10n.mediaListTotalMovies(asyncState.value?.total ?? 0);

    final filterHeader = mobile
        ? AppMobileListHeader(
            leading: AppMobileHeaderText(countLabel: totalLabel),
            actions: <Widget>[
              AppGlassFilterIconButton(
                summary: filterLabel,
                isActive: filterParts.isNotEmpty,
                onPressed: () => showAppBottomDrawer(
                  context: context,
                  maxHeightFactor: 0.8,
                  builder: (context) => AppMobileFilterDrawerScaffold(
                    footer: _filterFooter(),
                    child: _filterOptions(context),
                  ),
                ),
              ),
              AppGlassIconButton(
                tooltip: l10n.baseSelect,
                icon: Icons.check_circle_outline,
                onPressed: groups.isEmpty ? null : _selection.enterSelection,
              ),
              AppGlassIconButton(
                tooltip: l10n.commonRefresh,
                icon: Icons.refresh_rounded,
                onPressed: asyncState.isLoading ? null : _refresh,
              ),
            ],
          )
        : AppGlassListHeader(
            leading: AppGlassFilterPopover(
              footerBuilder: (context, close) => _filterFooter(),
              label: filterLabel,
              tooltip: l10n.mediaListVersionsFilterTitle,
              info: <Widget>[AppGlassHeaderText(label: totalLabel)],
              panelBuilder: _filterOptions,
            ),
            trailing: AppGlassHeaderGroup(
              children: <Widget>[
                AppGlassHeaderButton(
                  icon: Icons.check_circle_outline,
                  label: l10n.baseSelect,
                  enabled: groups.isNotEmpty,
                  onTap: groups.isEmpty ? () {} : _selection.enterSelection,
                ),
                AppGlassHeaderButton(
                  icon: Icons.refresh_rounded,
                  label: l10n.commonRefresh,
                  enabled: !asyncState.isLoading,
                  onTap: asyncState.isLoading ? () {} : _refresh,
                ),
              ],
            ),
          );

    final content = AppFixedHeaderLayout(
      header: _selection.selectionMode
          ? _selection.buildHeader(
              context,
              mobile: mobile,
              selectedCount: selectedCount,
              onDeleteSelected: () => _deleteSelected(groups),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                filterHeader,
                if (widget.refreshError case final message?)
                  Padding(
                    padding: EdgeInsets.only(top: context.appSpacing.sm),
                    child: AppInlineErrorBanner(
                      message: message,
                      onRetry: _refresh,
                    ),
                  ),
              ],
            ),
      headerBottomSpacing: context.appSpacing.lg,
      child: CustomScrollView(
        controller: widget.scrollController,
        slivers: mediaGroupPagedSlivers<MultiVersionMovieDto>(
          context: context,
          description: _selection.selectionMode
              ? l10n.mediaListVersionsSelectionHint
              : null,
          asyncState: asyncState,
          skeletonItems: multiVersionMoviePlaceholders(),
          itemBuilder: (context, group, index) => _buildGroup(context, group),
          initialErrorMessage: l10n.errorMultiVersionMovieLoadFailed,
          emptyMessage: l10n.mediaListVersionsEmpty,
          onReload: () => ref.read(provider.notifier).reload(),
          onLoadMore: () => ref.read(provider.notifier).loadMore(),
          watchFooter: (ref) => ref.watch(
            provider.select((s) => pagedLoadMoreFooterSnapshot(s.value)),
          ),
          footerLoadMore: (ref) => ref.read(provider.notifier).loadMore(),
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
