import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_glass_search_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 桌面顶栏单维筛选胶囊（或布尔开关胶囊）。
class AppGlassFilterPill extends StatelessWidget {
  const AppGlassFilterPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.active = false,
    this.showChevron = false,
    this.badgeCount,
    this.enabled = true,
    this.tooltip,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool active;
  final bool showChevron;
  final int? badgeCount;
  final bool enabled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final componentTokens = context.appComponentTokens;
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = active
        ? colorScheme.primary
        : context.appTextPalette.primary;
    final textStyle =
        (active ? context.appText.captionStrong : context.appText.captionMid)
            .copyWith(color: foreground);

    final button = AppGlassHeaderGroup(
      role: active ? AppSurfaceRole.prominentControl : AppSurfaceRole.control,
      children: [
        AppSurfaceButton(
          onTap: onTap,
          enabled: enabled,
          height: AppGlassHeaderGroup.height,
          borderRadius: AppGlassHeaderGroup.radius,
          filled: false,
          stretch: 0.15,
          label: label,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: active
                  ? colorScheme.primary.withValues(alpha: 0.10)
                  : Colors.transparent,
              borderRadius: context.appRadius.pillBorder,
            ),
            child: SizedBox(
              height: AppGlassHeaderGroup.height,
              child: Center(
                child: AppGlassGroupContent(
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: componentTokens.iconSizeXs,
                        color: foreground,
                      ),
                      SizedBox(width: spacing.xs),
                    ],
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth:
                            componentTokens.mobileFilterEntryMaxLabelWidth,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textStyle,
                      ),
                    ),
                    if (badgeCount != null && badgeCount! > 0) ...[
                      SizedBox(width: spacing.xs),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: spacing.xs),
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          borderRadius: context.appRadius.pillBorder,
                        ),
                        child: Text(
                          '$badgeCount',
                          style: context.appText.micro.copyWith(
                            color: colorScheme.onPrimary,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                    if (showChevron) ...[
                      SizedBox(width: spacing.xs),
                      Icon(
                        Icons.expand_more_rounded,
                        size: componentTokens.iconSizeXs,
                        color: foreground,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final resolvedTooltip = tooltip;
    if (resolvedTooltip == null || resolvedTooltip.isEmpty) {
      return button;
    }
    return Tooltip(message: resolvedTooltip, child: button);
  }
}

/// 桌面顶栏单维下拉胶囊：点击展开锚定玻璃浮层。
class AppGlassFilterPopoverPill extends StatelessWidget {
  const AppGlassFilterPopoverPill({
    super.key,
    required this.label,
    required this.contentBuilder,
    this.icon,
    this.active = false,
    this.badgeCount,
    this.enabled = true,
    this.scrollable = false,
    this.width = AppGlassPopover.compactWidth,
    this.tooltip,
    this.onOpened,
    this.showResetFooter = false,
    this.isDefault = true,
    this.onReset,
  });

  final String label;
  final AppGlassPopoverContentBuilder contentBuilder;
  final IconData? icon;
  final bool active;
  final int? badgeCount;
  final bool enabled;
  final bool scrollable;
  final double width;
  final String? tooltip;
  final VoidCallback? onOpened;
  final bool showResetFooter;
  final bool isDefault;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return AppGlassPopover(
      width: width,
      scrollable: scrollable,
      onOpened: onOpened,
      triggerBuilder: (context, toggle) => AppGlassFilterPill(
        label: label,
        icon: icon,
        active: active,
        showChevron: true,
        badgeCount: badgeCount,
        enabled: enabled,
        tooltip: tooltip,
        onTap: enabled ? toggle : () {},
      ),
      footerBuilder: showResetFooter
          ? (context, close) =>
                AppGlassFilterFooter(isDefault: isDefault, onReset: onReset)
          : null,
      contentBuilder: contentBuilder,
    );
  }
}

/// 36px 高桌面顶栏玻璃行内单选分段条。
class AppGlassSegmentedStrip<T> extends StatelessWidget {
  const AppGlassSegmentedStrip({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final List<AppSegmentedItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final colorScheme = Theme.of(context).colorScheme;
    final componentTokens = context.appComponentTokens;

    return AppGlassHeaderGroup(
      children: [
        for (final item in items)
          _buildSegment(
            context,
            item: item,
            isSelected: item.value == selected,
            spacing: spacing,
            colors: colors,
            colorScheme: colorScheme,
            componentTokens: componentTokens,
          ),
      ],
    );
  }

  Widget _buildSegment(
    BuildContext context, {
    required AppSegmentedItem<T> item,
    required bool isSelected,
    required AppSpacing spacing,
    required AppColors colors,
    required ColorScheme colorScheme,
    required AppComponentTokens componentTokens,
  }) {
    final foreground = isSelected
        ? colorScheme.primary
        : context.appTextPalette.secondary;
    final style =
        (isSelected
                ? context.appText.captionStrong
                : context.appText.captionMid)
            .copyWith(color: foreground);

    return AppSurfaceButton(
      key: item.key,
      onTap: () {
        if (!enabled || isSelected) return;
        onChanged(item.value);
      },
      enabled: enabled,
      height: AppGlassHeaderGroup.height,
      borderRadius: AppGlassHeaderGroup.radius,
      filled: false,
      stretch: 0.15,
      label: item.label,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.xs),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isSelected
                ? colors.selectionSurface.withValues(alpha: 0.88)
                : Colors.transparent,
            borderRadius: context.appRadius.pillBorder,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.sm,
              vertical: spacing.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.icon != null) ...[
                  IconTheme(
                    data: IconThemeData(
                      size: componentTokens.iconSizeXs,
                      color: foreground,
                    ),
                    child: item.icon!,
                  ),
                  SizedBox(width: spacing.xs),
                ],
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 按需次级筛选摘要条里的一项可移除条件。
class AppGlassActiveFilterChip {
  const AppGlassActiveFilterChip({
    required this.label,
    required this.onRemove,
    this.key,
  });

  final String label;
  final VoidCallback onRemove;
  final Key? key;
}

/// 按需展示在主筛选行下方的低频生效条件摘要条。
class AppGlassActiveFilterBar extends StatelessWidget {
  const AppGlassActiveFilterBar({
    super.key,
    required this.chips,
    this.onResetAll,
  });

  final List<AppGlassActiveFilterChip> chips;
  final VoidCallback? onResetAll;

  @override
  Widget build(BuildContext context) {
    if (chips.isEmpty) {
      return const SizedBox.shrink();
    }
    final spacing = context.appSpacing;
    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final chip in chips)
          AppFilterChip(
            key: chip.key,
            label: chip.label,
            selected: true,
            selectionStyle: AppFilterChipSelectionStyle.accent,
            trailing: const Icon(Icons.close_rounded),
            onPressed: chip.onRemove,
          ),
        if (onResetAll != null)
          AppTextButton(
            label: appL10n(context).baseFilterReset,
            size: AppTextButtonSize.xSmall,
            onPressed: onResetAll,
          ),
      ],
    );
  }
}

/// 36px 高桌面顶栏常驻轻搜索框（不自动抢占焦点）。
class AppGlassInlineSearchField extends StatefulWidget {
  const AppGlassInlineSearchField({
    super.key,
    required this.value,
    required this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.width,
    this.clearTooltip,
  });

