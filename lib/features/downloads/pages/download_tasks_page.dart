import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_resource_pane.dart';
import 'package:sakuramedia/features/downloads/widgets/download_task_pane.dart';
import 'package:sakuramedia/features/downloads/widgets/manual_download_dialog.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 下载页（双 Tab：「下载任务」|「资源库」），桌面与移动端共享。
class DesktopDownloadTasksPage extends ConsumerStatefulWidget {
  const DesktopDownloadTasksPage({super.key, this.initialDownloadMovieNumber});

  final String? initialDownloadMovieNumber;

  @override
  ConsumerState<DesktopDownloadTasksPage> createState() =>
      _DesktopDownloadTasksPageState();
}

class _DesktopDownloadTasksPageState
    extends ConsumerState<DesktopDownloadTasksPage>
    with SingleTickerProviderStateMixin {
  static const int _tasksTabIndex = 0;
  static const int _resourcesTabIndex = 1;

  late final TabController _tabController;
  DownloadTaskCenter? _activeTaskController;
  late final SelectionController<int> _taskSelection;
  late final SelectionController<int> _resourceSelection;
  final ScrollController _taskScrollController = ScrollController();
  final ScrollController _resourceScrollController = ScrollController();

  bool? _isPageVisible;
  bool _initialized = false;
  bool _pollingStarted = false;
  bool _resourceTabVisited = false;
  int _lastTabIndex = _tasksTabIndex;

  /// 每次读取当前存活的 [DownloadTaskCenter]：若外部触发过 invalidate 重建，
  /// 及时丢弃旧实例引用并重置轮询标记，避免操作落到已销毁 Notifier 上。
  DownloadTaskCenter get _taskController {
    final current = ref.read(downloadTaskCenterProvider.notifier);
    if (!identical(_activeTaskController, current)) {
      _activeTaskController = current;
      _pollingStarted = false;
    }
    return current;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(_handleTabChanged);
    _activeTaskController = ref.read(downloadTaskCenterProvider.notifier);
    _taskSelection = SelectionController<int>(
      orderedIds: () {
        final items = ref.read(downloadTaskCenterProvider).value?.paged.items;
        return items == null
            ? const <int>[]
            : [for (final row in items) row.task.id];
      },
    )..addListener(_handleSelectionChanged);
    _resourceSelection = SelectionController<int>(
      orderedIds: () {
        final items = ref
            .read(downloadResourceLibraryProvider)
            .value
            ?.paged
            .items;
        return items == null
            ? const <int>[]
            : [for (final item in items) item.recordId];
      },
    )..addListener(_handleSelectionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initialize();
    });
  }

  void _handleSelectionChanged() {
    if (mounted) setState(() {});
  }

  void _handleTabChanged() {
    final nextIndex = _tabController.index;
    if (nextIndex == _lastTabIndex) return;
    _lastTabIndex = nextIndex;
    _taskSelection.exitSelection();
    _resourceSelection.exitSelection();
    if (nextIndex == _resourcesTabIndex && !_resourceTabVisited) {
      setState(() => _resourceTabVisited = true);
    }
    _syncPollingState();
  }

  void _syncPollingState() {
    if (!_initialized) return;
    final controller = _taskController;
    final shouldPoll =
        _isPageVisible != false && _tabController.index == _tasksTabIndex;
    if (shouldPoll) {
      if (_pollingStarted) {
        controller.resumePolling();
      } else {
        _pollingStarted = true;
        controller.startPolling();
      }
    } else if (_pollingStarted) {
      controller.pausePolling();
    }
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    await _applyInitialIntent(widget.initialDownloadMovieNumber);
    if (!mounted) return;
    _initialized = true;
    _syncPollingState();
  }

  Future<void> _applyInitialIntent(String? rawMovieNumber) async {
    final movieNumber = rawMovieNumber?.trim() ?? '';
    if (movieNumber.isEmpty) return;
    if (_tabController.index != _tasksTabIndex) {
      _tabController.animateTo(_tasksTabIndex);
    }
    await _taskController.applyFilter(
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
      if (!isVisible) {
        _taskSelection.exitSelection();
        _resourceSelection.exitSelection();
      }
      _syncPollingState();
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
      _applyInitialIntent(nextNumber);
      _scrollToTop(_taskScrollController);
    });
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChanged)
      ..dispose();
    _taskSelection
      ..removeListener(_handleSelectionChanged)
      ..dispose();
    _resourceSelection
      ..removeListener(_handleSelectionChanged)
      ..dispose();
    _activeTaskController?.stopPolling();
    _taskScrollController.dispose();
    _resourceScrollController.dispose();
    super.dispose();
  }

  void _scrollToTop(ScrollController controller) {
    if (controller.hasClients) {
      controller.animateTo(
        0,
        duration: context.appMotion.fast,
        curve: context.appMotion.standard,
      );
    }
  }

  Future<void> _refreshCurrentTab() {
    if (_tabController.index == _resourcesTabIndex) {
      return ref.read(downloadResourceLibraryProvider.notifier).refresh();
    }
    return _taskController.refresh();
  }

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
      await _taskController.refresh();
    } else {
      await _taskController.applyFilter(
        const DownloadTaskFilterState(stateFilter: DownloadTaskStateFilter.all),
      );
    }
    if (_resourceTabVisited) {
      ref.invalidate(downloadResourceLibraryProvider);
    }
    if (mounted) _scrollToTop(_taskScrollController);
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
    final l10n = AppLocalizations.of(context);
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final taskView = ref.watch(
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
        if (previous != null && previous != next) {
          _taskSelection.exitSelection();
          _scrollToTop(_taskScrollController);
        }
      },
    );
    if (_resourceTabVisited) {
      ref.listen<DownloadResourceFilterState>(
        downloadResourceLibraryProvider.select(
          (value) => value.value?.filter ?? DownloadResourceFilterState.initial,
        ),
        (previous, next) {
          if (previous != null && previous != next) {
            _resourceSelection.exitSelection();
            _scrollToTop(_resourceScrollController);
          }
        },
      );
    }

    final taskSlivers = buildDownloadTaskSlivers(
      onManualAdd: _openManualAdd,
      selection: _taskSelection,
    );
    final tasksLayout = AppFixedHeaderLayout(
      header: buildDownloadTaskHeader(
        context: context,
        ref: ref,
        onManualAdd: _openManualAdd,
        selection: _taskSelection,
      ),
      child: AppFilterResultLoadingOverlay(
        isLoading: taskView.filterUpdate.isLoading,
        hasPreviousItems: taskView.hasItems,
        child: isMobile
            ? AppAdaptiveRefreshScrollView(
                controller: _taskScrollController,
                onRefresh: () => _taskController.refresh(),
                slivers: taskSlivers,
              )
            : CustomScrollView(
                controller: _taskScrollController,
                slivers: <Widget>[
                  ...taskSlivers,
                  ...bottomSafeAreaSliver(context),
                ],
              ),
      ),
    );
    final tasksTabContent = wrapDownloadTaskSelectionBar(
      context: context,
      ref: ref,
      selection: _taskSelection,
      child: tasksLayout,
    );

    return AppPageRefreshScope(
      onRefresh: _refreshCurrentTab,
      child: KeyedSubtree(
        key: const Key('download-tasks-page'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTabBar(
              controller: _tabController,
              tabs: <Widget>[
                Tab(
                  key: const Key('download-tab-tasks'),
                  text: l10n.downloadTabTasks,
                ),
                Tab(
                  key: const Key('download-tab-resources'),
                  text: l10n.downloadTabResourceLibrary,
                ),
              ],
            ),
            SizedBox(height: context.appSpacing.lg),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: <Widget>[
                  _TabLoadMoreScope(
                    controller: _tabController,
                    tabIndex: _tasksTabIndex,
                    canLoadMore: () =>
                        ref
                            .read(downloadTaskCenterProvider)
                            .value
                            ?.paged
                            .canAutoLoadMore ??
                        false,
                    onLoadMore: () => _taskController.loadMore(),
                    child: AppKeepAlive(child: tasksTabContent),
                  ),
                  _TabLoadMoreScope(
                    controller: _tabController,
                    tabIndex: _resourcesTabIndex,
                    canLoadMore: () => _resourceTabVisited
                        ? (ref
                                  .read(downloadResourceLibraryProvider)
                                  .value
                                  ?.paged
                                  .canAutoLoadMore ??
                              false)
                        : false,
                    onLoadMore: () => ref
                        .read(downloadResourceLibraryProvider.notifier)
                        .loadMore(),
                    child: AppKeepAlive(
                      child: _resourceTabVisited
                          ? DownloadResourcePane(
                              scrollController: _resourceScrollController,
                              selection: _resourceSelection,
                              onRefresh: () => ref
                                  .read(
                                    downloadResourceLibraryProvider.notifier,
                                  )
                                  .refresh(),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabLoadMoreScope extends StatelessWidget {
  const _TabLoadMoreScope({
    required this.controller,
    required this.tabIndex,
    required this.canLoadMore,
    required this.onLoadMore,
    required this.child,
  });

  final TabController controller;
  final int tabIndex;
  final bool Function() canLoadMore;
  final Future<void> Function() onLoadMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) => AppPagedLoadMoreScope(
        enabled: controller.index == tabIndex,
        canLoadMore: canLoadMore,
        onLoadMore: onLoadMore,
        child: child!,
      ),
    );
  }
}
