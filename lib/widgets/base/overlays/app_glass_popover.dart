import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';

typedef AppGlassPopoverTriggerBuilder =
    Widget Function(BuildContext context, VoidCallback toggle);
typedef AppGlassPopoverContentBuilder =
    Widget Function(BuildContext context, VoidCallback close);

/// 桌面玻璃筛选 / 排序弹层的通用外壳。
///
/// 只负责触发器、弹层宽度和 footer；筛选或排序的选项内容由调用方提供。
class AppGlassPopover extends StatelessWidget {
  const AppGlassPopover({
    super.key,
    required this.triggerBuilder,
    required this.contentBuilder,
    this.footer,
    this.footerBuilder,
    this.onOpened,
    this.scrollable = false,
    this.width,
  });

  static const double defaultWidth = 468;
  static const double compactWidth = 296;
  static const double mediumWidth = 368;

  final AppGlassPopoverTriggerBuilder triggerBuilder;
  final AppGlassPopoverContentBuilder contentBuilder;

  final Widget? footer;
  final Widget Function(BuildContext context, VoidCallback close)?
  footerBuilder;
  final VoidCallback? onOpened;

  /// 复杂筛选面板开启：内容区限高并独立滚动，footer 保持固定。
  final bool scrollable;

  /// 浮层宽度；未传时使用标准筛选面板宽度 [defaultWidth]。
  final double? width;

  @override
  Widget build(BuildContext context) {
    final resolvedWidth = width ?? defaultWidth;
    return buildAppSurfacePopover(
      context,
      popoverWidth: resolvedWidth,
      popoverBorderRadius: context.appOverlayTokens.popoverRadius,
      screenPadding: EdgeInsets.all(context.appSpacing.lg),
      triggerBuilder: triggerBuilder,
      onOpen: onOpened,
      flatBuilder: (context) => AppGlassAnchoredMenu(
        width: resolvedWidth,
        minWidth: resolvedWidth,
        maxWidth: resolvedWidth,
        estimatedHeight: 360,
        borderRadius: context.appOverlayTokens.popoverBorderRadius,
        wrapInScrollView: false,
        onOpen: onOpened,
        triggerBuilder: (context, _, toggle) => triggerBuilder(context, toggle),
        contentBuilder: _buildPanel,
      ),
      contentBuilder: (context, close) => _AppGlassPopoverEscapeScope(
        onEscape: close,
        child: _buildPanel(context, close),
      ),
    );
  }

  Widget _buildPanel(BuildContext context, VoidCallback close) {
    final spacing = context.appSpacing;
    final footerWidget = footerBuilder?.call(context, close) ?? footer;
    Widget body = SingleChildScrollView(
      primary: false,
      child: contentBuilder(context, close),
    );
    if (scrollable) {
      body = ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: body,
      );
    }
    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: body),
          if (footerWidget != null) ...[
            SizedBox(height: spacing.lg),
            footerWidget,
          ],
        ],
      ),
    );
  }
}

class _AppGlassPopoverEscapeScope extends StatefulWidget {
  const _AppGlassPopoverEscapeScope({
    required this.onEscape,
    required this.child,
  });

  final VoidCallback onEscape;
  final Widget child;

  @override
  State<_AppGlassPopoverEscapeScope> createState() =>
      _AppGlassPopoverEscapeScopeState();
}

class _AppGlassPopoverEscapeScopeState
    extends State<_AppGlassPopoverEscapeScope> {
  final FocusScopeNode _focusScopeNode = FocusScopeNode(
    debugLabel: 'AppGlassPopover',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      // GlassPopover 首帧先在 Offstage 里测量固有高度，避免那次挂载抢走焦点。
      final offstage = context.findAncestorWidgetOfExactType<Offstage>();
      if (offstage?.offstage ?? false) {
        return;
      }
      _focusScopeNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusScopeNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusScope(
      node: _focusScopeNode,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onEscape();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: widget.child,
    );
  }
}

