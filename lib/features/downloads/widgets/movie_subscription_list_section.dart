import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_batch_actions.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_filter_sections.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_row.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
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
        return ref
                .read(movieSubscriptionManagerProvider(status))
                .value
                ?.paged
                .items
                .map((item) => item.movieNumber)
                .where((number) => number.isNotEmpty)
                .toList(growable: false) ??
            const <String>[];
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
    final managerProvider = movieSubscriptionManagerProvider(
      ref.watch(movieSubscriptionStatusSelectionProvider),
    );
    final spacing = context.appSpacing;
    final effectiveScrollController = _scrollController;
    ref.listen(managerProvider.select((value) => value.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        _selection.exitSelection();
        if (effectiveScrollController.hasClients) {
          unawaited(
            effectiveScrollController.animateTo(
              0,
              duration: context.appMotion.fast,
              curve: context.appMotion.standard,
            ),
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
          child: CustomScrollView(
            key: PageStorageKey(managerProvider),
            controller: effectiveScrollController,
            slivers: [
              SliverToBoxAdapter(
                child: AppNoticeCard(
                  leadingIcon: Icons.info_outline_rounded,
                  description: AppLocalizations.of(
                    context,
                  ).subscriptionQueryExplanation,
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
              _ListBodySliver(mobile: mobile, selection: _selection),
              PagedLoadMoreFooterSliver(
                watchFooter: (ref) => ref.watch(
                  managerProvider.select(
                    (s) => pagedLoadMoreFooterSnapshot(s.value?.paged),
                  ),
                ),
                onLoadMore: (ref) =>
                    unawaited(ref.read(managerProvider.notifier).loadMore()),
              ),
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
          state: ref.read(managerProvider).value,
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
    final isInitialLoading = asyncState.isLoading && !asyncState.hasValue;
    final filterUpdate =
        current?.paged.filterUpdate ?? const FilterUpdateState.idle();
    final l10n = AppLocalizations.of(context);

    void applyFilter(MovieSubscriptionFilterState next) =>
        unawaited(ref.read(managerProvider.notifier).applyFilterState(next));
    void refresh() => unawaited(ref.read(managerProvider.notifier).refresh());
    void retryFilter() =>
        unawaited(ref.read(managerProvider.notifier).retryFilter());

    final sortButton = AppSortMenuButton<MovieSubscriptionSortField>(
      fields: MovieSubscriptionSortField.values,
      selectedField: filter.sortField,
      fieldLabelBuilder: (value) => value.label(AppLocalizations.of(context)),
      onFieldChanged: (value) => applyFilter(filter.withSortField(value!)),
      selectedDirection: filter.sortDirection,
      onDirectionChanged: (value) =>
          applyFilter(filter.withSortDirection(value)),
      directionVisibleWhen: (field) => field?.supportsDirection ?? false,
      useDrawer: mobile,
      glassGrouped: !mobile,
      iconOnly: mobile,
      triggerKey: const Key('movie-subscriptions-sort-trigger'),
      panelKey: const Key('movie-subscriptions-sort-panel'),
      drawerKey: mobile
          ? const Key('mobile-movie-subscriptions-sort-drawer')
          : null,
      fieldKeyBuilder: (value) => Key(
        '${mobile ? 'mobile-' : ''}movie-subscriptions-sort-field-${value.name}',
      ),
      directionKeyBuilder: (value) => Key(
        '${mobile ? 'mobile-' : ''}movie-subscriptions-sort-direction-${value.name}',
      ),
    );

    if (!mobile) {
      return AppGlassListHeader(
        leading: AppGlassFilterPopover(
          panelKey: const Key('movie-subscriptions-filter-panel'),
          scrollable: true,
          isDefault: filter.isPanelDefault,
          onReset: () => applyFilter(filter.resetPanel()),
          resetKey: const Key('movie-subscriptions-filter-reset'),
          triggerKey: const Key('movie-subscriptions-filter-button'),
          label: filter.triggerLabel(l10n),
          tooltip: l10n.baseFilterTooltip,
          info: <Widget>[
            AppGlassHeaderText(
              key: const Key('movie-subscriptions-total-info'),
              label: l10n.subscriptionListTotalCount(total),
            ),
          ],
          panelBuilder: (context) => MovieSubscriptionFilterSectionGroup(
            filterState: filter,
            onChanged: applyFilter,
          ),
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            sortButton,
            AppGlassHeaderButton(
              key: const Key('movie-subscriptions-enter-selection-button'),
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              enabled: hasItems,
              onTap: hasItems ? selection.enterSelection : () {},
            ),
            AppGlassHeaderButton(
              key: const Key('movie-subscriptions-refresh-button'),
              icon: Icons.refresh_rounded,
              label: isInitialLoading
                  ? l10n.subscriptionListRefreshing
                  : l10n.commonRefresh,
              enabled: !isInitialLoading,
              onTap: isInitialLoading ? () {} : refresh,
            ),
          ],
        ),
        filterUpdate: filterUpdate,
        hasPreviousFilterItems: hasItems,
        onRetryFilter: retryFilter,
      );
    }

    return AppMobileListHeader(
      key: const Key('movie-subscriptions-list-header'),
      leading: AppMobileHeaderText(
        key: const Key('movie-subscriptions-total-info'),
        countLabel: l10n.subscriptionListTotalCount(total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: const Key('movie-subscriptions-filter-button'),
          summary: filter.triggerLabel(l10n),
          isActive: !filter.isPanelDefault,
          onPressed: () => showMovieSubscriptionFilterDrawer(
            context,
            filter: filter,
            onChanged: applyFilter,
          ),
        ),
        sortButton,
        AppGlassIconButton(
          key: const Key('movie-subscriptions-enter-selection-button'),
          tooltip: l10n.baseSelect,
          icon: Icons.check_circle_outline,
          onPressed: hasItems ? selection.enterSelection : null,
        ),
        AppGlassIconButton(
          key: const Key('movie-subscriptions-refresh-button'),
          icon: Icons.refresh_rounded,
          tooltip: isInitialLoading
              ? l10n.subscriptionListRefreshing
              : l10n.commonRefresh,
          onPressed: isInitialLoading ? null : refresh,
        ),
      ],
      filterUpdate: filterUpdate,
      hasPreviousFilterItems: hasItems,
      onRetryFilter: retryFilter,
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
      emptyBuilder: (context) => const _EmptyState(),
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
      initialRetryKey: const Key('movie-subscriptions-initial-retry-button'),
      onReload: () => unawaited(notifier.reload()),
      onLoadMore: () => unawaited(notifier.loadMore()),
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
  const _EmptyState();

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
        ],
      ],
    );
  }
}
