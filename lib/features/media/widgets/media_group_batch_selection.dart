import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/features/shared/data/batch_operation_dto.dart';
import 'package:sakuramedia/features/shared/presentation/batch_operation_submit.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/shared/presentation/widgets/paged_load_more_footer_sliver.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';

/// 媒体分组列表共用的 sliver 壳：描述、分页四态、骨架、加载更多页脚和底部留白。
List<Widget> mediaGroupPagedSlivers<T>({
  required BuildContext context,
  required AsyncValue<PagedListState<T>> asyncState,
  required List<T> skeletonItems,
  required Widget Function(BuildContext context, T item, int index) itemBuilder,
  required String initialErrorMessage,
  required String emptyMessage,
  required Key initialRetryKey,
  required VoidCallback onReload,
  required VoidCallback onLoadMore,
  required PagedLoadMoreFooterSnapshot? Function(WidgetRef ref) watchFooter,
  required void Function(WidgetRef ref) footerLoadMore,
  String? description,
  Key? descriptionKey,
}) {
  final spacing = context.appSpacing;
  return [
    if (description != null)
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(bottom: spacing.md),
          child: Text(
            description,
            key: descriptionKey,
            style: context.appText.caption,
          ),
        ),
      ),
    SliverPagedAsyncSection<PagedListState<T>, T>(
      asyncState: asyncState,
      pagedOf: (state) => state,
      itemSpacing: spacing.lg,
      initialErrorMessage: initialErrorMessage,
      emptyMessage: emptyMessage,
      skeletonBuilder: (context) => AppSkeletonizer(
        enabled: true,
        child: Column(
          children: [
            for (var index = 0; index < skeletonItems.length; index++) ...[
              if (index > 0) SizedBox(height: spacing.lg),
              itemBuilder(context, skeletonItems[index], index),
            ],
          ],
        ),
      ),
      initialRetryKey: initialRetryKey,
      onReload: onReload,
      onLoadMore: onLoadMore,
      itemBuilder: itemBuilder,
      showLoadMoreFooter: false,
    ),
    PagedLoadMoreFooterSliver(
      watchFooter: watchFooter,
      onLoadMore: footerLoadMore,
    ),
    SliverToBoxAdapter(child: SizedBox(height: spacing.xxl)),
    ...bottomSafeAreaSliver(context),
  ];
}

/// 重复媒体 / 多版本影片共用的组内多选与批量删除控制器。
///
/// 组卡里每个文件都可独立选，但任何一组都必须至少保留一个文件。范围选择同样
/// 受这条约束限制，避免 Shift 一次勾掉整组。
class MediaGroupBatchSelectionController<T> extends ChangeNotifier {
  MediaGroupBatchSelectionController({
    required this.currentGroups,
    required this.itemsOf,
  }) {
    _selection = SelectionController<int>(
      orderedIds: () => currentGroups()
          .expand(itemsOf)
          .map((item) => item.id)
          .toList(growable: false),
      policy: SelectionPolicy<int>(
        canSelect: (id, selected) {
          for (final group in currentGroups()) {
            final ids = itemsOf(
              group,
            ).map((item) => item.id).toList(growable: false);
            if (!ids.contains(id)) continue;
            final selectedInGroup = ids.where(selected.contains).length;
            return selectedInGroup < ids.length - 1;
          }
          return false;
        },
      ),
    )..addListener(notifyListeners);
  }

  final List<T> Function() currentGroups;
  final List<MediaListItemDto> Function(T group) itemsOf;
  late final SelectionController<int> _selection;
  bool _deleting = false;

  bool get selectionMode => _selection.active;
  Set<int> get selectedIds => _selection.selectedIds;
  bool get deleting => _deleting;

  void enterSelection() => _selection.enterSelection();
  void clearSelection() => _selection.clearSelection();
  void exitSelection() => _selection.exitSelection();
  void toggle(MediaListItemDto item) => _selection.handleSelectionTap(item.id);

