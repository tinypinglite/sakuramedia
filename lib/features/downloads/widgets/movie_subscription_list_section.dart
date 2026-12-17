import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_batch_actions.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_filter_sections.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_row.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 订阅管理页的列表主体：顶栏（筛选/排序/多选）+ 行卡片列表。
class MovieSubscriptionListSection extends ConsumerStatefulWidget {
  const MovieSubscriptionListSection({
    super.key,
    this.mobile = false,
    this.scrollController,
  });

  final bool mobile;
  final ScrollController? scrollController;

  @override
  ConsumerState<MovieSubscriptionListSection> createState() =>
      _MovieSubscriptionListSectionState();
}

class _MovieSubscriptionListSectionState
    extends ConsumerState<MovieSubscriptionListSection> {
  late final SelectionController<String> _selection;
  ScrollController? _ownedScrollController;
  SubscriptionLocalBatchOp? _runningLocalBatch;

  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedScrollController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    _selection = SelectionController<String>(
      orderedIds: () {
        final status = ref.read(movieSubscriptionStatusSelectionProvider);
        final items = ref
            .read(movieSubscriptionManagerProvider(status))
            .value
            ?.paged
            .items;
        if (items == null) return const <String>[];
        return [
          for (final item in items)
            if (item.movieNumber.isNotEmpty) item.movieNumber,
        ];
      },
    )..addListener(_onSelectionChanged);
  }

  @override
  void dispose() {
    _selection
      ..removeListener(_onSelectionChanged)
      ..dispose();
    _ownedScrollController?.dispose();
    super.dispose();
  }

  void _onSelectionChanged() => setState(() {});

  void _setLocalBatch(SubscriptionLocalBatchOp? op) {
    if (mounted) setState(() => _runningLocalBatch = op);
  }

  @override
  Widget build(BuildContext context) {
    final mobile = widget.mobile;
    final status = ref.watch(movieSubscriptionStatusSelectionProvider);
    final managerProvider = movieSubscriptionManagerProvider(status);
    final spacing = context.appSpacing;
    final effectiveScrollController = _scrollController;
    ref.listen(managerProvider.select((value) => value.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        _selection.exitSelection();
        if (effectiveScrollController.hasClients) {
          effectiveScrollController.animateTo(
            0,
            duration: context.appMotion.fast,
            curve: context.appMotion.standard,
          );
        }
      }
    });
    final pagedView = ref.watch(
      managerProvider.select(
        (asyncState) => (
          isLoading: asyncState.value?.paged.filterUpdate.isLoading ?? false,
          hasPreviousItems: asyncState.value?.paged.items.isNotEmpty ?? false,
        ),
      ),
    );
    final listSlivers = <Widget>[
      _ListBodySliver(mobile: mobile, selection: _selection),
      PagedLoadMoreFooterSliver(
        watchFooter: (ref) => ref.watch(
          managerProvider.select(
            (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
          ),
        ),
        onLoadMore: (ref) => ref.read(managerProvider.notifier).loadMore(),
      ),
    ];
    final resultView = AppFixedHeaderLayout(
      header: _ListHeader(
        mobile: mobile,
        selection: _selection,
        runningLocalBatch: _runningLocalBatch,
        onLocalBatchChanged: _setLocalBatch,
      ),
      headerBottomSpacing: spacing.lg,
      child: AppFilterResultLoadingOverlay(
        surfaceColor: mobile
            ? context.appColors.surfaceCard
            : context.appColors.surfaceElevated,
        isLoading: pagedView.isLoading,
        hasPreviousItems: pagedView.hasPreviousItems,
        child: AppPagedLoadMoreScope(
          canLoadMore: () =>
              ref.read(managerProvider).value?.paged.canAutoLoadMore ?? false,
          onLoadMore: () => ref.read(managerProvider.notifier).loadMore(),
          child: mobile
              ? AppAdaptiveRefreshScrollView(
                  key: PageStorageKey(managerProvider),
                  controller: effectiveScrollController,
                  onRefresh: () async =>
                      ref.read(managerProvider.notifier).refresh(),
                  slivers: listSlivers,
                )
              : CustomScrollView(
                  key: PageStorageKey(managerProvider),
                  controller: effectiveScrollController,
                  slivers: <Widget>[
                    ...listSlivers,
                    ...bottomSafeAreaSliver(context),
                  ],
                ),
        ),
      ),
    );
    if (!mobile || !_selection.active) return resultView;
    return Column(
      children: [
        Expanded(child: resultView),
        MovieSubscriptionMobileSelectionBar(
          status: status,
          selection: _selection,
          runningLocalBatch: _runningLocalBatch,
          onLocalBatchChanged: _setLocalBatch,
        ),
      ],
    );
  }
}

