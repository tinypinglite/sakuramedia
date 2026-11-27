import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 列表的独立排序入口。
///
/// 排序是视图偏好，不属于筛选条件：桌面在顶栏右侧展开锚定浮层，移动端用底部
/// 抽屉。两端按钮长得一样（桌面带摘要，移动仅图标），排序内容都由内部
/// [AppGlassSortSection] 渲染。桌面浮层选中即应用并关闭；移动抽屉只即时应用，
/// 选中态留在抽屉内继续可见，由用户点遮罩或下拉关闭。
///
/// 字段类型由调用方提供；方向使用跨 feature 共享的 [SortDirection]，本组件不
/// 依赖具体业务域的排序枚举。
class AppSortMenuButton<F> extends StatefulWidget {
  const AppSortMenuButton({
    super.key,
    required this.fields,
    required this.selectedField,
    required this.fieldLabelBuilder,
    required this.selectedDirection,
    required this.onSortChanged,
    this.directionVisibleWhen,
    this.defaultOptionLabel,
    this.triggerLabel,
    this.useDrawer = false,
    this.glassGrouped = false,
    this.tooltip,
  });

  final List<F> fields;
  final F? selectedField;
  final String Function(F field) fieldLabelBuilder;
  final SortDirection selectedDirection;

  /// 为 `null` 时入口不可点（例如女优搜索中按相关度排序）。
  final void Function(F? field, SortDirection direction, bool fieldChanged)?
  onSortChanged;

  /// 方向分节是否显示；参数是当前字段。为空时始终显示。
  final bool Function(F? field)? directionVisibleWhen;

  /// 非空时在字段前渲染默认选项；选中时回调 `field = null`。
  final String? defaultOptionLabel;

  /// 完全覆盖自动生成的摘要（一般不需要）。
  final String? triggerLabel;

  /// 移动端传 `true`，点击弹底部抽屉（只显示图标）。
  final bool useDrawer;

  /// 桌面玻璃入口由调用方放进 [AppGlassHeaderGroup] 时置为 true，避免再包一层
  /// 玻璃分组。
  final bool glassGrouped;

  final String? tooltip;

  @override
  State<AppSortMenuButton<F>> createState() => _AppSortMenuButtonState<F>();
}

class _AppSortMenuButtonState<F> extends State<AppSortMenuButton<F>> {
  late final ValueNotifier<AppSortMenuButton<F>> _configNotifier =
      ValueNotifier<AppSortMenuButton<F>>(widget);
  bool _drawerOpen = false;
  bool _syncScheduled = false;

  @override
  void didUpdateWidget(covariant AppSortMenuButton<F> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_drawerOpen) {
      _configNotifier.value = widget;
      return;
    }
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      _configNotifier.value = widget;
    });
  }

  @override
  void dispose() {
    _configNotifier.dispose();
    super.dispose();
  }

  String _label(AppLocalizations l10n) {
    final override = widget.triggerLabel;
    if (override != null) {
      return override;
    }
    final field = widget.selectedField;
    if (field == null) {
      return widget.defaultOptionLabel ?? l10n.baseSortDefault;
    }
    final fieldLabel = widget.fieldLabelBuilder(field);
    final showArrow = widget.directionVisibleWhen?.call(field) ?? true;
    return showArrow
        ? '$fieldLabel ${widget.selectedDirection.symbol}'
        : fieldLabel;
  }

  Future<void> _showDrawer(BuildContext context) async {
    _configNotifier.value = widget;
    _drawerOpen = true;
    try {
      await showAppBottomDrawer<void>(
        context: context,
        maxHeightFactor: 0.75,
        builder: (_) => _AppSortDrawer<F>(configListenable: _configNotifier),
      );
    } finally {
      _drawerOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final enabled = widget.onSortChanged != null;
    final tooltip =
        widget.tooltip ?? '${l10n.baseSortTooltip} · ${_label(l10n)}';
    if (widget.useDrawer) {
      return AppGlassIconButton(
        tooltip: tooltip,
        semanticLabel: tooltip,
        icon: Icons.swap_vert_rounded,
        onPressed: enabled ? () => _showDrawer(context) : null,
      );
    }
    return AppGlassPopover(
      triggerBuilder: (context, toggle) {
        final trigger = AppGlassHeaderButton(
          icon: Icons.swap_vert_rounded,
          label: _label(l10n),
          trailingIcon: Icons.expand_more_rounded,
          tooltip: tooltip,
          enabled: enabled,
          onTap: enabled ? toggle : () {},
        );
        return widget.glassGrouped
            ? trigger
            : AppGlassHeaderGroup(children: <Widget>[trigger]);
      },
      contentBuilder: (context, close) => AppGlassSortSection<F>(
        fields: widget.fields,
        selectedField: widget.selectedField,
        fieldLabelBuilder: widget.fieldLabelBuilder,
        selectedDirection: widget.selectedDirection,
        onSortChanged: (field, direction, fieldChanged) {
          widget.onSortChanged?.call(field, direction, fieldChanged);
          close();
        },
        directionVisibleWhen: widget.directionVisibleWhen,
        defaultOptionLabel: widget.defaultOptionLabel,
      ),
    );
  }
}

class _AppSortDrawer<F> extends StatefulWidget {
  const _AppSortDrawer({required this.configListenable});

  final ValueListenable<AppSortMenuButton<F>> configListenable;

  @override
  State<_AppSortDrawer<F>> createState() => _AppSortDrawerState<F>();
}

class _AppSortDrawerState<F> extends State<_AppSortDrawer<F>> {
  late AppSortMenuButton<F> _config = widget.configListenable.value;
  late F? _selectedField = _config.selectedField;
  late SortDirection _selectedDirection = _config.selectedDirection;

  @override
  void initState() {
    super.initState();
    widget.configListenable.addListener(_handleConfigChanged);
  }

  @override
  void dispose() {
    widget.configListenable.removeListener(_handleConfigChanged);
    super.dispose();
  }

  void _handleConfigChanged() {
    final nextConfig = widget.configListenable.value;
    setState(() {
      if (nextConfig.selectedField != _config.selectedField) {
        _selectedField = nextConfig.selectedField;
      }
      if (nextConfig.selectedDirection != _config.selectedDirection) {
        _selectedDirection = nextConfig.selectedDirection;
      }
      _config = nextConfig;
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return AppMobileFilterDrawerScaffold(
      child: AppGlassSortSection<F>(
        fields: config.fields,
        selectedField: _selectedField,
        fieldLabelBuilder: config.fieldLabelBuilder,
        selectedDirection: _selectedDirection,
        onSortChanged: config.onSortChanged == null
            ? null
            : (field, direction, fieldChanged) {
                setState(() {
                  _selectedField = field;
                  _selectedDirection = direction;
                });
                widget.configListenable.value.onSortChanged?.call(
                  field,
                  direction,
                  fieldChanged,
                );
              },
        directionVisibleWhen: config.directionVisibleWhen,
        defaultOptionLabel: config.defaultOptionLabel,
      ),
    );
  }
}
