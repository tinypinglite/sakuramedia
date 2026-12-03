import 'package:material_ui/material_ui.dart';

/// 带圆角裁剪与前景边框的容器原语。
///
/// 在同一圆角矩形上先裁剪子节点、再叠前景描边时，若两者共用外轮廓，实色边框在圆角弧段的
/// 抗锯齿边界会混入底层深色内容形成外圈暗晕（conflation artifact）。这里参照
/// `BoxDecoration._adjustedRectOnOutlinedBorder` 的策略：
/// - 实色边框（`a >= 1.0`）时把内部 `ClipRRect` 同心内缩半个线宽（`borderWidth / 2`），
///   让内容止步于描边中心线，外缘无暗晕、内缘无缝隙，且不引入 `Padding` 布局抖动；
/// - 半透明边框（`a < 1.0`，如暗色 `borderSubtle`）保持零内缩，避免描边下出现双色台阶。
class AppBorderedClip extends StatelessWidget {
  const AppBorderedClip({
    super.key,
    required this.borderRadius,
    this.borderColor,
    this.borderWidth = 1,
    this.backgroundColor,
    this.gradient,
    this.boxShadow,
    this.width,
    this.height,
    required this.child,
  });

  final BorderRadius borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final Color? backgroundColor;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;
  final double? width;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasBorder = borderColor != null && borderWidth > 0;
    final clipInset = hasBorder && borderColor!.a >= 1.0
        ? borderWidth / 2
        : 0.0;

    Widget content = child;
    if (gradient != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: content,
      );
    } else if (backgroundColor != null) {
      content = ColoredBox(color: backgroundColor!, child: content);
    }

    Widget result = ClipRRect(
      clipper: _InsetRRectClipper(borderRadius: borderRadius, inset: clipInset),
      child: content,
    );

    if (boxShadow != null && boxShadow!.isNotEmpty) {
      result = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: boxShadow,
        ),
        child: result,
      );
    }

    if (hasBorder) {
      result = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          border: Border.all(color: borderColor!, width: borderWidth),
        ),
        child: result,
      );
    }

    if (width != null || height != null) {
      return SizedBox(width: width, height: height, child: result);
    }
    return result;
  }
}

class _InsetRRectClipper extends CustomClipper<RRect> {
  const _InsetRRectClipper({required this.borderRadius, required this.inset});

  final BorderRadius borderRadius;
  final double inset;

  @override
  RRect getClip(Size size) {
    final outer = borderRadius.toRRect(Offset.zero & size);
    if (inset <= 0 || size.width <= inset * 2 || size.height <= inset * 2) {
      return outer;
    }
    return outer.deflate(inset);
  }

  @override
  bool shouldReclip(_InsetRRectClipper oldClipper) {
    return oldClipper.borderRadius != borderRadius || oldClipper.inset != inset;
  }
}