  List<MediaListItemDto> selectedItems(Iterable<T> groups) {
    return [
      for (final group in groups)
        for (final item in itemsOf(group))
          if (selectedIds.contains(item.id)) item,
    ];
  }

  Future<void> deleteSelected({
    required BuildContext context,
    required WidgetRef ref,
    required List<T> groups,
    required String keyBase,
    required String confirmTitle,
    required String Function(int count) confirmMessage,
    required String changedMessage,
  }) async {
    final picked = selectedItems(groups);
    if (_deleting || picked.isEmpty) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: confirmTitle,
      message: confirmMessage(picked.length),
      confirmLabel: AppLocalizations.of(context).commonDelete,
      danger: true,
      dialogKey: Key('$keyBase-batch-confirm-dialog'),
      confirmKey: Key('$keyBase-batch-confirm'),
    );
    if (!confirmed || !context.mounted) return;
    final latest = currentGroups();
    final targets = picked.map((item) => item.id).toSet();
    final latestIds = latest.expand(itemsOf).map((i) => i.id).toSet();
    bool allIn(T group) => itemsOf(group).every((i) => targets.contains(i.id));
    if (!latestIds.containsAll(targets) || latest.any(allIn)) {
      _selection.exitSelection();
      showToast(changedMessage, tone: AppToastTone.success);
      return;
    }
    _deleting = true;
    notifyListeners();
    final submitted = await submitBatchOperation(
      context,
      ref,
      operation: BatchOperationType.mediaDelete,
      ids: targets.toList(growable: false),
    );
    if (!context.mounted) return;
    _deleting = false;
    notifyListeners();
    if (submitted) _selection.exitSelection();
  }

  Widget buildHeader(
    BuildContext context, {
    required bool mobile,
    required String keyBase,
    required int selectedCount,
    required Future<void> Function() onDeleteSelected,
  }) {
    final canAct = !_deleting && selectedCount > 0;
    final l10n = AppLocalizations.of(context);
    final label = l10n.mediaListSelectedCopies(selectedCount);
    if (mobile) {
      return AppMobileSelectionHeader(
        selectionLabel: label,
        countKey: Key('$keyBase-selected-count'),
        selectAllTooltip: l10n.mediaListClearSelection,
        selectAllKey: Key('$keyBase-clear-selection'),
        onToggleAll: canAct ? clearSelection : null,
        exitKey: Key('$keyBase-exit-selection'),
        onExitSelection: _deleting ? null : exitSelection,
      );
    }
    return AppGlassSelectionHeader(
      selectionLabel: label,
      countKey: Key('$keyBase-selected-count'),
      selectAllLabel: l10n.mediaListClearSelection,
      selectAllKey: Key('$keyBase-clear-selection'),
      onToggleAll: canAct ? clearSelection : null,
      exitKey: Key('$keyBase-exit-selection'),
      onExitSelection: _deleting ? null : exitSelection,
      actions: [
        AppGlassSelectionAction(
          key: Key('$keyBase-batch-delete'),
          label: l10n.mediaListBatchDeleteSelected,
          icon: Icons.delete_outline_rounded,
          foregroundColor: context.appTextPalette.error,
          onTap: canAct ? () => unawaited(onDeleteSelected()) : null,
        ),
      ],
    );
  }

  Widget buildBottomBar(
    BuildContext context, {
    required String keyBase,
    required int selectedCount,
    required Future<void> Function() onDeleteSelected,
  }) {
    final canAct = !_deleting && selectedCount > 0;
    return AppSelectionBottomBar(
      actions: [
        AppButton(
          key: Key('$keyBase-batch-delete'),
          label: AppLocalizations.of(context).mediaListBatchDeleteSelected,
          icon: const Icon(Icons.delete_outline_rounded),
          variant: AppButtonVariant.danger,
          isLoading: _deleting,
          onPressed: canAct ? () => unawaited(onDeleteSelected()) : null,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _selection.removeListener(notifyListeners);
    _selection.dispose();
    super.dispose();
  }
}
