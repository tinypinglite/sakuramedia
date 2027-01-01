import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_resource_card.dart';
import 'package:sakuramedia/features/downloads/widgets/download_resource_dialogs.dart';
import 'package:sakuramedia/features/downloads/widgets/download_resource_filter_panel.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/providers/batch_operation_submission_provider.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/load_all_pages_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 可复用下载资源库面板：双端共享，支持多维筛选、协议多选、单条/批量重投与链接导出。
class DownloadResourcePane extends ConsumerWidget {
  const DownloadResourcePane({
    super.key,
    required this.scrollController,
    required this.selection,
    required this.onRefresh,
  });

  final ScrollController scrollController;
  final SelectionController<int> selection;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final view = ref.watch(
      downloadResourceLibraryProvider.select((asyncValue) {
        final state = asyncValue.value;
        return (
          filterUpdate:
              state?.paged.filterUpdate ?? const FilterUpdateState.idle(),
          hasItems: state?.paged.items.isNotEmpty ?? false,
        );
      }),
    );

    final slivers = <Widget>[
      _DownloadResourcesBodySliver(selection: selection),
      PagedLoadMoreFooterSliver(
        topSpacing: PagedFooterSpacing.lg,
        padWhenIdle: true,
        bottomSpacing: PagedFooterSpacing.xl,
        watchFooter: (ref) => ref.watch(
          downloadResourceLibraryProvider.select(
            (asyncState) =>
                pagedLoadMoreFooterSnapshot(asyncState.value?.paged),
          ),
        ),
        onLoadMore: (ref) =>
            ref.read(downloadResourceLibraryProvider.notifier).loadMore(),
      ),
    ];

    final layout = AppFixedHeaderLayout(
      header: _DownloadResourceHeader(selection: selection),
      child: AppFilterResultLoadingOverlay(
        isLoading: view.filterUpdate.isLoading,
        hasPreviousItems: view.hasItems,
        child: isMobile
            ? AppAdaptiveRefreshScrollView(
                controller: scrollController,
                onRefresh: onRefresh,
                slivers: slivers,
              )
            : CustomScrollView(
                controller: scrollController,
                slivers: <Widget>[...slivers, ...bottomSafeAreaSliver(context)],
              ),
      ),
    );

    if (!isMobile || !selection.active) {
      return KeyedSubtree(
        key: const Key('download-resource-library-pane'),
        child: layout,
      );
    }
    return KeyedSubtree(
      key: const Key('download-resource-library-pane'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: layout),
          _MobileResourceSelectionBar(selection: selection),
        ],
      ),
    );
  }
}

Future<void> _openLoadAllResources(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final paged = ref.read(downloadResourceLibraryProvider).value?.paged;
  return showLoadAllPagesDialog(
    context,
    title: l10n.downloadResourceLoadAllTitle,
    initialLoadedCount: paged?.items.length ?? 0,
    initialTotal: paged?.total ?? 0,
    run: ({required onProgress, required isCancelled}) => ref
        .read(downloadResourceLibraryProvider.notifier)
        .loadAllPages(onProgress: onProgress, isCancelled: isCancelled),
  );
}

Future<void> _batchRedownloadSelected(
  BuildContext context,
  WidgetRef ref,
  SelectionController<int> selection,
) async {
  final state = ref.read(downloadResourceLibraryProvider).value;
  if (state == null) return;
  final selected = ref
      .read(downloadResourceLibraryProvider.notifier)
      .loadedResourcesByIds(selection.selectedIds);
  if (selected.isEmpty) return;
  if (selected.length > maxBatchItems) {
    final l10n = AppLocalizations.of(context);
    showToast(
      l10n.sharedBatchTooManyItems(
        l10n.downloadResourceRedownloadAction,
        maxBatchItems,
        selected.length,
      ),
      tone: AppToastTone.info,
    );
    return;
  }

  final result = await showBatchRedownloadResourcesDialog(
    context,
    resources: selected,
    clients: state.clients,
  );
  if (result == null || !context.mounted) return;
  selection.exitSelection();
  final l10n = AppLocalizations.of(context);
  showToast(l10n.downloadResourceBatchSubmitted, tone: AppToastTone.success);
}

