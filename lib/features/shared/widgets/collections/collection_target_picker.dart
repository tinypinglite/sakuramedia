import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_header.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';

/// 从一个合集列表里选一个目标合集。返回选中的合集；取消返回 `null`。
///
/// 只负责「选中并返回」，实际成员写入由调用方执行（批量加入合集场景）。
/// 切片、时刻、视频三处的「加入合集」选择器共用此组件，各域只提供数据源、
/// 行文案和「新建合集」入口；数据源经 [watchCollections] 监听各自 overview
/// provider，与列表页共享缓存。
Future<T?> showCollectionTargetPicker<T extends Object>({
  required BuildContext context,
  required AsyncValue<List<T>> Function(WidgetRef ref) watchCollections,
  required int Function(T value) idOf,
  required String Function(T value) nameOf,
  required String Function(T value) countTextOf,
  required String optionKeyPrefix,
  required Future<T?> Function(BuildContext context, bool isDrawer) onCreate,
  int? excludedCollectionId,
  AppAdaptiveModalVariant variant = AppAdaptiveModalVariant.auto,
  Key? drawerKey,
  String? searchHint,
  String? emptyMessage,
  String? noMatchMessage,
  String? createAndAddLabel,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppAdaptiveModal<T>(
    context: context,
    variant: variant,
    drawerKey: drawerKey,
    desktopWidth: 420,
    mobileMaxHeightFactor: 0.7,
    showDesktopCloseButton: true,
    builder: (_) => _CollectionTargetPicker<T>(
      watchCollections: watchCollections,
      idOf: idOf,
      nameOf: nameOf,
      countTextOf: countTextOf,
      optionKeyPrefix: optionKeyPrefix,
      onCreate: onCreate,
      excludedCollectionId: excludedCollectionId,
      searchHint: searchHint ?? l10n.widgetCollectionPickerSearchHint,
      emptyMessage: emptyMessage ?? l10n.widgetCollectionPickerEmpty,
      noMatchMessage: noMatchMessage ?? l10n.widgetCollectionPickerNoMatch,
      createAndAddLabel:
          createAndAddLabel ?? l10n.widgetCollectionPickerCreateAndAdd,
    ),
  );
}

class _CollectionTargetPicker<T extends Object> extends ConsumerWidget {
  const _CollectionTargetPicker({
    required this.watchCollections,
    required this.idOf,
    required this.nameOf,
    required this.countTextOf,
    required this.optionKeyPrefix,
    required this.onCreate,
    required this.excludedCollectionId,
    required this.searchHint,
    required this.emptyMessage,
    required this.noMatchMessage,
    required this.createAndAddLabel,
  });

  final AsyncValue<List<T>> Function(WidgetRef ref) watchCollections;
  final int Function(T value) idOf;
  final String Function(T value) nameOf;
  final String Function(T value) countTextOf;
  final String optionKeyPrefix;
  final Future<T?> Function(BuildContext context, bool isDrawer) onCreate;
  final int? excludedCollectionId;
  final String searchHint;
  final String emptyMessage;
  final String noMatchMessage;
  final String createAndAddLabel;

  Future<void> _createAndPick(BuildContext context) async {
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final created = await onCreate(context, isDrawer);
    if (created != null && context.mounted) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = Theme.of(context).colorScheme.primary;
    return CollectionPickerResults<T>(
      collections: watchCollections(ref),
      chrome: (
        keyPrefix: 'collection-target-picker',
        emptyMessage: emptyMessage,
      ),
      nameOf: nameOf,
      searchHint: searchHint,
      noMatchMessage: noMatchMessage,
      where: (collection) => idOf(collection) != excludedCollectionId,
      rowsBuilder: (context, visible) => [
        for (final collection in visible)
          AppPickerIosRow(
            optionKey: Key('$optionKeyPrefix${idOf(collection)}'),
            title: nameOf(collection),
            trailingText: countTextOf(collection),
            trailingIcon: Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: context.appTextPalette.muted,
            ),
            onTap: () => Navigator.of(context).pop(collection),
          ),
        AppPickerIosRow(
          leading: Icon(Icons.add_circle_outline_rounded, color: accent),
          title: createAndAddLabel,
          titleColor: accent,
          onTap: () => _createAndPick(context),
          optionKey: const Key('collection-target-picker-create-button'),
        ),
      ],
    );
  }
}

