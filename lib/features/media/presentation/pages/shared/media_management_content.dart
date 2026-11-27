import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/media/presentation/media_browse_filter_state.dart';
import 'package:sakuramedia/features/media/presentation/providers/duplicate_media_provider.dart';
import 'package:sakuramedia/features/media/presentation/providers/invalid_media_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/media/presentation/providers/media_browse_provider.dart';
import 'package:sakuramedia/features/media/presentation/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/media/presentation/providers/multi_version_movies_provider.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/duplicate_media_section.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/invalid_media_section.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_list_section.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_management_row_actions.dart';
import 'package:sakuramedia/features/media/presentation/actions/media_video_mutation_report.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_transfer_target_dialog.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/media_tag_assignment_editor.dart';
import 'package:sakuramedia/features/media/presentation/widgets/shared/multi_version_movies_section.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/videos/presentation/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 删除媒体后同步 videos 域缓存的统一入口（共享规则见
/// `media_video_mutation_report.dart`）。
void _reportDeletedPornboxVideos(
  WidgetRef ref,
  Iterable<MediaListItemDto> items,
) {
  reportDeletedVideoItems(
    items,
    ref.read(videoMutationEventsProvider.notifier).reportDeleted,
  );
}

/// 只让分页加载的启用状态跟随当前 tab，避免 tab 切换时重建整页内容。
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

/// 「媒体管理」双端共享内容（桌面 / 移动壳收敛的 content 层）。
///
/// 提供媒体列表、重复媒体、多版本影片和失效媒体管理。
class MediaManagementContent extends ConsumerStatefulWidget {
  const MediaManagementContent({
    super.key,
    String? keyPrefix,
    Key? rootKey,
    this.onOpenMovieDetail,
    this.onOpenVideoCollectionDetail,
    this.mobile = false,
  }) : keyPrefix =
           keyPrefix ??
           (mobile ? 'mobile-media-management' : 'media-management'),
       rootKey =
           rootKey ??
           (mobile
               ? const Key('mobile-media-management-page')
               : const Key('desktop-media-management-page'));

  final String keyPrefix;
  final Key rootKey;
  final void Function(BuildContext context, String movieNumber)?
  onOpenMovieDetail;
  final void Function(BuildContext context, int collectionId)?
  onOpenVideoCollectionDetail;
  final bool mobile;

  @override
  ConsumerState<MediaManagementContent> createState() =>
      _MediaManagementContentState();
}