Future<void> _exportSelectedLinks(
  BuildContext context,
  WidgetRef ref,
  SelectionController<int> selection,
) async {
  final selected = ref
      .read(downloadResourceLibraryProvider.notifier)
      .loadedResourcesByIds(selection.selectedIds);
  final uris = <String>[
    for (final item in selected)
      if (item.redownloadUri.trim().isNotEmpty) item.redownloadUri.trim(),
  ];
  if (uris.isEmpty) return;
  final l10n = AppLocalizations.of(context);
  try {
    final now = DateTime.now();
    String pad2(int value) => value.toString().padLeft(2, '0');
    final stamp =
        '${now.year}${pad2(now.month)}${pad2(now.day)}-${pad2(now.hour)}${pad2(now.minute)}';
    final bytes = Uint8List.fromList(utf8.encode('${uris.join('\n')}\n'));
    final saved = await FilePicker.saveFile(
      dialogTitle: l10n.downloadResourceExportSaveTitle,
      fileName: 'sakuramedia-resources-$stamp.txt',
      bytes: bytes,
      mimeType: 'text/plain',
    );
    if (context.mounted && saved != null) {
      showToast(
        l10n.downloadResourceExportSuccess(uris.length),
        tone: AppToastTone.success,
      );
    }
  } catch (error) {
    if (context.mounted) {
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.downloadResourceExportFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }
}

class _DownloadResourceHeader extends ConsumerWidget {
  const _DownloadResourceHeader({required this.selection});

  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(downloadResourceLibraryProvider);
    final state = asyncState.value;
    final paged = state?.paged;
    final filterUpdate = paged?.filterUpdate ?? const FilterUpdateState.idle();
    final loadedCount = paged?.items.length ?? 0;
    final total = paged?.total ?? 0;
    final hasItems = loadedCount > 0;
    final isInitialLoading = asyncState.isLoading && state == null;
    final canLoadAll =
        paged != null &&
        paged.hasMore &&
        filterUpdate.isIdle &&
        !isInitialLoading;
    final filter = state?.filter ?? DownloadResourceFilterState.initial;
    final protocolCounts =
        state?.protocolCounts ?? const DownloadResourceProtocolCountsDto();
    final clients = state?.clients ?? const <DownloadResourceClientTarget>[];
    final availableIndexers = state?.availableIndexers ?? const <String>[];
    final hasDeletedClients = state?.hasDeletedClients ?? false;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final notifier = ref.read(downloadResourceLibraryProvider.notifier);
    final spacing = context.appSpacing;

    if (selection.active) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ResourceSelectionHeader(mobile: isMobile, selection: selection),
          AppFilterUpdateBar(
            state: filterUpdate,
            hasPreviousItems: hasItems,
            onRetry: notifier.retryFilter,
          ),
          SizedBox(height: spacing.lg),
        ],
      );
    }

    final l10n = AppLocalizations.of(context);
    final summary = downloadResourceFilterSummary(filter, clients, l10n);

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppMobileListHeader(
            leading: AppMobileHeaderText(countLabel: summary),
            actions: <Widget>[
              AppGlassIconButton(
                tooltip: l10n.baseSelect,
                icon: Icons.check_circle_outline,
                onPressed: hasItems ? selection.enterSelection : null,
              ),
              AppGlassFilterIconButton(
                summary: summary,
                isActive: !filter.isDefault,
                onPressed: () => showDownloadResourceFilterDrawer(
                  context,
                  current: filter,
                  protocolCounts: protocolCounts,
                  clients: clients,
                  availableIndexers: availableIndexers,
                  hasDeletedClients: hasDeletedClients,
                  onChanged: notifier.applyFilter,
                ),
              ),
            ],
            filterUpdate: filterUpdate,
            hasPreviousFilterItems: hasItems,
            onRetryFilter: notifier.retryFilter,
          ),
          SizedBox(height: spacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: spacing.xs,
              children: [
                for (final protocol in DownloadResourceProtocol.values)
                  AppFilterChip(
                    label: l10n.downloadResourceProtocolWithCount(
                      protocol.label(l10n),
                      protocolCounts.countFor(protocol),
                    ),
                    selected: filter.protocols.contains(protocol),
                    onPressed: () =>
                        notifier.applyFilter(filter.toggleProtocol(protocol)),
                  ),
              ],
            ),
          ),
          SizedBox(height: spacing.md),
        ],
      );
    }

    final clientOptions = <DownloadResourceClientFilter>[
      const DownloadResourceClientFilter.all(),
      for (final client in clients)
        DownloadResourceClientFilter.client(client.id),
      if (hasDeletedClients || filter.clientFilter.deletedOnly)
        const DownloadResourceClientFilter.deletedOnly(),
    ];
    final clientById = <int, DownloadResourceClientTarget>{
      for (final client in clients) client.id: client,
    };
    final indexerOptions = <String?>[
      null,
      ...availableIndexers,
      if (filter.indexerName != null &&
          !availableIndexers.contains(filter.indexerName))
        filter.indexerName,
    ];
    final extraToggleCount =
        (filter.includeBlacklisted ? 1 : 0) +
        (filter.includeFailedOnly ? 1 : 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppGlassListHeader(
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: spacing.sm,
            children: [
              AppGlassFilterPopoverPill(
                label: filter.availability == null
                    ? l10n.downloadResourceAvailabilityAll
                    : filter.availability!.label(l10n),
                active: filter.availability != null,
                width: AppGlassPopover.compactWidth,
                contentBuilder: (context, close) =>
                    AppFilterOptionSection<DownloadResourceAvailability?>(
                      title: l10n.downloadResourceFilterAvailabilityLabel,
                      options: const <DownloadResourceAvailability?>[
                        null,
                        DownloadResourceAvailability.missing,
                        DownloadResourceAvailability.available,
                        DownloadResourceAvailability.downloading,
                      ],
                      selectedValue: filter.availability,
                      labelBuilder: (value) => value == null
                          ? l10n.downloadResourceAvailabilityAll
                          : value.label(l10n),
                      onSelected: (value) {
                        notifier.applyFilter(
                          filter.copyWith(availability: value),
                        );
                        close();
                      },
                    ),
              ),
              if (clientOptions.length >= 2)
                AppGlassFilterPopoverPill(
                  label: _clientFilterPillLabel(
                    filter.clientFilter,
                    clientById,
                    l10n,
                  ),
                  active: !filter.clientFilter.isAll,
                  width: AppGlassPopover.mediumWidth,
                  scrollable: true,
                  contentBuilder: (context, close) =>
                      AppFilterOptionSection<DownloadResourceClientFilter>(
                        title: l10n.downloadClientFilterLabel,
                        options: clientOptions,
                        selectedValue: filter.clientFilter,
                        labelBuilder: (option) {
                          if (option.isAll) {
                            return l10n.downloadFilterAllClients;
                          }
                          if (option.deletedOnly) {
                            return l10n.downloadResourceFilterDeletedClients;
                          }
                          final matched = clientById[option.clientId];
                          return matched?.displayLabel(l10n) ??
                              l10n.downloadFilterClientSpecified;
                        },
                        onSelected: (value) {
                          notifier.applyFilter(
                            filter.copyWith(clientFilter: value),
                          );
                          close();
                        },
                      ),
                ),
              if (indexerOptions.length >= 2)
                AppGlassFilterPopoverPill(
                  label: filter.indexerName == null
                      ? l10n.downloadResourceFilterIndexerLabel
                      : downloadResourceIndexerLabel(filter.indexerName!, l10n),
                  active: filter.indexerName != null,
                  width: AppGlassPopover.mediumWidth,
                  scrollable: true,
                  contentBuilder: (context, close) =>
                      AppFilterOptionSection<String?>(
                        title: l10n.downloadResourceFilterIndexerLabel,
                        options: indexerOptions,
                        selectedValue: filter.indexerName,
                        labelBuilder: (value) => value == null
                            ? l10n.downloadResourceFilterAllIndexers
                            : downloadResourceIndexerLabel(value, l10n),
                        onSelected: (value) {
                          notifier.applyFilter(
                            filter.copyWith(indexerName: value),
                          );
                          close();
                        },
                      ),
                ),
              AppGlassFilterPopoverPill(
                label: l10n.downloadResourceFilterOptionsLabel,
                active: extraToggleCount > 0,
                badgeCount: extraToggleCount > 0 ? extraToggleCount : null,
                width: AppGlassPopover.compactWidth,
                contentBuilder: (context, close) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PopoverCheckboxRow(
                      label: l10n.downloadResourceFilterIncludeBlacklisted,
                      value: filter.includeBlacklisted,
                      onChanged: (value) {
                        notifier.applyFilter(
                          filter.copyWith(includeBlacklisted: value),
                        );
                        close();
                      },
                    ),
                    _PopoverCheckboxRow(
                      label: l10n.downloadResourceFilterIncludeFailedOnly,
                      value: filter.includeFailedOnly,
                      onChanged: (value) {
                        notifier.applyFilter(
                          filter.copyWith(includeFailedOnly: value),
                        );
                        close();
                      },
                    ),
                  ],
                ),
              ),
              AppGlassInlineSearchField(
                value: filter.search,
                hintText: l10n.downloadResourceSearchHint,
                clearTooltip: l10n.baseClearSearch,
                onSubmitted: (value) =>
                    notifier.applyFilter(filter.copyWith(search: value.trim())),
              ),
              if (!filter.isDefault)
                AppTextButton(
                  label: l10n.baseFilterReset,
                  size: AppTextButtonSize.xSmall,
                  onPressed: () =>
                      notifier.applyFilter(DownloadResourceFilterState.initial),
                ),
            ],
          ),
          trailingMeta: state != null
              ? AppGlassHeaderMetaText(
                  label: l10n.downloadResourceTotalCount(total),
                )
              : null,
          trailing: AppGlassHeaderGroup(
            children: <Widget>[
              if (canLoadAll)
                AppGlassHeaderButton(
                  icon: Icons.keyboard_double_arrow_down_rounded,
                  label: l10n.sharedLoadAllWithProgress(loadedCount, total),
                  tooltip: l10n.sharedLoadAllTooltip,
                  onTap: () => _openLoadAllResources(context, ref),
                ),
              AppGlassHeaderButton(
                icon: Icons.check_circle_outline,
                label: l10n.baseSelect,
                enabled: hasItems,
                onTap: hasItems ? selection.enterSelection : () {},
              ),
            ],
          ),
          filterUpdate: filterUpdate,
          hasPreviousFilterItems: hasItems,
          onRetryFilter: notifier.retryFilter,
        ),
        SizedBox(height: spacing.sm),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppFilterChip(
              label: l10n.downloadResourceProtocolWithCount(
                l10n.downloadResourceProtocolAll,
                protocolCounts.total,
              ),
              selected: filter.protocols.isEmpty,
              onPressed: () => notifier.applyFilter(
                filter.copyWith(protocols: const <DownloadResourceProtocol>{}),
              ),
            ),
            for (final protocol in DownloadResourceProtocol.values)
              AppFilterChip(
                label: l10n.downloadResourceProtocolWithCount(
                  protocol.label(l10n),
                  protocolCounts.countFor(protocol),
                ),
                selected: filter.protocols.contains(protocol),
                onPressed: () =>
                    notifier.applyFilter(filter.toggleProtocol(protocol)),
              ),
          ],
        ),
        SizedBox(height: spacing.md),
      ],
    );
  }

  String _clientFilterPillLabel(
    DownloadResourceClientFilter filter,
    Map<int, DownloadResourceClientTarget> clientById,
    AppLocalizations l10n,
  ) {
    if (filter.isAll) return l10n.filterPillClient;
    if (filter.deletedOnly) return l10n.downloadResourceFilterDeletedClients;
    final matched = clientById[filter.clientId];
    return matched?.name ?? l10n.downloadFilterClientSpecified;
  }
}

