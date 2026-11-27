import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

/// 无模糊、无 shader 的扁平玻璃表面。
class AppFlatSurface extends StatelessWidget {
  const AppFlatSurface({
    super.key,
    required this.child,
    this.role = AppSurfaceRole.surface,
    this.borderRadius,
    this.padding,
    this.width,
    this.height,
  });

  final Widget child;
  final AppSurfaceRole role;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? context.appRadius.mdBorder;
    final recipe = _flatRecipeFor(context, role);

    return KeyedSubtree(
      key: const Key('app-glass-flat-surface'),
      child: Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: recipe.fill, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: recipe.border),
        ),
        child: Stack(
          children: <Widget>[
            if (!recipe.highContrast)
              Positioned(
                top: 1,
                left: 1,
                right: 1,
                height: 14,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          recipe.highlight,
                          recipe.highlight.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(padding: padding ?? EdgeInsets.zero, child: child),
          ],
        ),
      ),
    );
  }
}

class _FlatSurfaceRecipe {
  const _FlatSurfaceRecipe({
    required this.fill,
    required this.border,
    required this.highlight,
    this.highContrast = false,
  });

  final Color fill;
  final Color border;
  final Color highlight;
  final bool highContrast;
}

/// 扁平风格的固定配方：无模糊、无 shader、无阴影。
_FlatSurfaceRecipe _flatRecipeFor(BuildContext context, AppSurfaceRole role) {
  final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
  final colors = context.appColors;
  if (highContrast) {
    if (role == AppSurfaceRole.mediaOverlay) {
      return _FlatSurfaceRecipe(
        fill: colors.mediaOverlayStrong,
        border: colors.highlight.withValues(alpha: 0.38),
        highlight: colors.highlight.withValues(alpha: 0),
        highContrast: true,
      );
    }
    return _FlatSurfaceRecipe(
      fill: colors.surfaceElevated,
      border: colors.borderStrong,
      highlight: colors.highlight.withValues(alpha: 0),
      highContrast: true,
    );
  }

  final primary = Theme.of(context).colorScheme.primary;
  final highlight = context.appTextPalette.onMedia;
  return switch (role) {
    AppSurfaceRole.surface => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.94),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.04),
    ),
    AppSurfaceRole.overlay => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.97),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.04),
    ),
    AppSurfaceRole.popover => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.96),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.05),
    ),
    AppSurfaceRole.input => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.94),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.03),
    ),
    AppSurfaceRole.toolbarInput => _FlatSurfaceRecipe(
      fill: colors.surfaceMuted.withValues(alpha: 0.88),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.03),
    ),
    AppSurfaceRole.bar => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.94),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.05),
    ),
    AppSurfaceRole.mediaOverlay => _FlatSurfaceRecipe(
      fill: colors.mediaOverlayStrong.withValues(alpha: 0.82),
      border: colors.highlight.withValues(alpha: 0.18),
      highlight: highlight.withValues(alpha: 0.06),
    ),
    AppSurfaceRole.control => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.90),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.03),
    ),
    AppSurfaceRole.toolbarControl => _FlatSurfaceRecipe(
      fill: colors.surfaceElevated.withValues(alpha: 0.86),
      border: colors.borderSubtle,
      highlight: highlight.withValues(alpha: 0.04),
    ),
    AppSurfaceRole.prominentControl => _FlatSurfaceRecipe(
      fill: primary.withValues(alpha: 0.16),
      border: primary.withValues(alpha: 0.28),
      highlight: highlight.withValues(alpha: 0.06),
    ),
  };
}
