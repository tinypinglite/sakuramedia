import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_pane.dart';
import 'package:sakuramedia/features/downloads/widgets/manual_download_dialog.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';

/// 独立下载任务页：桌面与移动端共用内容，仅刷新容器与底部多选条不同。
class DesktopDownloadTasksPage extends ConsumerStatefulWidget {
  const DesktopDownloadTasksPage({super.key, this.initialDownloadMovieNumber});

  final String? initialDownloadMovieNumber;

  @override
  ConsumerState<DesktopDownloadTasksPage> createState() =>
      _DesktopDownloadTasksPageState();
}

class _DesktopDownloadTasksPageState
    extends ConsumerState<DesktopDownloadTasksPage> {
  late final DownloadTaskCenter _controller;
  late final SelectionController<int> _selection;
  final ScrollController _scrollController = ScrollController();
  bool? _isPageVisible;
  bool _initialized = false;
  bool _pollingStarted = false;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(downloadTaskCenterProvider.notifier);
    _selection = SelectionController<int>(
      orderedIds: () =>
          ref
              .read(downloadTaskCenterProvider)
              .value
              ?.paged
              .items
              .map((row) => row.task.id)
              .toList(growable: false) ??
          const <int>[],
    )..addListener(_handleSelectionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  void _handleSelectionChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    await _applyInitialIntent(widget.initialDownloadMovieNumber);
    if (!mounted) return;
    _initialized = true;
    if (_isPageVisible != false) {
      _pollingStarted = true;
      unawaited(_controller.startPolling());
    }
  }

  Future<void> _applyInitialIntent(String? rawMovieNumber) async {
    final movieNumber = rawMovieNumber?.trim() ?? '';
    if (movieNumber.isEmpty) return;
    await _controller.applyFilter(
      DownloadTaskFilterState(
        stateFilter: DownloadTaskStateFilter.all,
        search: movieNumber,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.valuesOf(context).enabled;
    if (_isPageVisible == isVisible) return;
    _isPageVisible = isVisible;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isPageVisible != isVisible || !_initialized) return;
      if (isVisible) {
        if (_pollingStarted) {
          unawaited(_controller.resumePolling());
        } else {
          _pollingStarted = true;
          unawaited(_controller.startPolling());
        }
      } else {
        _controller.pausePolling();
        _selection.exitSelection();
      }
    });
  }

  @override
  void didUpdateWidget(covariant DesktopDownloadTasksPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldNumber = oldWidget.initialDownloadMovieNumber?.trim() ?? '';
    final nextNumber = widget.initialDownloadMovieNumber?.trim() ?? '';
    if (oldNumber == nextNumber || nextNumber.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_applyInitialIntent(nextNumber));
      _scrollToTop();
    });
  }

  @override
  void dispose() {
    _selection
      ..removeListener(_handleSelectionChanged)
      ..dispose();
    _controller.stopPolling();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      unawaited(
        _scrollController.animateTo(
          0,
          duration: context.appMotion.fast,
          curve: context.appMotion.standard,
        ),
      );
    }
  }

  Future<void> _refresh() => _controller.refresh();

  Future<void> _openManualAdd() async {
    final result = await showManualDownloadDialog(context);
    if (result == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    showToast(
      result.response.created
          ? l10n.downloadSubmittedToClient(result.clientName)
          : l10n.downloadTaskAlreadyExists,
      tone: result.response.created ? AppToastTone.success : AppToastTone.info,
    );

    final filter =
        ref.read(downloadTaskCenterProvider).value?.filter ??
        DownloadTaskFilterState.initial;
    if (_taskVisibleUnderFilter(result.response.task, filter)) {
      await _controller.refresh();
    } else {
      await _controller.applyFilter(
        const DownloadTaskFilterState(stateFilter: DownloadTaskStateFilter.all),
      );
    }
    if (mounted) _scrollToTop();
  }

  bool _taskVisibleUnderFilter(
    DownloadTaskDto task,
    DownloadTaskFilterState filter,
  ) {
    final states = filter.stateFilter.apiValues;
    if (states != null && !states.contains(task.state)) return false;
    if (filter.clientId != null && filter.clientId != task.clientId) {
      return false;
    }
    final search = filter.normalizedSearch;
    if (search.isNotEmpty && (task.movieNumber?.trim() ?? '') != search) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(
      downloadTaskCenterProvider.select((asyncValue) {
        final state = asyncValue.value;
        return (
          filterUpdate:
              state?.paged.filterUpdate ?? const FilterUpdateState.idle(),
          hasItems: state?.paged.items.isNotEmpty ?? false,
        );
      }),
    );
    ref.listen<DownloadTaskFilterState>(
      downloadTaskCenterProvider.select(
        (value) => value.value?.filter ?? DownloadTaskFilterState.initial,
      ),
      (previous, next) {
        if (previous != null && previous != next) _scrollToTop();
      },
    );
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final slivers = buildDownloadTaskSlivers(
      onManualAdd: _openManualAdd,
      selection: _selection,
    );
    final layout = AppFixedHeaderLayout(
      header: buildDownloadTaskHeader(
        context: context,
        ref: ref,
        onManualAdd: _openManualAdd,
        selection: _selection,
      ),
      child: AppFilterResultLoadingOverlay(
        isLoading: view.filterUpdate.isLoading,
        hasPreviousItems: view.hasItems,
        child: AppPagedLoadMoreScope(
          canLoadMore: () =>
              ref
                  .read(downloadTaskCenterProvider)
                  .value
                  ?.paged
                  .canAutoLoadMore ??
              false,
          onLoadMore: _controller.loadMore,
          child: isMobile
              ? AppAdaptiveRefreshScrollView(
                  controller: _scrollController,
                  onRefresh: _refresh,
                  slivers: slivers,
                )
              : CustomScrollView(
                  controller: _scrollController,
                  slivers: <Widget>[
                    ...slivers,
                    ...bottomSafeAreaSliver(context),
                  ],
                ),
        ),
      ),
    );
    return AppPageRefreshScope(
      onRefresh: _refresh,
      child: wrapDownloadTaskSelectionBar(
        context: context,
        ref: ref,
        selection: _selection,
        child: KeyedSubtree(
          key: const Key('download-tasks-page'),
          child: layout,
        ),
      ),
    );
  }
}