/// 排序字段 + 方向的玻璃分节。
///
/// 桌面弹层和移动抽屉共用；字段使用可换行胶囊展示完整文案，方向保留双段控件。
/// 传入 [defaultOptionLabel] 时在字段前提供默认选项（选中回调 `null`），
/// 方向是否显示由 [directionVisibleWhen] 控制。
class AppGlassSortSection<F> extends StatelessWidget {
  const AppGlassSortSection({
    super.key,
    required this.fields,
    required this.selectedField,
    required this.fieldLabelBuilder,
    required this.selectedDirection,
    required this.onSortChanged,
    this.directionVisibleWhen,
    this.defaultOptionLabel,
  });

  final List<F> fields;
  final F? selectedField;
  final String Function(F field) fieldLabelBuilder;
  final SortDirection selectedDirection;
  final void Function(F? field, SortDirection direction, bool fieldChanged)?
  onSortChanged;
  final bool Function(F? field)? directionVisibleWhen;
  final String? defaultOptionLabel;

  bool get _showDirection => directionVisibleWhen?.call(selectedField) ?? true;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final spacing = context.appSpacing;
    final defaultLabel = defaultOptionLabel;
    final enabled = onSortChanged != null;
    final fieldOptions = <(F? value, String label)>[
      if (defaultLabel != null) (null, defaultLabel),
      for (final field in fields) (field, fieldLabelBuilder(field)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.baseSortTitle,
          style: context.appText.captionMid.copyWith(
            color: enabled
                ? context.appTextPalette.secondary
                : context.appTextPalette.muted,
          ),
        ),
        SizedBox(height: spacing.sm),
        if (fieldOptions.isNotEmpty)
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              for (final option in fieldOptions)
                _buildFieldChip(
                  label: option.$2,
                  value: option.$1,
                  enabled: enabled,
                ),
            ],
          ),
        if (_showDirection) ...[
          SizedBox(height: spacing.lg),
          AppFilterChoiceSection<SortDirection>(
            title: l10n.baseSortDirectionTitle,
            items: <AppSegmentedItem<SortDirection>>[
              for (final direction in SortDirection.values)
                AppSegmentedItem<SortDirection>(
                  value: direction,
                  label: direction.label(l10n),
                ),
            ],
            selected: selectedDirection,
            enabled: enabled,
            onChanged: (direction) =>
                onSortChanged?.call(selectedField, direction, false),
          ),
        ],
      ],
    );
  }

  Widget _buildFieldChip({
    required String label,
    required F? value,
    required bool enabled,
  }) {
    final isSelected = value == selectedField;
    return AppFilterChip(
      label: label,
      selected: isSelected,
      enabled: enabled,
      onPressed: enabled
          ? () {
              if (isSelected) {
                return;
              }
              onSortChanged!(value, selectedDirection, true);
            }
          : null,
    );
  }
}

/// 筛选弹层底栏：左侧即时生效提示，右侧重置。
class AppGlassFilterFooter extends StatelessWidget {
  const AppGlassFilterFooter({
    super.key,
    required this.isDefault,
    required this.onReset,
  });

  final bool isDefault;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          appL10n(context).baseFilterAppliesImmediately,
          style: context.appText.captionMuted,
        ),
        const Spacer(),
        AppGlassResetButton(enabled: !isDefault, onPressed: onReset),
      ],
    );
  }
}

/// 玻璃弹层里的中性重置按钮。
class AppGlassResetButton extends StatelessWidget {
  const AppGlassResetButton({
    super.key,
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AppSurfaceButton(
      onTap: onPressed ?? () {},
      enabled: enabled && onPressed != null,
      height: 34,
      borderRadius: 17,
      filled: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.md),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.restart_alt_rounded,
              size: context.appComponentTokens.iconSize2xs,
            ),
            SizedBox(width: spacing.xs),
            Text(
              appL10n(context).baseFilterReset,
              style: context.appText.caption.copyWith(
                fontWeight: FontWeight.w500,
                color: context.appTextPalette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
