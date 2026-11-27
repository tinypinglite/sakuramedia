import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_entrance.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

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
