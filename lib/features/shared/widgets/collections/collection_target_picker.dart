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

class _CollectionTargetPicker<T extends Object> extends ConsumerStatefulWidget {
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

  /// 行测试锚点前缀，最终 Key 为 `<前缀><合集 id>`。
  final String optionKeyPrefix;

  /// 「新建合集并加入」入口，返回新建的合集；[isDrawer] 为当前弹层壳形态。
  final Future<T?> Function(BuildContext context, bool isDrawer) onCreate;

  /// 不在列表中显示的合集 id（从合集详情页发起「加入其它合集」时排除自身）。
  final int? excludedCollectionId;
  final String searchHint;
  final String emptyMessage;
  final String noMatchMessage;
  final String createAndAddLabel;

  @override
  ConsumerState<_CollectionTargetPicker<T>> createState() =>
      _CollectionTargetPickerState<T>();
}

class _CollectionTargetPickerState<T extends Object>
    extends ConsumerState<_CollectionTargetPicker<T>> {
  Future<void> _createAndPick() async {
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final created = await widget.onCreate(context, isDrawer);
    if (created != null && mounted) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CollectionPickerResults<T>(
      collections: widget.watchCollections(ref),
      chrome: (
        keyPrefix: 'collection-target-picker',
        emptyMessage: widget.emptyMessage,
      ),
      nameOf: widget.nameOf,
      searchHint: widget.searchHint,
      noMatchMessage: widget.noMatchMessage,
      where: (collection) =>
          widget.idOf(collection) != widget.excludedCollectionId,
      rowsBuilder: (context, visible) => [
        for (final collection in visible)
          AppPickerIosRow(
            optionKey: Key(
              '${widget.optionKeyPrefix}${widget.idOf(collection)}',
            ),
            title: widget.nameOf(collection),
            trailingText: widget.countTextOf(collection),
            trailingIcon: Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: context.appTextPalette.muted,
            ),
            onTap: () => Navigator.of(context).pop(collection),
          ),
        _buildCreateRow(context),
      ],
    );
  }

  Widget _buildCreateRow(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return AppPickerIosRow(
      leading: Icon(Icons.add_circle_outline_rounded, color: accent),
      title: widget.createAndAddLabel,
      titleColor: accent,
      onTap: _createAndPick,
      optionKey: const Key('collection-target-picker-create-button'),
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
        .toList(growable: false);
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
        AppPickerIosState(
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
          visible.isEmpty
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

  Widget _body(BuildContext context, List<T> visible, Widget? state) {
    final rows = widget.rowsBuilder(context, visible);
    if (rows.isEmpty) {
      return state ?? const SizedBox.shrink();
    }
    final section = AppPickerIosSection(children: rows);
    Widget buildList(ScrollController? scrollController) {
      return SingleChildScrollView(
        key: Key('${widget.chrome.keyPrefix}-list'),
        controller: scrollController,
        child: state == null
            ? section
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [state, section],
              ),
      );
    }

    if (!AppAdaptiveModalShellScope.maybeIsDrawer(context)) {
      return buildList(null);
    }
    return AppBottomDrawerScrollRegion(
      builder: (context, controller) => buildList(controller),
    );
  }
}
