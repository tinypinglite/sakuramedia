import 'dart:async';

import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/data/multi_version_movie_dto.dart';
import 'package:sakuramedia/features/media/presentation/media_placeholders.dart';
import 'package:sakuramedia/features/media/presentation/providers/multi_version_movies_provider.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_group_batch_selection.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_file_group_card.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_group_paged_slivers.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

class MultiVersionMoviesSection extends ConsumerStatefulWidget {
  const MultiVersionMoviesSection({
    super.key,
    required this.scrollController,
    required this.keyPrefix,
    required this.mobile,
    required this.onOpenMovieDetail,
    this.onRefresh,
    this.refreshError,
    required this.includeVr,
    required this.includeFc2,
    required this.includeProcessed,
  });

  final ValueNotifier<bool> includeVr;
  final ValueNotifier<bool> includeFc2;
  final ValueNotifier<bool> includeProcessed;
  final ScrollController scrollController;
  final String keyPrefix;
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

  String get _selectionKeyBase => '${widget.keyPrefix}-versions';

  List<ValueNotifier<bool>> get _filterNotifiers => <ValueNotifier<bool>>[
    widget.includeVr,
    widget.includeFc2,
    widget.includeProcessed,
  ];

  MultiVersionMoviesQuery get _query => (
    includeVr: widget.includeVr.value,
    includeFc2: widget.includeFc2.value,
    includeProcessed: widget.includeProcessed.value,
  );

  @override
  void initState() {
    super.initState();
    _selection = MediaGroupBatchSelectionController<MultiVersionMovieDto>(
      currentGroups: () =>
          ref.read(multiVersionMoviesProvider(_query)).value?.items ?? const [],
      itemsOf: (group) => group.mediaItems,
    )..addListener(_onStateChanged);
    for (final notifier in _filterNotifiers) {
      notifier.addListener(_onStateChanged);
    }
  }

