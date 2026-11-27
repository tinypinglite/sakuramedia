import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_style.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_flat_surface.dart';

/// 扁平模式下的锚定弹层：无模糊、无 shader，底层走 [MenuAnchor] +
/// [AppGlassFlatSurface]。
class AppGlassFlatPopoverBackend extends StatefulWidget {
  const AppGlassFlatPopoverBackend({
    super.key,
    required this.triggerBuilder,
    required this.contentBuilder,
    required this.popoverWidth,
    required this.popoverBorderRadius,
    this.onOpen,
    this.role = AppFlatSurfaceRole.popover,
  });

  final Widget Function(BuildContext context, VoidCallback toggle)
  triggerBuilder;
  final Widget Function(BuildContext context, VoidCallback close)
  contentBuilder;
  final double popoverWidth;
  final double popoverBorderRadius;
  final VoidCallback? onOpen;
  final AppFlatSurfaceRole role;

  @override
  State<AppGlassFlatPopoverBackend> createState() =>
      _AppGlassFlatPopoverBackendState();
}

class _AppGlassFlatPopoverBackendState
    extends State<AppGlassFlatPopoverBackend> {
  final MenuController _controller = MenuController();

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.popoverBorderRadius);
    return MenuAnchor(
      controller: _controller,
      onOpen: widget.onOpen,
      alignmentOffset: Offset(0, context.appSpacing.xs),
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        side: const WidgetStatePropertyAll(BorderSide.none),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      menuChildren: <Widget>[
        _FixedWidthMenuIntrinsicShield(
          width: widget.popoverWidth,
          child: SizedBox(
            width: widget.popoverWidth,
            child: AppGlassFlatSurface(
              borderRadius: radius,
              role: widget.role,
              child: widget.contentBuilder(context, _controller.close),
            ),
          ),
        ),
      ],
      builder: (context, controller, _) {
        return widget.triggerBuilder(
          context,
          () => controller.isOpen ? controller.close() : controller.open(),
        );
      },
    );
  }
}

/// 截断 `MenuAnchor` 对弹层内容的 intrinsic 查询。
///
/// 垂直 `MenuAnchor` 会用 `IntrinsicWidth` 测量菜单，而筛选面板里的
/// `LayoutBuilder` 不支持 intrinsic 尺寸，会直接抛
/// "LayoutBuilder does not support returning intrinsic dimensions"。
/// 本弹层宽度由 [width] 固定，最终高度由真实布局决定，因此这里把
/// intrinsic 宽度固定为 [width]、高度报告为 0，避免继续向下询问内容。
class _FixedWidthMenuIntrinsicShield extends SingleChildRenderObjectWidget {
  const _FixedWidthMenuIntrinsicShield({
    required this.width,
    required super.child,
  });

  final double width;

  @override
  _RenderFixedWidthMenuIntrinsicShield createRenderObject(
    BuildContext context,
  ) {
    return _RenderFixedWidthMenuIntrinsicShield(width);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFixedWidthMenuIntrinsicShield renderObject,
  ) {
    renderObject.width = width;
  }
}

class _RenderFixedWidthMenuIntrinsicShield extends RenderProxyBox {
  _RenderFixedWidthMenuIntrinsicShield(this._width);

  double _width;

  set width(double value) {
    if (_width == value) {
      return;
    }
    _width = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _width;

  @override
  double computeMaxIntrinsicWidth(double height) => _width;

  @override
  double computeMinIntrinsicHeight(double width) => 0.0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0.0;
}