class _PopoverCheckboxRow extends StatelessWidget {
  const _PopoverCheckboxRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AppInteractiveSurface(
      onTap: () => onChanged(!value),
      focusRingRadius: context.appRadius.smBorder,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Row(
          children: [
            Checkbox(
              value: value,
              onChanged: (next) => onChanged(next ?? false),
            ),
            SizedBox(width: spacing.xs),
            Expanded(child: Text(label, style: context.appText.caption)),
          ],
        ),
      ),
    );
  }
}

class _ResourceSelectionHeader extends ConsumerWidget {
  const _ResourceSelectionHeader({
    required this.mobile,
    required this.selection,
  });

  final bool mobile;
  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final paged = ref.watch(downloadResourceLibraryProvider).value?.paged;
    final items = paged?.items ?? const <DownloadResourceItemDto>[];
    final total = paged?.total ?? 0;
    final loadedIds = [for (final item in items) item.recordId];
    final selectionCount = selection.selectedCount;
    final allSelected = isCappedAllSelected(selection, loadedIds);
    final selectAllCount = math.min(loadedIds.length, maxBatchItems);
    final selectAllLabel = allSelected
        ? l10n.downloadSelectionClearAll
        : l10n.downloadSelectionSelectAll(selectAllCount);
    final onToggleAll = loadedIds.isEmpty
        ? null
        : () => toggleCappedSelectAll(context, selection, loadedIds);
    final canLoadAll =
        paged != null && paged.hasMore && paged.filterUpdate.isIdle;

