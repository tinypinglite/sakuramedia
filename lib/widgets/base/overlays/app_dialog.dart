import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 桌面弹窗统一入口。
///
/// 转场不使用祖先 [FadeTransition]：玻璃框架是合成器级的 backdrop pass，被
/// [Opacity] 包住就拿不到真实背景，淡入期间整块框架迟到、只能等淡入结束才出现。
/// 这里改用 [AppGlassEntrance] 把进度传下去——玻璃走 `visibility`，纯绘制表面
/// 走 opacity，入场和出场共用同一个进度，不会出现“内容先消失、只剩空玻璃”。
///
/// 扁平样式和高对比度没有 backdrop，仍然用整树淡入。
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  bool useRootNavigator = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final dialogTheme = DialogTheme.of(context);
  final resolvedBarrierColor =
      barrierColor ??
      dialogTheme.barrierColor ??
      context.appColors.modalBarrier;

  return showRawDialog<T>(
    context: context,
    builder: builder,
    useRootNavigator: useRootNavigator,
    routeBuilder: (routeContext, _) => _AppDialogRoute<T>(
      context: routeContext,
      builder: builder,
      themes: themes,
      barrierColor: resolvedBarrierColor,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

/// 只有 Impeller（premium glass shader）能通过 [AppGlassEntrance] 的 visibility
/// 通道淡入；扁平样式、高对比度和非 Impeller 后端保持整树淡入。
bool shouldUseGlassEntrance(BuildContext context) {
  return AppSurfaceStyleScope.of(context) != AppSurfaceStyle.flat &&
      !(MediaQuery.maybeHighContrastOf(context) ?? false) &&
      ui.ImageFilter.isShaderFilterSupported;
}

class _AppDialogRoute<T> extends DialogRoute<T> {
  _AppDialogRoute({
    required super.context,
    required super.builder,
    required super.themes,
    required super.barrierColor,
    required super.barrierDismissible,
    required super.barrierLabel,
  }) : super(
         useSafeArea: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
       );

  @override
  Duration get transitionDuration => const Duration(milliseconds: 250);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = animation.drive(CurveTween(curve: Curves.easeOut));
    if (!shouldUseGlassEntrance(context)) {
      return FadeTransition(opacity: curved, child: child);
    }
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) =>
          AppGlassEntrance(progress: curved.value, child: child!),
    );
  }
}

class AppDesktopDialog extends StatelessWidget {
  const AppDesktopDialog({
    super.key,
    this.dialogKey,
    this.contentKey,
    this.width,
    this.height,
    this.constraints,
    this.insetPadding,
    this.backgroundColor,
    this.showCloseButton = true,
    this.closeButtonEnabled = true,
    this.closeButtonKey,
    this.onClose,
    required this.child,
  }) : assert(
         constraints == null || (width == null && height == null),
         'Use either constraints or width/height sizing.',
       );

  final Key? dialogKey;
  final Key? contentKey;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final EdgeInsets? insetPadding;
  final Color? backgroundColor;
  final bool showCloseButton;
  final bool closeButtonEnabled;
  final Key? closeButtonKey;
  final VoidCallback? onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final useGlass = backgroundColor == null;
    // 玻璃路径的淡入由 AppGlassSurface 自己走 visibility；实色弹窗没有 backdrop，
    // 整块用 Opacity 跟随同一个入场进度，避免框架比内容先出现。
    final entrance = AppGlassEntrance.progressOf(context);

    Widget content = Padding(padding: EdgeInsets.all(spacing.xl), child: child);
    if (constraints != null) {
      content = ConstrainedBox(constraints: constraints!, child: content);
    } else if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }

    final dialogContent = Stack(
      children: [
        KeyedSubtree(key: contentKey, child: content),
        if (showCloseButton)
          Positioned(
            top: spacing.sm,
            right: spacing.sm,
            child: AppIconButton(
              key: closeButtonKey,
              tooltip: appL10n(context).baseClose,
              onPressed: closeButtonEnabled
                  ? onClose ?? () => Navigator.of(context).maybePop()
                  : null,
              icon: const Icon(Icons.close_rounded),
            ),
          ),
      ],
    );
    final dialog = Dialog(
      key: dialogKey,
      insetPadding: insetPadding,
      backgroundColor: useGlass ? Colors.transparent : backgroundColor,
      surfaceTintColor: Colors.transparent,
      shadowColor: useGlass ? Colors.transparent : null,
      elevation: useGlass ? 0 : null,
      shape: RoundedRectangleBorder(
        borderRadius: useGlass
            ? context.appRadius.xlBorder
            : context.appRadius.lgBorder,
      ),
      clipBehavior: useGlass ? Clip.none : Clip.antiAlias,
      child: useGlass
          ? AppSurface(
              borderRadius: context.appRadius.xlBorder,
              role: AppSurfaceRole.popover,
              child: dialogContent,
            )
          : dialogContent,
    );
    return useGlass ? dialog : Opacity(opacity: entrance, child: dialog);
  }
}