/// 合集选择器的 key 前缀和空态文案。
typedef CollectionPickerChrome = ({String keyPrefix, String emptyMessage});

/// 合集选择器共享的搜索框、列表壳和 loading / error / empty 状态。
///
/// 行内容和空态附加行由调用方通过 [rowsBuilder] 提供，返回类型仍由弹层负责。
class CollectionPickerResults<T extends Object> extends StatefulWidget {
  const CollectionPickerResults({
    super.key,
    required this.collections,
    required this.chrome,
    required this.nameOf,
    required this.rowsBuilder,
    this.where,
    this.searchHint,
    this.noMatchMessage,
  });

  final AsyncValue<List<T>> collections;
  final CollectionPickerChrome chrome;
  final String Function(T value) nameOf;
  final bool Function(T value)? where;
  final String? searchHint;
  final String? noMatchMessage;

  /// 生成过滤后的列表行；空/错误状态由本组件统一包裹。
  final List<Widget> Function(BuildContext context, List<T> visible)
  rowsBuilder;

  @override
  State<CollectionPickerResults<T>> createState() =>
      _CollectionPickerResultsState<T>();
}

class _CollectionPickerResultsState<T extends Object>
    extends State<CollectionPickerResults<T>> {
  final TextEditingController _searchController = TextEditingController();
  String _searchKeyword = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<T> _visible(List<T> all) {
    final keyword = _searchKeyword;
    return all
        .where(
          (value) =>
              (widget.where?.call(value) ?? true) &&
              (keyword.isEmpty ||
                  widget.nameOf(value).toLowerCase().contains(keyword)),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final body = widget.collections.when(
      skipLoadingOnReload: true,
      skipError: true,
      loading: () => const AppPickerIosState(loading: true),
      error: (error, _) => _body(
        context,
        <T>[],
        isDrawer: isDrawer,
        state: AppPickerIosState(
          message: apiErrorMessage(
            error,
            fallback: l10n.widgetCollectionPickerLoadFailed,
            l10n: l10n,
          ),
        ),
      ),
      data: (all) {
        final visible = _visible(all);
        return _body(
          context,
          visible,
          isDrawer: isDrawer,
          state: visible.isEmpty
              ? AppPickerIosState(
                  message: all.isEmpty
                      ? widget.chrome.emptyMessage
                      : widget.noMatchMessage ??
                            l10n.widgetCollectionPickerNoMatch,
                )
              : null,
        );
      },
    );
    return Column(
      mainAxisSize: isDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDrawer) SizedBox(height: spacing.lg),
        AppPickerHeader(
          searchController: _searchController,
          searchFieldKey: Key('${widget.chrome.keyPrefix}-search-field'),
          searchHintText:
              widget.searchHint ?? l10n.widgetCollectionPickerSearchHint,
          onSearchChanged: (value) =>
              setState(() => _searchKeyword = value.trim().toLowerCase()),
          clearSearchKey: Key('${widget.chrome.keyPrefix}-search-clear'),
        ),
        SizedBox(height: spacing.lg),
        AppPickerListFrame(isDrawer: isDrawer, child: body),
      ],
    );
  }

  Widget _body(
    BuildContext context,
    List<T> visible, {
    required bool isDrawer,
    required Widget? state,
  }) {
    final rows = widget.rowsBuilder(context, visible);
    if (rows.isEmpty) {
      return state ?? const SizedBox.shrink();
    }
    final section = AppPickerIosSection(children: rows);
    final content = state == null
        ? section
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [state, section],
          );
    Widget scrollView(ScrollController? controller) => SingleChildScrollView(
      key: Key('${widget.chrome.keyPrefix}-list'),
      controller: controller,
      child: content,
    );
    return isDrawer
        ? AppBottomDrawerScrollRegion(
            builder: (_, controller) => scrollView(controller),
          )
        : scrollView(null);
  }
}