    if (mobile) {
      return AppMobileSelectionHeader(
        selectionLabel: l10n.downloadSelectionCount(selectionCount),
        onExitSelection: selection.exitSelection,
        selectAllTooltip: selectAllLabel,
        onToggleAll: onToggleAll,
        extraActions: <Widget>[
          if (canLoadAll)
            AppGlassIconButton(
              tooltip: l10n.sharedLoadAllWithProgress(loadedIds.length, total),
              icon: Icons.keyboard_double_arrow_down_rounded,
              onPressed: () => _openLoadAllResources(context, ref),
            ),
        ],
      );
    }

    return AppGlassSelectionHeader(
      selectionLabel: l10n.downloadSelectionCount(selectionCount),
      selectAllLabel: selectAllLabel,
      onToggleAll: onToggleAll,
      onExitSelection: selection.exitSelection,
      leadingActions: <AppGlassSelectionAction>[
        if (canLoadAll)
          AppGlassSelectionAction(
            label: l10n.sharedLoadAllWithProgress(loadedIds.length, total),
            tooltip: l10n.sharedLoadAllTooltip,
            icon: Icons.keyboard_double_arrow_down_rounded,
            onTap: () => _openLoadAllResources(context, ref),
          ),
      ],
      actions: <AppGlassSelectionAction>[
        AppGlassSelectionAction(
          label: l10n.downloadResourceExportLinksAction,
          icon: Icons.file_download_outlined,
          onTap: selectionCount > 0
              ? () => _exportSelectedLinks(context, ref, selection)
              : null,
        ),
        AppGlassSelectionAction(
          label: l10n.downloadResourceBatchRedownloadAction(selectionCount),
          icon: Icons.download_rounded,
          onTap: selectionCount > 0
              ? () => _batchRedownloadSelected(context, ref, selection)
              : null,
        ),
      ],
    );
  }
}