class _ListHeader extends ConsumerWidget {
  const _ListHeader({
    required this.mobile,
    required this.selection,
    required this.runningLocalBatch,
    required this.onLocalBatchChanged,
  });

  final bool mobile;
  final SelectionController<String> selection;
  final SubscriptionLocalBatchOp? runningLocalBatch;
  final ValueChanged<SubscriptionLocalBatchOp?> onLocalBatchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(movieSubscriptionStatusSelectionProvider);
    final managerProvider = movieSubscriptionManagerProvider(status);
    final asyncState = ref.watch(managerProvider);
    final current = asyncState.value;
    if (current != null && selection.active) {
      return MovieSubscriptionSelectionHeader(
        mobile: mobile,
        state: current,
        selection: selection,
        runningLocalBatch: runningLocalBatch,
        onLocalBatchChanged: onLocalBatchChanged,
      );
    }

    final filter =
        current?.filter ??
        MovieSubscriptionFilterState.initial.copyWith(status: status);
    final total = current?.paged.total ?? 0;
    final hasItems = current?.paged.items.isNotEmpty ?? false;
    final filterUpdate =
        current?.paged.filterUpdate ?? const FilterUpdateState.idle();
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(managerProvider.notifier);

    final sortButton = AppSortMenuButton<MovieSubscriptionSortField>(
      fields: MovieSubscriptionSortField.values,
      selectedField: filter.sortField,
      fieldLabelBuilder: (value) => value.label(AppLocalizations.of(context)),
      selectedDirection: filter.sortDirection,
      onSortChanged: (field, direction, _) => notifier.applyFilterState(
        filter.copyWith(sort: field!.withDirection(direction)),
      ),
      directionVisibleWhen: (field) => field?.supportsDirection ?? false,
      useDrawer: mobile,
      glassGrouped: !mobile,
    );

    final counts = ref.watch(movieSubscriptionStatusCountsProvider).value;
    final resetAllCount = (status?.supportsSearchResetAll ?? false)
        ? (counts?.countOf(status) ?? (filter.hasSearch ? 0 : total))
        : 0;
    final isBatchRunning = current?.isBatchRunning ?? false;
    final isResettingAll =
        current?.isBatchActionRunning(
          MovieSubscriptionBatchAction.resetSearch,
        ) ??
        false;

    if (!mobile) {
      return AppGlassListHeader(
        leading: AppGlassInlineSearchField(
          value: filter.search,
          hintText: l10n.subscriptionFilterSearchHint,
          clearTooltip: l10n.subscriptionFilterSearchClearTooltip,
          onSubmitted: (value) {
            final next = filter.copyWith(search: value.trim());
            if (next != filter) notifier.applyFilterState(next);
          },
        ),
        trailingMeta: AppGlassHeaderMetaText(
          key: const Key('movie-subscriptions-total-info'),
          label: l10n.subscriptionListTotalCount(total),
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            if (current != null && resetAllCount > 0)
              AppGlassHeaderButton(
                key: const Key('movie-subscriptions-reset-all-button'),
                icon: Icons.restart_alt_rounded,
                label: l10n.subscriptionResetAllAction(resetAllCount),
                isLoading: isResettingAll,
                enabled: !isBatchRunning,
                onTap: () => confirmResetAllSubscriptionsByStatus(
                  context,
                  ref,
                  status: status!,
                  count: resetAllCount,
                ),
              ),
            const _SubscriptionRulesPopoverButton(),
            sortButton,
            AppGlassHeaderButton(
              key: const Key('movie-subscriptions-enter-selection-button'),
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
      );
    }

    return AppMobileListHeader(
      key: const Key('movie-subscriptions-list-header'),
      leading: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              l10n.subscriptionListTotalCount(total),
              key: const Key('movie-subscriptions-total-info'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.captionMuted,
            ),
          ),
          SizedBox(width: context.appSpacing.xs),
          AppIconButton(
            key: const Key('movie-subscriptions-rules-button'),
            icon: const Icon(Icons.info_outline_rounded),
            size: AppIconButtonSize.inline,
            tooltip: l10n.subscriptionRulesTitle,
            semanticLabel: l10n.subscriptionRulesTitle,
            onPressed: () => _showMobileSubscriptionRulesDrawer(context, ref),
          ),
        ],
      ),
      actions: <Widget>[
        if (current != null && resetAllCount > 0)
          AppGlassIconButton(
            key: const Key('movie-subscriptions-reset-all-button'),
            icon: Icons.restart_alt_rounded,
            iconWidget: isResettingAll ? const AppInlineSpinner() : null,
            tooltip: l10n.subscriptionResetAllAction(resetAllCount),
            onPressed: isBatchRunning
                ? null
                : () => confirmResetAllSubscriptionsByStatus(
                    context,
                    ref,
                    status: status!,
                    count: resetAllCount,
                  ),
          ),
        AppGlassFilterIconButton(
          key: const Key('movie-subscriptions-filter-button'),
          summary: filter.triggerLabel(l10n),
          isActive: !filter.isPanelDefault,
          onPressed: () => showMovieSubscriptionFilterDrawer(
            context,
            filter: filter,
            onChanged: notifier.applyFilterState,
          ),
        ),
        sortButton,
        AppGlassIconButton(
          key: const Key('movie-subscriptions-enter-selection-button'),
          tooltip: l10n.baseSelect,
          icon: Icons.check_circle_outline,
          onPressed: hasItems ? selection.enterSelection : null,
        ),
      ],
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasItems,
      onRetryFilter: notifier.retryFilter,
    );
  }
}