  final String value;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final double? width;
  final String? clearTooltip;

  @override
  State<AppGlassInlineSearchField> createState() =>
      _AppGlassInlineSearchFieldState();
}

class _AppGlassInlineSearchFieldState extends State<AppGlassInlineSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant AppGlassInlineSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _controller.text != widget.value) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
    widget.onSubmitted?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final componentTokens = context.appComponentTokens;
    return SizedBox(
      width: widget.width ?? context.appLayoutTokens.filterFieldWidthXl,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) {
          return buildAppGlassSearchField(
            context: context,
            controller: _controller,
            placeholder: widget.hintText,
            height: AppGlassHeaderGroup.height,
            glassTone: AppGlassTone.toolbar,
            style: context.appText.caption,
            tightSuffix: true,
            prefixIcon: Icon(
              Icons.search_rounded,
              size: componentTokens.iconSizeXs,
              color: context.appTextPalette.muted,
            ),
            suffixIcon: value.text.isEmpty
                ? null
                : AppIconButton(
                    icon: const Icon(Icons.close_rounded),
                    size: AppIconButtonSize.mini,
                    tooltip:
                        widget.clearTooltip ?? appL10n(context).baseClearSearch,
                    semanticLabel:
                        widget.clearTooltip ?? appL10n(context).baseClearSearch,
                    onPressed: _clear,
                  ),
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
          );
        },
      ),
    );
  }
}