class _MobileResourceSelectionBar extends ConsumerWidget {
  const _MobileResourceSelectionBar({required this.selection});

  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selectionCount = selection.selectedCount;
    return AppSelectionBottomBar(
      actions: <Widget>[
        AppButton(
          label: l10n.downloadResourceExportLinksAction,
          variant: AppButtonVariant.secondary,
          icon: const Icon(Icons.file_download_outlined),
          onPressed: selectionCount > 0
              ? () => _exportSelectedLinks(context, ref, selection)
              : null,
        ),
        AppButton(
          label: l10n.downloadResourceBatchRedownloadAction(selectionCount),
          icon: const Icon(Icons.download_rounded),
          onPressed: selectionCount > 0
              ? () => _batchRedownloadSelected(context, ref, selection)
              : null,
        ),
      ],
    );
  }
}

class _DownloadResourcesBodySliver extends ConsumerWidget {
  const _DownloadResourcesBodySliver({required this.selection});

  final SelectionController<int> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(downloadResourceLibraryProvider);
    final state = asyncState.value;

    if (asyncState.isLoading && state == null) {
      final cardExtent =
          context.appComponentTokens.downloadTaskCardMinHeight +
          context.appSpacing.md;
      final placeholderCount = (MediaQuery.sizeOf(context).height / cardExtent)
          .ceil()
          .clamp(3, 8);
      final placeholders = List<DownloadResourceItemDto>.generate(
        placeholderCount,
        (index) => DownloadResourceItemDto(
          recordId: -1 - index,
          resourceKey: 'placeholder-$index',
          mediaKind: 'jav',
          movieNumber: 'ABC-${(index + 1).toString().padLeft(3, '0')}',
          title: BoneMock.words(4),
          protocol: DownloadResourceProtocol.magnet,
          sourceUri:
              'magnet:?xt=urn:btih:0000000000000000000000000000000000000000',
          redownloadUri:
              'magnet:?xt=urn:btih:0000000000000000000000000000000000000000',
          redownloadSourceKind: 'magnet',
          indexerNames: const <String>['manual'],
          clientIds: const <int>[1],
          latestClientId: 1,
          latestClientName: BoneMock.words(1),
          latestState: 'submitted',
          availability: DownloadResourceAvailability.missing,
          lastSubmittedAt: DateTime(2026, 1, 1),
        ),
      );
      return AppSkeletonizer.sliver(
        enabled: true,
        child: _buildList(
          context,
          placeholders,
          clients: const <DownloadResourceClientTarget>[],
        ),
      );
    }