  @override
  void didUpdateWidget(covariant MultiVersionMoviesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.includeVr != widget.includeVr) {
      oldWidget.includeVr.removeListener(_onStateChanged);
      widget.includeVr.addListener(_onStateChanged);
    }
    if (oldWidget.includeFc2 != widget.includeFc2) {
      oldWidget.includeFc2.removeListener(_onStateChanged);
      widget.includeFc2.addListener(_onStateChanged);
    }
    if (oldWidget.includeProcessed != widget.includeProcessed) {
      oldWidget.includeProcessed.removeListener(_onStateChanged);
      widget.includeProcessed.addListener(_onStateChanged);
    }
  }

  @override
  void dispose() {
    for (final notifier in _filterNotifiers) {
      notifier.removeListener(_onStateChanged);
    }
    _selection.removeListener(_onStateChanged);
    _selection.dispose();
    super.dispose();
  }

  void _onStateChanged() => setState(() {});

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
      keyBase: _selectionKeyBase,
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
    final keyPrefix = widget.keyPrefix;
    final provider = multiVersionMoviesProvider(_query);
    final remaining = group.mediaCount - 1;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaListVersionsDeleteTitle,
      message: l10n.mediaListVersionsDeleteMessage(item.fileName, remaining),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: Key('$keyPrefix-version-delete-dialog-${item.id}'),
      confirmKey: Key('$keyPrefix-version-delete-confirm-${item.id}'),
      cancelKey: Key('$keyPrefix-version-delete-cancel-${item.id}'),
      onConfirm: () async {
        await ref.read(provider.notifier).deleteVersion(item);
      },
      failureFallback: l10n.mediaListVersionsDeleteFailed,
    );
    if (confirmed && mounted) {
      showToast(l10n.mediaListVersionsDeleted, tone: AppToastTone.success);
    }
  }

  Future<void> _setProcessed(MultiVersionMovieDto group, bool processed) async {
    if (_updatingMovieNumber != null) return;
    final l10n = AppLocalizations.of(context);
    final provider = multiVersionMoviesProvider(_query);
    setState(() => _updatingMovieNumber = group.movieNumber);
    try {
      final notifier = ref.read(provider.notifier);
      if (processed) {
        await notifier.markProcessed(group);
      } else {
        await notifier.clearProcessed(group);
      }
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
      if (mounted) {
        setState(() => _updatingMovieNumber = null);
      }
    }
  }

  Widget _filterOptions(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final keyPrefix = widget.keyPrefix;
    final scrollController = widget.scrollController;
    return ListenableBuilder(
      listenable: Listenable.merge(_filterNotifiers),
      builder: (context, _) => Column(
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
              for (final filter in [
                (
                  label: l10n.mediaListVersionsIncludeVr,
                  state: widget.includeVr,
                  key: 'vr',
                ),
                (
                  label: l10n.mediaListVersionsIncludeFc2,
                  state: widget.includeFc2,
                  key: 'fc2',
                ),
                (
                  label: l10n.mediaListVersionsIncludeProcessed,
                  state: widget.includeProcessed,
                  key: 'processed',
                ),
              ])
                AppFilterChip(
                  key: Key('$keyPrefix-versions-include-${filter.key}'),
                  label: filter.label,
                  selected: filter.state.value,
                  onPressed: () {
                    _selection.exitSelection();
                    filter.state.value = !filter.state.value;
                    if (scrollController.hasClients) {
                      unawaited(
                        scrollController.animateTo(
                          0,
                          duration: context.appMotion.fast,
                          curve: context.appMotion.standard,
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterFooter() => ListenableBuilder(
    listenable: Listenable.merge(_filterNotifiers),
    builder: (context, _) => AppGlassFilterFooter(
      isDefault:
          !widget.includeVr.value &&
          !widget.includeFc2.value &&
          !widget.includeProcessed.value,
      onReset: () {
        widget.includeVr.value = false;
        widget.includeFc2.value = false;
        widget.includeProcessed.value = false;
        if (widget.scrollController.hasClients) {
          unawaited(
            widget.scrollController.animateTo(
              0,
              duration: context.appMotion.fast,
              curve: context.appMotion.standard,
            ),
          );
        }
      },
    ),
  );

  Widget _buildGroup(BuildContext context, MultiVersionMovieDto group) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    final updating = _updatingMovieNumber == group.movieNumber;
    return MediaFileGroupCard(
      key: Key('$keyPrefix-version-group-${group.movieNumber}'),
      items: group.mediaItems,
      countLabel: l10n.mediaListVersionsCount(group.mediaCount),
      headerKey: Key('$keyPrefix-version-movie-${group.movieNumber}'),
      deleteLabel: l10n.mediaListVersionsDeleteItem,
      keyPrefix: '$keyPrefix-version',
      mobile: widget.mobile,
      onOpen: () => widget.onOpenMovieDetail(context, group.movieNumber),
      onDelete: (item) => unawaited(_deleteVersion(group, item)),
      selectedIds: _selection.selectionMode ? _selection.selectedIds : null,
      statusLabel: group.isProcessed
          ? l10n.mediaListVersionsProcessedBadge
          : null,
      footer: AppTextButton(
        key: Key('$keyPrefix-version-processed-${group.movieNumber}'),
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
            : () => unawaited(_setProcessed(group, !group.isProcessed)),
      ),
      onToggle: _selection.toggle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    final mobile = widget.mobile;
    final provider = multiVersionMoviesProvider(_query);
    // 列表本体忽略 loadMore 状态：翻页 loading/失败只重建独立页脚。
    final asyncState = ref.watch(
      provider.select(
        (asyncValue) => asyncValue.whenData(withoutLoadMoreStatus),
      ),
    );
    final spacing = context.appSpacing;
    final groups = asyncState.value?.items ?? const <MultiVersionMovieDto>[];
    final selectedCount = _selection.selectedItems(groups).length;

    final includeVr = widget.includeVr.value;
    final includeFc2 = widget.includeFc2.value;
    final includeProcessed = widget.includeProcessed.value;
    final filterLabel = !includeVr && !includeFc2 && !includeProcessed
        ? l10n.mediaListFilterTooltip
        : [
            if (includeVr) 'VR',
            if (includeFc2) 'FC2',
            if (includeProcessed) l10n.mediaListVersionsIncludeProcessed,
          ].join(' / ');
    final totalLabel = l10n.mediaListTotalMovies(asyncState.value?.total ?? 0);

    final filterHeader = mobile
        ? AppMobileListHeader(
            leading: AppMobileHeaderText(
              key: Key('$keyPrefix-versions-total'),
              countLabel: totalLabel,
            ),
            actions: <Widget>[
              AppGlassFilterIconButton(
                key: Key('$keyPrefix-versions-filter'),
                summary: filterLabel,
                isActive: includeVr || includeFc2 || includeProcessed,
                onPressed: () => showAppBottomDrawer(
                  context: context,
                  drawerKey: Key('$keyPrefix-versions-filter-drawer'),
                  maxHeightFactor: 0.8,
                  builder: (context) => AppMobileFilterDrawerScaffold(
                    footer: _filterFooter(),
                    child: _filterOptions(context),
                  ),
                ),
              ),
              AppGlassIconButton(
                key: Key('$keyPrefix-versions-select'),
                tooltip: l10n.baseSelect,
                icon: Icons.check_circle_outline,
                onPressed: groups.isEmpty ? null : _selection.enterSelection,
              ),
              AppGlassIconButton(
                key: Key('$keyPrefix-versions-refresh'),
                tooltip: l10n.commonRefresh,
                icon: Icons.refresh_rounded,
                onPressed: asyncState.isLoading
                    ? null
                    : () => unawaited(_refresh()),
              ),
            ],
          )
        : AppGlassListHeader(
            leading: AppGlassFilterPopover(
              panelKey: Key('$keyPrefix-versions-filter-panel'),
              footerBuilder: (context, close) => _filterFooter(),
              triggerKey: Key('$keyPrefix-versions-filter'),
              label: filterLabel,
              tooltip: l10n.mediaListVersionsFilterTitle,
              info: <Widget>[
                AppGlassHeaderText(
                  key: Key('$keyPrefix-versions-total'),
                  label: totalLabel,
                ),
              ],
              panelBuilder: _filterOptions,
            ),
            trailing: AppGlassHeaderGroup(
              children: <Widget>[
                AppGlassHeaderButton(
                  key: Key('$keyPrefix-versions-select'),
                  icon: Icons.check_circle_outline,
                  label: l10n.baseSelect,
                  enabled: groups.isNotEmpty,
                  onTap: groups.isEmpty ? () {} : _selection.enterSelection,
                ),
                AppGlassHeaderButton(
                  key: Key('$keyPrefix-versions-refresh'),
                  icon: Icons.refresh_rounded,
                  label: l10n.commonRefresh,
                  enabled: !asyncState.isLoading,
                  onTap: asyncState.isLoading
                      ? () {}
                      : () => unawaited(_refresh()),
                ),
              ],
            ),
          );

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
                filterHeader,
                if (widget.refreshError case final message?)
                  Padding(
                    padding: EdgeInsets.only(top: spacing.sm),
                    child: AppInlineErrorBanner(
                      message: message,
                      onRetry: _refresh,
                    ),
                  ),
              ],
            ),
      headerBottomSpacing: context.appSpacing.lg,
      child: CustomScrollView(
        key: Key('$keyPrefix-versions-scroll'),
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
          initialRetryKey: Key('$keyPrefix-versions-retry'),
          onReload: () => unawaited(ref.read(provider.notifier).reload()),
          onLoadMore: () => unawaited(ref.read(provider.notifier).loadMore()),
          watchFooter: (ref) => ref.watch(
            provider.select((s) => pagedLoadMoreFooterSnapshot(s.value)),
          ),
          footerLoadMore: (ref) =>
              unawaited(ref.read(provider.notifier).loadMore()),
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
