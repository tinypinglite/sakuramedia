import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';

/// 分段控件的一项。
class AppSegmentedItem<T> {
  const AppSegmentedItem({
    required this.value,
    required this.label,
    this.icon,
    this.key,
  });

  final T value;
  final String label;
  final Widget? icon;

  /// 分段节点的 Key；未提供时按 value/label 生成稳定身份。
  final Key? key;
}

enum AppSegmentedSize { compact, regular, large }

/// 分段控件的布局方式。
///
/// [auto] 在 2–6 项且容器放得下时按等宽或内容比例撑满轨道，放不下或超过 6 项时
/// 自动横向滚动；[fixed] 强制等宽（超出 2–6 项范围时回退滚动）；
/// [scrollable] 始终保持自然宽度并滚动。
enum AppSegmentedLayout { auto, fixed, scrollable }

/// 单选分段控件。
///
/// 使用中性轨道和选中胶囊，不跟随全局液态玻璃设置。
class AppSegmentedControl<T> extends StatefulWidget {
  const AppSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.size = AppSegmentedSize.regular,
    this.layout = AppSegmentedLayout.scrollable,
    this.enabled = true,
  });

  final List<AppSegmentedItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final AppSegmentedSize size;
  final AppSegmentedLayout layout;

  /// 为 `false` 时所有分段降级为不可点击，并降低不透明度。
  final bool enabled;

  @override
  State<AppSegmentedControl<T>> createState() => _AppSegmentedControlState<T>();
}

class _AppSegmentedControlState<T> extends State<AppSegmentedControl<T>> {
  bool _hasEmittedSelection = false;
  T? _lastEmittedValue;