    if (asyncState.hasError && state == null) {
      final l10n = AppLocalizations.of(context);
      return SliverToBoxAdapter(
        child: AppErrorState(
          title: l10n.baseActionFailed,
          message: apiErrorMessage(
            asyncState.error!,
            fallback: l10n.downloadResourceLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.invalidate(downloadResourceLibraryProvider),
          variant: AppStatePanelVariant.section,
        ),
      );
    }

    final items = state?.paged.items ?? const <DownloadResourceItemDto>[];
    if (items.isEmpty) {
      if (state?.paged.filterUpdate.hasFailed ?? false) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final filter = state?.filter ?? DownloadResourceFilterState.initial;
      final l10n = AppLocalizations.of(context);
      return SliverToBoxAdapter(
        child: AppEmptyState(
          message: filter.isDefault
              ? l10n.downloadResourceEmpty
              : l10n.downloadResourceEmptyFiltered,
          icon: filter.isDefault
              ? Icons.inventory_2_outlined
              : Icons.search_off_rounded,
          onRetry: filter.isDefault
              ? null
              : () => ref
                    .read(downloadResourceLibraryProvider.notifier)
                    .applyFilter(DownloadResourceFilterState.initial),
          retryLabel: filter.isDefault ? null : l10n.baseFilterReset,
        ),
      );
    }

    return _buildList(
      context,
      items,
      clients: state?.clients ?? const <DownloadResourceClientTarget>[],
      pendingRecordIds: state?.pendingRecordIds,
    );
  }

  SliverList _buildList(
    BuildContext context,
    List<DownloadResourceItemDto> items, {
    required List<DownloadResourceClientTarget> clients,
    Set<int>? pendingRecordIds,
  }) {
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final item = items[index];
        final isLast = index == items.length - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : context.appSpacing.md),
          child: RepaintBoundary(
            child: DownloadResourceCard(
              resource: item,
              selection: selection,
              clients: clients,
              isPending: pendingRecordIds?.contains(item.recordId) ?? false,
            ),
          ),
        );
      }, childCount: items.length),
    );
  }
}
