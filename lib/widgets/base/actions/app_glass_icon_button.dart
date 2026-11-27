import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_backend.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_style.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

/// 导航栏和浮层里的圆形液态玻璃图标按钮。
///
/// 只用于导航栏、吸顶控制条和模态浮层等**功能层**；内容卡和正文不要套这层。
/// `tone` 为标准时使用常驻 `control` 胶囊；`toolbar` 用于顶栏，静止只显示
/// 图标，hover/focus/press 才浮出 `toolbarControl` 轻胶囊。
/// 高对比度模式回退为带描边的实色圆钮，命中区保持 44×44。
class AppGlassIconButton extends StatelessWidget {
  const AppGlassIconButton({
    super.key,
    required this.icon,
    this.iconWidget,
    required this.onPressed,
    this.tooltip,
    this.semanticLabel,
    this.foregroundColor,
    this.size = 44,
    this.iconSize = 20,
    this.prominent = false,
    this.tone = AppGlassTone.standard,
  });

  final IconData icon;

  /// 覆盖默认图标，用于加载指示器等非 [IconData] 内容。
  final Widget? iconWidget;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? semanticLabel;
  final Color? foregroundColor;
  final double size;
  final double iconSize;
  final bool prominent;
  final AppGlassTone tone;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final resolvedForeground =
        foregroundColor ?? context.appTextPalette.primary;
    final label = semanticLabel ?? tooltip ?? '';
    final resolvedIcon = iconWidget ?? Icon(icon);
    final enabled = onPressed != null;

    final Widget button;
    if (highContrast) {
      button = AppIconButton(
        icon: resolvedIcon,
        onPressed: onPressed,
        tooltip: tooltip,
        semanticLabel: label,
        size: AppIconButtonSize.regular,
        iconColor: resolvedForeground,
        backgroundColor: context.appColors.surfaceElevated,
        borderColor: context.appColors.borderStrong,
        borderRadius: context.appRadius.pillBorder,
      );
    } else {
      final flat = AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat;
      final Widget control;
      if (tone == AppGlassTone.toolbar) {
        control = _AppGlassToolbarIconButton(
          icon: resolvedIcon,
          onTap: onPressed,
          enabled: enabled,
          size: size,
          iconSize: iconSize,
          iconColor: resolvedForeground,
        );
      } else if (flat) {
        final surface = AppGlassFlatSurface(
          width: size,
          height: size,
          borderRadius: BorderRadius.circular(size / 2),
          role: prominent
              ? AppFlatSurfaceRole.buttonProminent
              : AppFlatSurfaceRole.buttonFilled,
          child: AppInteractiveSurface(
            enabled: enabled,
            onTap: onPressed,
            focusRing: false,
            excludeFromSemantics: true,
            child: Center(
              child: IconTheme(
                data: IconThemeData(size: iconSize, color: resolvedForeground),
                child: resolvedIcon,
              ),
            ),
          ),
        );
        control = enabled ? surface : Opacity(opacity: 0.5, child: surface);
      } else {
        control = buildLiquidGlassIconButton(
          context,
          icon: resolvedIcon,
          onTap: onPressed ?? () {},
          label: label,
          enabled: enabled,
          size: size,
          iconSize: iconSize,
          iconColor: resolvedForeground,
          prominent: prominent,
          glowColor: Theme.of(
            context,
          ).colorScheme.primary.withValues(alpha: 0.2),
        );
      }
      button = Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: control,
      );
    }

    if (tooltip == null || tooltip!.isEmpty) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

/// 顶栏图标钮：静止态只显示图标，hover/focus/press 才浮出轻玻璃胶囊。
class _AppGlassToolbarIconButton extends StatefulWidget {
  const _AppGlassToolbarIconButton({
    required this.icon,
    required this.onTap,
    required this.enabled,
    required this.size,
    required this.iconSize,
    required this.iconColor,
  });

  final Widget icon;
  final VoidCallback? onTap;
  final bool enabled;
  final double size;
  final double iconSize;
  final Color iconColor;

  @override
  State<_AppGlassToolbarIconButton> createState() =>
      _AppGlassToolbarIconButtonState();
}

class _AppGlassToolbarIconButtonState
    extends State<_AppGlassToolbarIconButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && (_hovered || _focused || _pressed);
    final flat = AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat;
    final radius = BorderRadius.circular(widget.size / 2);

    final background = flat
        ? AppGlassFlatSurface(
            width: widget.size,
            height: widget.size,
            borderRadius: radius,
            role: AppFlatSurfaceRole.toolbarControl,
            child: const SizedBox.expand(),
          )
        : buildLiquidGlassToolbarCircle(context, size: widget.size);

    return Opacity(
      opacity: widget.enabled ? 1 : 0.45,
      child: AppInteractiveSurface(
        enabled: widget.enabled,
        onTap: widget.enabled ? widget.onTap : null,
        onHoverChanged: (value) => setState(() => _hovered = value),
        onFocusChanged: (value) => setState(() => _focused = value),
        onPressedChanged: (value) => setState(() => _pressed = value),
        pressedOpacity: 1,
        focusRing: true,
        focusRingRadius: radius,
        excludeFromSemantics: true,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                AnimatedOpacity(
                  opacity: active ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                  child: background,
                ),
                IconTheme(
                  data: IconThemeData(
                    size: widget.iconSize,
                    color: widget.iconColor,
                  ),
                  child: widget.icon,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