class _ListBodySliver extends ConsumerWidget {
  const _ListBodySliver({required this.mobile, required this.selection});

  final bool mobile;
  final SelectionController<String> selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managerProvider = movieSubscriptionManagerProvider(
      ref.watch(movieSubscriptionStatusSelectionProvider),
    );
    final asyncPaged = ref.watch(
      managerProvider.select(
        (asyncState) =>
            asyncState.whenData((state) => withoutLoadMoreStatus(state.paged)),
      ),
    );
    final notifier = ref.read(managerProvider.notifier);
    final l10n = AppLocalizations.of(context);

    return SliverPagedAsyncSection<
      PagedListState<MovieSubscriptionListItemDto>,
      MovieSubscriptionListItemDto
    >(
      asyncState: asyncPaged,
      pagedOf: (paged) => paged,
      itemSpacing: context.appSpacing.sm,
      initialErrorMessage: l10n.errorSubscriptionListLoadFailed,
      emptyMessage: l10n.subscriptionListEmptyFiltered,
      emptyBuilder: (context) => _EmptyState(mobile: mobile),
      skeletonBuilder: (context) => AppSkeletonizer(
        enabled: true,
        child: Column(
          children: [
            for (var index = 0; index < 6; index++) ...[
              if (index > 0) SizedBox(height: context.appSpacing.sm),
              MovieSubscriptionRow(
                item: MovieSubscriptionListItemDto(
                  movieId: -1 - index,
                  movieNumber: 'ABC-${(index + 1).toString().padLeft(3, '0')}',
                  title: BoneMock.words(3),
                  status: MovieSubscriptionStatus.pending,
                  attemptLimit: 3,
                ),
                mobile: mobile,
                isSkeleton: true,
              ),
            ],
          ],
        ),
      ),
      onReload: notifier.reload,
      onLoadMore: notifier.loadMore,
      itemBuilder: (context, item, _) => MovieSubscriptionRow(
        item: item,
        mobile: mobile,
        selection: selection,
      ),
      showLoadMoreFooter: false,
    );
  }
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState({required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managerProvider = movieSubscriptionManagerProvider(
      ref.watch(movieSubscriptionStatusSelectionProvider),
    );
    final filter =
        ref.watch(
          managerProvider.select((asyncState) => asyncState.value?.filter),
        ) ??
        MovieSubscriptionFilterState.initial;
    final l10n = AppLocalizations.of(context);
    if (filter.hasSearch) {
      return AppEmptyState(
        key: const Key('movie-subscriptions-empty-state'),
        icon: Icons.search_off_rounded,
        message: l10n.subscriptionEmptyNoSearchMatch(filter.trimmedSearch),
      );
    }

    final (icon, title, message) = switch (filter.status) {
      MovieSubscriptionStatus.missing => (
        Icons.check_circle_outline_rounded,
        l10n.subscriptionEmptyMissingTitle,
        l10n.subscriptionEmptyMissingMessage,
      ),
      MovieSubscriptionStatus.exhausted => (
        Icons.check_circle_outline_rounded,
        l10n.subscriptionEmptyExhaustedTitle,
        l10n.subscriptionEmptyExhaustedMessage,
      ),
      MovieSubscriptionStatus.importFailed => (
        Icons.check_circle_outline_rounded,
        l10n.subscriptionEmptyImportFailedTitle,
        l10n.subscriptionEmptyImportFailedMessage,
      ),
      MovieSubscriptionStatus.failed => (
        Icons.check_circle_outline_rounded,
        l10n.subscriptionEmptyFailedTitle,
        l10n.subscriptionEmptyFailedMessage,
      ),
      MovieSubscriptionStatus.pending => (
        Icons.hourglass_empty_rounded,
        l10n.subscriptionEmptyPendingTitle,
        l10n.subscriptionEmptyPendingMessage,
      ),
      MovieSubscriptionStatus.downloading => (
        Icons.download_outlined,
        l10n.subscriptionEmptyDownloadingTitle,
        l10n.subscriptionEmptyDownloadingMessage,
      ),
      MovieSubscriptionStatus.imported => (
        Icons.inbox_outlined,
        l10n.subscriptionEmptyImportedTitle,
        l10n.subscriptionEmptyImportedMessage,
      ),
      MovieSubscriptionStatus.unknown || null => (
        Icons.bookmark_border_rounded,
        l10n.subscriptionEmptyNoneTitle,
        l10n.subscriptionEmptyNoneMessage,
      ),
    };

    return Column(
      children: [
        AppEmptyState(
          key: const Key('movie-subscriptions-empty-state'),
          icon: icon,
          title: title,
          message: message,
        ),
        if (filter.status != null) ...[
          SizedBox(height: context.appSpacing.md),
          AppButton(
            key: const Key('movie-subscriptions-empty-see-all-button'),
            label: l10n.subscriptionEmptySeeAll,
            size: AppButtonSize.small,
            variant: AppButtonVariant.secondary,
            onPressed: () => ref
                .read(movieSubscriptionStatusSelectionProvider.notifier)
                .select(null),
          ),
        ] else ...[
          SizedBox(height: context.appSpacing.md),
          AppButton(
            label: l10n.subscriptionConfigureSelectionPolicyAction,
            icon: const Icon(Icons.tune_rounded),
            size: AppButtonSize.small,
            variant: AppButtonVariant.tonal,
            onPressed: () =>
                _openDownloadSelectionPolicy(context, ref, mobile: mobile),
          ),
        ],
      ],
    );
  }
}