class _MediaManagementContentState extends ConsumerState<MediaManagementContent>
    with SingleTickerProviderStateMixin {
  static const int _duplicateTabIndex = 1;
  static const int _versionsTabIndex = 2;

  late final TabController _tabController;
  MediaListItemKind _duplicateKind = MediaListItemKind.jav;
  final ValueNotifier<bool> _includeVr = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _includeFc2 = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _includeProcessed = ValueNotifier<bool>(false);
  // 四个 tab 各持一个滚动控制器：TabBarView 的页面会被保活，共用一个控制器
  // 会同时挂到多个滚动视图上。
  final ScrollController _listScrollController = ScrollController();
  final ScrollController _duplicateScrollController = ScrollController();
  final ScrollController _versionsScrollController = ScrollController();
  final ScrollController _invalidScrollController = ScrollController();
  late final SelectionController<int> _selection;

  bool _isDeleting = false;
  bool _isTransferring = false;
  bool _isResettingThumbnails = false;
  final ValueNotifier<int?> _deletingMediaId = ValueNotifier<int?>(null);
  final ValueNotifier<int?> _transferringMediaId = ValueNotifier<int?>(null);
  final ValueNotifier<int?> _retryingThumbnailMediaId = ValueNotifier<int?>(
    null,
  );
  String? _refreshError;

  MultiVersionMoviesQuery get _versionsQuery => (
    includeVr: _includeVr.value,
    includeFc2: _includeFc2.value,
    includeProcessed: _includeProcessed.value,
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _selection = SelectionController<int>(
      orderedIds: () =>
          (ref.read(mediaBrowseProvider).value?.paged.items ??
                  const <MediaListItemDto>[])
              .map((item) => item.id)
              .toList(growable: false),
    );
    _includeVr.addListener(_onVersionsFilterChanged);
    _includeFc2.addListener(_onVersionsFilterChanged);
    _includeProcessed.addListener(_onVersionsFilterChanged);
  }

  @override
  void dispose() {
    _includeVr
      ..removeListener(_onVersionsFilterChanged)
      ..dispose();
    _includeFc2
      ..removeListener(_onVersionsFilterChanged)
      ..dispose();
    _includeProcessed
      ..removeListener(_onVersionsFilterChanged)
      ..dispose();
    _tabController.dispose();
    _listScrollController.dispose();
    _duplicateScrollController.dispose();
    _versionsScrollController.dispose();
    _invalidScrollController.dispose();
    _selection.dispose();
    _deletingMediaId.dispose();
    _transferringMediaId.dispose();
    _retryingThumbnailMediaId.dispose();
    super.dispose();
  }

  void _onVersionsFilterChanged() => setState(() {});

  void _openMovieDetail(BuildContext context, String movieNumber) {
    final override = widget.onOpenMovieDetail;
    if (override != null) {
      override(context, movieNumber);
      return;
    }
    (widget.mobile
            ? MobileRoutes.movieDetail(movieNumber: movieNumber)
            : DesktopRoutes.movieDetail(movieNumber: movieNumber))
        .push(context);
  }

  void _openVideoCollectionDetail(BuildContext context, int collectionId) {
    final override = widget.onOpenVideoCollectionDetail;
    if (override != null) {
      override(context, collectionId);
      return;
    }
    (widget.mobile
            ? MobileRoutes.videoCollectionDetail(collectionId: collectionId)
            : DesktopRoutes.videoCollectionDetail(collectionId: collectionId))
        .push(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keyPrefix = widget.keyPrefix;
    final mobile = widget.mobile;
    final versionsProvider = multiVersionMoviesProvider(_versionsQuery);

    ref.listen(mediaBrowseProvider.select((value) => value.value?.filter), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        _selection.exitSelection();
        if (_tabController.index == 0 && _listScrollController.hasClients) {
          unawaited(
            _listScrollController.animateTo(
              0,
              duration: context.appMotion.fast,
              curve: context.appMotion.standard,
            ),
          );
        }
      }
    });

    return AppPageRefreshScope(
      onRefresh: _refreshAll,
      child: Column(
        key: widget.rootKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTabBar(
            controller: _tabController,
            tabs: [
              Tab(key: Key('$keyPrefix-tab-list'), text: l10n.mediaListTabList),
              Tab(
                key: Key('$keyPrefix-tab-duplicates'),
                text: l10n.mediaListTabDuplicates,
              ),
              Tab(
                key: Key('$keyPrefix-tab-versions'),
                text: l10n.mediaListTabVersions,
              ),
              Tab(
                key: Key('$keyPrefix-tab-maintenance'),
                text: l10n.mediaListTabInvalid,
              ),
            ],
          ),
          SizedBox(height: context.appSpacing.lg),
          Expanded(
            // TabBarView 支持左右滑动切换 tab；页面用 AppKeepAlive 保活，
            // 各 tab 的滚动位置与页内状态在本次访问内保留。
            child: TabBarView(
              key: Key('$keyPrefix-tab-view'),
              controller: _tabController,
              children: [
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: 0,
                  canLoadMore: () =>
                      ref
                          .read(mediaBrowseProvider)
                          .value
                          ?.paged
                          .canAutoLoadMore ??
                      false,
                  onLoadMore: () =>
                      ref.read(mediaBrowseProvider.notifier).loadMore(),
                  child: AppKeepAlive(
                    child: MediaListSection(
                      scrollController: _listScrollController,
                      isDeleting: _isDeleting,
                      isTransferring: _isTransferring,
                      isResettingThumbnails: _isResettingThumbnails,
                      onBatchDelete: _openBatchDeleteDialog,
                      onBatchTransfer: _openBatchTransferDialog,
                      onBatchResetThumbnails: _openBatchThumbnailResetDialog,
                      onRefresh: _refreshAll,
                      onOpenMovieDetail: _openMovieDetail,
                      keyPrefix: keyPrefix,
                      mobile: mobile,
                      selection: _selection,
                      onDeleteItem: _openSingleDeleteDialog,
                      deletingItemId: _deletingMediaId,
                      onTransferItem: (item) => _submitTransfer(
                        mediaIds: [item.id],
                        markRowLoading: true,
                      ),
                      transferringItemId: _transferringMediaId,
                      onRetryThumbnails: _handleItemThumbnailAction,
                      retryingThumbnailMediaId: _retryingThumbnailMediaId,
                      onOpenRowActions: _openMediaRowActions,
                      onEditTags: (item) =>
                          _editMediaTags(item, mobile: mobile),
                    ),
                  ),
                ),
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: _duplicateTabIndex,
                  canLoadMore: () =>
                      ref
                          .read(duplicateMediaProvider(_duplicateKind))
                          .value
                          ?.canAutoLoadMore ??
                      false,
                  onLoadMore: () => ref
                      .read(duplicateMediaProvider(_duplicateKind).notifier)
                      .loadMore(),
                  child: AppKeepAlive(
                    child: DuplicateMediaSection(
                      key: Key('$keyPrefix-duplicate-media-section'),
                      scrollController: _duplicateScrollController,
                      kind: _duplicateKind,
                      onKindChanged: (next) {
                        if (_duplicateKind == next) return;
                        setState(() => _duplicateKind = next);
                        if (_duplicateScrollController.hasClients) {
                          unawaited(
                            _duplicateScrollController.animateTo(
                              0,
                              duration: context.appMotion.fast,
                              curve: context.appMotion.standard,
                            ),
                          );
                        }
                      },
                      keyPrefix: keyPrefix,
                      mobile: mobile,
                      onRefresh: _refreshAll,
                      refreshError: _refreshError,
                      onOpenMovieDetail: _openMovieDetail,
                      onOpenVideoCollectionDetail: _openVideoCollectionDetail,
                    ),
                  ),
                ),
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: _versionsTabIndex,
                  canLoadMore: () =>
                      ref.read(versionsProvider).value?.canAutoLoadMore ??
                      false,
                  onLoadMore: () =>
                      ref.read(versionsProvider.notifier).loadMore(),
                  child: AppKeepAlive(
                    child: MultiVersionMoviesSection(
                      includeVr: _includeVr,
                      includeFc2: _includeFc2,
                      includeProcessed: _includeProcessed,
                      scrollController: _versionsScrollController,
                      keyPrefix: keyPrefix,
                      mobile: mobile,
                      onOpenMovieDetail: _openMovieDetail,
                      refreshError: _refreshError,
                      onRefresh: _refreshAll,
                    ),
                  ),
                ),
                _TabLoadMoreScope(
                  controller: _tabController,
                  tabIndex: 3,
                  canLoadMore: () =>
                      ref
                          .read(invalidMediaProvider)
                          .value
                          ?.paged
                          .canAutoLoadMore ??
                      false,
                  onLoadMore: () =>
                      ref.read(invalidMediaProvider.notifier).loadMore(),
                  child: AppKeepAlive(
                    child: InvalidMediaSection(
                      key: Key('$keyPrefix-invalid-media-section'),
                      scrollController: _invalidScrollController,
                      onOpenMovieDetail: _openMovieDetail,
                      mobile: mobile,
                      refreshError: _refreshError,
                      onRefresh: _refreshAll,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshAll() async {
    final currentTab = _tabController.index;
    final refreshes = <Future<String?>>[
      ref.read(mediaBrowseProvider.notifier).refresh(),
      ref.read(invalidMediaProvider.notifier).refresh(),
      ref.read(mediaLibrariesProvider.notifier).refresh(),
    ];
    if (currentTab == _duplicateTabIndex) {
      refreshes.add(
        ref.read(duplicateMediaProvider(_duplicateKind).notifier).refresh(),
      );
    } else if (currentTab == _versionsTabIndex) {
      refreshes.add(
        ref.read(multiVersionMoviesProvider(_versionsQuery).notifier).refresh(),
      );
    }
    final results = await Future.wait<String?>(refreshes);
    if (!mounted) return;
    setState(() {
      _refreshError = switch (currentTab) {
        _duplicateTabIndex || _versionsTabIndex => results[3],
        3 => results[1],
        _ => null,
      };
    });
  }

  Future<void> _openBatchDeleteDialog() async {
    if (_isDeleting) return;
    final l10n = AppLocalizations.of(context);
    final selectedIds = _selection.selectedIds.toList(growable: false);
    if (selectedIds.isEmpty) return;

    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: const Key('media-management-batch-delete-dialog'),
      confirmKey: const Key('media-management-batch-delete-confirm-button'),
      cancelKey: const Key('media-management-batch-delete-cancel-button'),
      title: l10n.mediaListBatchDeleteTitle,
      message: l10n.mediaListBatchDeleteMessage(selectedIds.length),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.mediaDelete,
      ids: selectedIds,
    );
    if (!mounted) return;
    setState(() => _isDeleting = false);
    if (submitted) _selection.exitSelection();
  }

  Future<void> _openSingleDeleteDialog(MediaListItemDto item) async {
    if (_deletingMediaId.value != null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: Key('media-management-delete-dialog-${item.id}'),
      confirmKey: Key('media-management-delete-confirm-${item.id}'),
      cancelKey: Key('media-management-delete-cancel-${item.id}'),
      title: l10n.mediaListDeleteTitle,
      message: l10n.mediaListDeleteMessage(item.fileName),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !mounted) return;

    _deletingMediaId.value = item.id;
    try {
      await ref.read(mediaBrowseProvider.notifier).deleteMediaFile(item);
      _reportDeletedPornboxVideos(ref, [item]);
      if (mounted) {
        showToast(l10n.mediaListDeleteSuccess, tone: AppToastTone.success);
      }
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaListDeleteFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted && _deletingMediaId.value == item.id) {
        _deletingMediaId.value = null;
      }
    }
  }

  Future<void> _openBatchTransferDialog() async {
    if (_selection.selectedIds.isEmpty) return;
    await _submitTransfer(
      mediaIds: _selection.selectedIds.toList(growable: false),
      clearSelectionOnSuccess: true,
    );
  }

  /// 单条与批量共用的迁移：取候选 → 选目标库 → 提交任务。
  Future<void> _submitTransfer({
    required List<int> mediaIds,
    bool clearSelectionOnSuccess = false,
    bool markRowLoading = false,
  }) async {
    if (_isTransferring || mediaIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isTransferring = true);
    if (markRowLoading) _transferringMediaId.value = mediaIds.first;
    try {
      final mediaApi = ref.read(mediaApiProvider);
      final candidates = await mediaApi.getMediaTransferCandidates(
        mediaIds: mediaIds,
      );
      if (!mounted) return;
      setState(() => _isTransferring = false);
      // 选目标库期间不显示卡片 loading，避免转圈一直转。
      if (markRowLoading) _transferringMediaId.value = null;
      if (candidates.targets.isEmpty) {
        showToast(l10n.mediaListTransferNoTarget, tone: AppToastTone.warning);
        return;
      }
      final targetLibraryId = await showMediaTransferTargetDialog(
        context,
        selectedCount: mediaIds.length,
        candidates: candidates,
      );
      if (targetLibraryId == null || !mounted) return;
      setState(() => _isTransferring = true);
      if (markRowLoading) _transferringMediaId.value = mediaIds.first;
      final accepted = await mediaApi.createMediaTransfer(
        mediaIds: mediaIds,
        targetLibraryId: targetLibraryId,
      );
      if (!mounted) return;
      if (clearSelectionOnSuccess) _selection.exitSelection();
      showToast(
        l10n.mediaListTransferSubmitted(accepted.taskRunId),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaListTransferSubmitFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isTransferring = false);
        if (markRowLoading) _transferringMediaId.value = null;
      }
    }
  }

  Future<void> _openBatchThumbnailResetDialog() async {
    if (_isResettingThumbnails) return;
    final l10n = AppLocalizations.of(context);
    if (_selection.selectedIds.isEmpty) return;
    final selectedIds = _selection.selectedIds.toList(growable: false);
    // 「已完成」筛选下的同一入口是破坏性的重新生成：删除已有缩略图后再生成。
    final filter =
        ref.read(mediaBrowseProvider).value?.filter ??
        MediaBrowseFilterState.initial;
    final force =
        filter.thumbnailGenerationState ==
        MediaBrowseThumbnailGenerationFilter.succeeded;

    final confirmed = await showAppConfirmDialog(
      context,
      dialogKey: const Key('media-management-batch-reset-thumbnails-dialog'),
      confirmKey: const Key(
        'media-management-batch-reset-thumbnails-confirm-button',
      ),
      cancelKey: const Key(
        'media-management-batch-reset-thumbnails-cancel-button',
      ),
      title: force
          ? l10n.mediaListThumbnailRegenerateTitle
          : l10n.mediaListThumbnailRetryTitle,
      message: force
          ? l10n.mediaListThumbnailBatchRegenerateMessage(selectedIds.length)
          : l10n.mediaListThumbnailBatchRetryMessage(selectedIds.length),
      confirmLabel: force
          ? l10n.mediaListThumbnailRegenerateConfirm
          : l10n.commonRetry,
    );
    if (!confirmed || !mounted) return;

    await _resetThumbnails(
      mediaIds: selectedIds,
      clearSelectionOnSuccess: true,
      force: force,
    );
  }

  /// 单项缩略图操作分发：失败态直接重试（保持原行为）；已完成态先确认再删除重生成。
  Future<void> _handleItemThumbnailAction(MediaListItemDto item) async {
    final force =
        item.thumbnailGenerationState ==
        MediaThumbnailGenerationState.succeeded;
    if (force) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        dialogKey: const Key(
          'media-management-single-regenerate-thumbnails-dialog',
        ),
        confirmKey: const Key(
          'media-management-single-regenerate-thumbnails-confirm-button',
        ),
        cancelKey: const Key(
          'media-management-single-regenerate-thumbnails-cancel-button',
        ),
        title: l10n.mediaListThumbnailRegenerateTitle,
        message: l10n.mediaListThumbnailSingleRegenerateMessage,
        confirmLabel: l10n.mediaListThumbnailRegenerateConfirm,
      );
      if (!confirmed || !mounted) return;
    }
    await _resetThumbnails(
      mediaIds: [item.id],
      markRowLoading: true,
      force: force,
    );
  }

  /// 移动端卡片「更多」：先弹带中文标签的底部操作表，再把动作派发到现有实现。
  ///
  /// 桌面端不用：行内平铺图标 + hover tooltip 已经自解释。
  Future<void> _openMediaRowActions(MediaListItemDto item) async {
    final state = item.thumbnailGenerationState;
    final l10n = AppLocalizations.of(context);
    final retryLabel = switch (state) {
      MediaThumbnailGenerationState.terminal =>
        l10n.mediaListActionRetryThumbnails,
      MediaThumbnailGenerationState.succeeded =>
        l10n.mediaListActionRegenerateThumbnails,
      _ => null,
    };
    final action = await showMediaManagementRowActions(
      context: context,
      title: item.displayHeading(l10n),
      titleSubtitle: item.displaySubtitle,
      retryThumbnailsLabel: retryLabel,
      retryThumbnailsSubtitle: switch (state) {
        MediaThumbnailGenerationState.terminal =>
          l10n.mediaListRowActionRetrySubtitle,
        MediaThumbnailGenerationState.succeeded =>
          l10n.mediaListRowActionRegenerateSubtitle,
        _ => null,
      },
      showEditTags: item.isJav,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case MediaManagementRowAction.editTags:
        await _editMediaTags(item, mobile: true);
      case MediaManagementRowAction.retryThumbnails:
        await _handleItemThumbnailAction(item);
      case MediaManagementRowAction.transfer:
        await _submitTransfer(mediaIds: [item.id], markRowLoading: true);
      case MediaManagementRowAction.delete:
        await _openSingleDeleteDialog(item);
    }
  }

  Future<void> _editMediaTags(
    MediaListItemDto item, {
    required bool mobile,
  }) async {
    if (!item.isJav) return;
    final assignment = await showMediaTagAssignmentEditor(
      context,
      mediaId: item.id,
      mobile: mobile,
    );
    if (assignment == null || !mounted) return;
    ref
        .read(mediaBrowseProvider.notifier)
        .applyTagAssignment(
          mediaId: item.id,
          tags: assignment.tags,
          isManuallyManaged: assignment.isManuallyManaged,
        );
    showToast(
      AppLocalizations.of(context).mediaTagsAssignmentSaved,
      tone: AppToastTone.success,
    );
  }

  /// 批量与单项共用的缩略图重置：置忙、重置、清选、刷新，并按结果提示。
  Future<void> _resetThumbnails({
    required List<int> mediaIds,
    bool clearSelectionOnSuccess = false,
    bool markRowLoading = false,
    bool force = false,
  }) async {
    if (_isResettingThumbnails) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isResettingThumbnails = true);
    if (markRowLoading) _retryingThumbnailMediaId.value = mediaIds.first;
    try {
      final resetCount = await ref
          .read(mediaApiProvider)
          .resetMediaThumbnails(mediaIds: mediaIds, force: force);
      if (!mounted) return;
      if (clearSelectionOnSuccess) _selection.exitSelection();
      if (resetCount == 0) {
        showToast(
          force
              ? l10n.mediaListThumbnailNothingToRegenerate
              : l10n.mediaListThumbnailNothingToRetry,
          tone: AppToastTone.warning,
        );
      } else if (force) {
        showToast(
          l10n.mediaListThumbnailRegenerateSubmitted(resetCount),
          tone: AppToastTone.success,
        );
      } else {
        showToast(
          l10n.mediaListThumbnailRetrySubmitted(resetCount),
          tone: AppToastTone.success,
        );
      }
      // 刷新失败由列表 Header 的 AppFilterUpdateBar 单通道呈现，保留旧列表。
      await ref.read(mediaBrowseProvider.notifier).refresh();
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: force
                ? l10n.mediaListThumbnailRegenerateFailed
                : l10n.mediaListThumbnailRetryFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        if (markRowLoading) _retryingThumbnailMediaId.value = null;
        setState(() => _isResettingThumbnails = false);
      }
    }
  }
}