  @override
  void didUpdateWidget(covariant AppSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _hasEmittedSelection = false;
      _lastEmittedValue = null;
    }
  }

  void _selectSegment(int index) {
    if (!widget.enabled || index < 0 || index >= widget.items.length) {
      return;
    }
    final value = widget.items[index].value;
    if (value == widget.selected ||
        (_hasEmittedSelection && value == _lastEmittedValue)) {
      return;
    }
    _hasEmittedSelection = true;
    _lastEmittedValue = value;
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.items.isNotEmpty,
      'AppSegmentedControl needs at least one item',
    );
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }
    final selectedIndex = widget.items.indexWhere(
      (item) => item.value == widget.selected,
    );
    assert(
      selectedIndex >= 0,
      'AppSegmentedControl.selected must match one of the items',
    );
    final resolvedSelectedIndex = selectedIndex < 0 ? 0 : selectedIndex;

    final spec = _AppSegmentedSizeSpec.resolve(context, widget.size);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final colors = context.appColors;
    final supportsFixedCount =
        widget.items.length >= 2 && widget.items.length <= 6;
    final inheritedFontFamily = DefaultTextStyle.of(context).style.fontFamily;
    final unselectedTextStyle = spec.textStyle.copyWith(
      color: context.appTextPalette.secondary,
      fontFamily: inheritedFontFamily,
    );
    final selectedTextStyle = spec.textStyle.copyWith(
      fontWeight: FontWeight.w600,
      color: context.appTextPalette.primary,
      fontFamily: inheritedFontFamily,
    );
    final scaledTextHeight = MediaQuery.textScalerOf(
      context,
    ).scale(spec.textStyle.fontSize!);
    final controlHeight = math.max(spec.height, scaledTextHeight + 14.0);
    final indicatorRadius = BorderRadius.circular(controlHeight / 2);
    final labelPadding = EdgeInsets.symmetric(
      horizontal: spec.horizontalPadding,
    );
    final selectionFill = highContrast
        ? colors.selectionSurface
        : colors.surfaceCard;
    final selectionBorderColor = highContrast
        ? colors.borderStrong
        : colors.borderSubtle;

    Widget buildSegment(int index) {
      final item = widget.items[index];
      final selected = index == resolvedSelectedIndex;
      final style = selected ? selectedTextStyle : unselectedTextStyle;
      Widget segmentChild = Semantics(
        button: true,
        selected: selected,
        enabled: widget.enabled,
        label: item.label,
        child: AppInteractiveSurface(
          enabled: widget.enabled,
          onTap: widget.enabled ? () => _selectSegment(index) : null,
          focusRingRadius: indicatorRadius,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: controlHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? selectionFill : Colors.transparent,
              borderRadius: indicatorRadius,
              border: selected ? Border.all(color: selectionBorderColor) : null,
            ),
            child: Padding(
              padding: labelPadding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (item.icon != null) ...<Widget>[
                    IconTheme(
                      data: IconThemeData(
                        size: spec.iconSize,
                        color: style.color,
                      ),
                      child: item.icon!,
                    ),
                    SizedBox(width: spec.iconSize * 0.3),
                  ],
                  Flexible(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: style,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!widget.enabled) {
        segmentChild = Opacity(opacity: 0.5, child: segmentChild);
      }
      final segmentId = item.key ?? (item.value ?? item.label);
      final segmentKey = segmentId is Key
          ? segmentId
          : ValueKey<Object>(segmentId);
      return KeyedSubtree(key: segmentKey, child: segmentChild);
    }

    Widget buildScrollableRow() {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        primary: false,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var index = 0; index < widget.items.length; index++)
              buildSegment(index),
          ],
        ),
      );
    }

    Widget buildEqualRow() {
      return Row(
        children: <Widget>[
          for (var index = 0; index < widget.items.length; index++)
            Expanded(child: buildSegment(index)),
        ],
      );
    }

    final Widget row;
    if (widget.layout == AppSegmentedLayout.scrollable || !supportsFixedCount) {
      row = buildScrollableRow();
    } else if (widget.layout == AppSegmentedLayout.fixed) {
      row = buildEqualRow();
    } else {
      row = LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedWidth || constraints.maxWidth <= 0) {
            return buildScrollableRow();
          }
          final textScaler = MediaQuery.textScalerOf(context);
          final textDirection = Directionality.of(context);
          final requiredWidths = <double>[
            for (final item in widget.items)
              _measureSegmentWidth(
                item: item,
                textStyle: selectedTextStyle,
                spec: spec,
                textScaler: textScaler,
                textDirection: textDirection,
              ),
          ];
          final equalSlotWidth = constraints.maxWidth / widget.items.length;
          if (requiredWidths.every((width) => width <= equalSlotWidth)) {
            return buildEqualRow();
          }
          final totalRequiredWidth = requiredWidths.fold<double>(
            0,
            (sum, width) => sum + width,
          );
          if (totalRequiredWidth <= constraints.maxWidth) {
            return Row(
              children: <Widget>[
                for (var index = 0; index < widget.items.length; index++)
                  Expanded(
                    flex: math.max(1, (requiredWidths[index] * 100).ceil()),
                    child: buildSegment(index),
                  ),
              ],
            );
          }
          return buildScrollableRow();
        },
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: highContrast ? colors.surfaceElevated : colors.surfaceMuted,
        borderRadius: context.appRadius.pillBorder,
        border: Border.all(
          color: highContrast ? colors.borderStrong : colors.borderSubtle,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(context.appSpacing.xs / 2),
        child: SizedBox(height: controlHeight, child: row),
      ),
    );
  }

  double _measureSegmentWidth({
    required AppSegmentedItem<T> item,
    required TextStyle textStyle,
    required _AppSegmentedSizeSpec spec,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: item.label, style: textStyle),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final iconWidth = item.icon == null ? 0.0 : spec.iconSize * 1.3;
    // 选中态左右各占 1px 边框，另留 1px 余量避免浮点舍入触发省略号。
    return painter.width.ceilToDouble() +
        spec.horizontalPadding * 2 +
        iconWidth +
        3.0;
  }
}

class _AppSegmentedSizeSpec {
  const _AppSegmentedSizeSpec({
    required this.height,
    required this.horizontalPadding,
    required this.textStyle,
    required this.iconSize,
  });

  final double height;
  final double horizontalPadding;
  final TextStyle textStyle;
  final double iconSize;

  static _AppSegmentedSizeSpec resolve(
    BuildContext context,
    AppSegmentedSize size,
  ) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    return switch (size) {
      AppSegmentedSize.compact => _AppSegmentedSizeSpec(
        height: tokens.buttonHeight2xs,
        horizontalPadding: spacing.sm,
        textStyle: context.appText.caption,
        iconSize: tokens.iconSize3xs,
      ),
      AppSegmentedSize.regular => _AppSegmentedSizeSpec(
        height: tokens.buttonHeightXs,
        horizontalPadding: spacing.md,
        textStyle: context.appText.caption,
        iconSize: tokens.iconSize2xs,
      ),
      AppSegmentedSize.large => _AppSegmentedSizeSpec(
        height: tokens.buttonHeightLg,
        horizontalPadding: spacing.lg,
        textStyle: context.appText.subtitle,
        iconSize: tokens.iconSizeSm,
      ),
    };
  }
}