void _openDownloadSelectionPolicy(
  BuildContext context,
  WidgetRef ref, {
  required bool mobile,
}) {
  if (mobile) {
    context.push(mobileSettingsDownloadSelectionPath);
    return;
  }
  ref
      .read(configurationTabRequestProvider.notifier)
      .request('configuration-tab-download-selection');
  context.go(desktopConfigurationPath);
}

Future<void> _showMobileSubscriptionRulesDrawer(
  BuildContext context,
  WidgetRef ref,
) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('movie-subscriptions-rules-drawer'),
    maxHeightFactor: 0.6,
    builder: (drawerContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: _SubscriptionRulesBody(
          onConfigureSelectionPolicy: () {
            Navigator.of(drawerContext).pop();
            _openDownloadSelectionPolicy(context, ref, mobile: true);
          },
          onOpenGuide: () {
            Navigator.of(drawerContext).pop();
            openWikiGuide(context, ref, 'manual/subscriptions');
          },
        ),
      ),
    ),
  );
}

class _SubscriptionRulesPopoverButton extends ConsumerWidget {
  const _SubscriptionRulesPopoverButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AppGlassPopover(
      triggerBuilder: (context, toggle) => AppGlassHeaderButton(
        key: const Key('movie-subscriptions-rules-button'),
        icon: Icons.info_outline_rounded,
        label: l10n.subscriptionRulesAction,
        tooltip: l10n.subscriptionRulesTitle,
        onTap: toggle,
      ),
      contentBuilder: (_, close) => _SubscriptionRulesBody(
        onConfigureSelectionPolicy: () {
          close();
          _openDownloadSelectionPolicy(context, ref, mobile: false);
        },
        onOpenGuide: () {
          close();
          openWikiGuide(context, ref, 'manual/subscriptions');
        },
      ),
    );
  }
}

class _SubscriptionRulesBody extends StatelessWidget {
  const _SubscriptionRulesBody({
    required this.onConfigureSelectionPolicy,
    required this.onOpenGuide,
  });

  final VoidCallback onConfigureSelectionPolicy;
  final VoidCallback onOpenGuide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.subscriptionRulesTitle, style: context.appText.bodyBold),
        SizedBox(height: spacing.sm),
        Text(
          l10n.subscriptionQueryExplanation,
          style: context.appText.bodySoft,
        ),
        SizedBox(height: spacing.md),
        Wrap(
          spacing: spacing.md,
          runSpacing: spacing.xs,
          children: [
            AppTextButton(
              label: l10n.subscriptionConfigureSelectionPolicyAction,
              size: AppTextButtonSize.small,
              onPressed: onConfigureSelectionPolicy,
            ),
            AppTextButton(
              label: l10n.featureGuideDocsAction,
              size: AppTextButtonSize.small,
              onPressed: onOpenGuide,
            ),
          ],
        ),
      ],
    );
  }
}
