import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';

/// 主题色推导的强调视觉面强度：主卡略强，次级洞察/辅助区略轻。
enum AppTintedSurfaceTone { primary, subtle }

/// 主题色推导的连续曲率视觉面：轻品牌渐变 + 右上径向光晕 + 顶部柔光。
///
/// 供概览主卡与任务中心实时队列等需要突出实时状态/核心汇总的容器共享。
class AppTintedSurface extends StatelessWidget {
  const AppTintedSurface({
    super.key,
    required this.child,
    this.padding,
    this.tone = AppTintedSurfaceTone.primary,
    this.minHeight,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final AppTintedSurfaceTone tone;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = context.appColors.surfaceCard;
    final isPrimary = tone == AppTintedSurfaceTone.primary;
    final start = Color.alphaBlend(
      scheme.primary.withValues(alpha: isPrimary ? 0.075 : 0.045),
      base,
    );
    final end = Color.alphaBlend(
      scheme.secondary.withValues(alpha: isPrimary ? 0.115 : 0.075),
      base,
    );
    final borderColor = scheme.primary.withValues(alpha: 0.16);
    final glowColor = scheme.primary.withValues(alpha: isPrimary ? 0.10 : 0.06);
    final spacing = context.appSpacing;
    final radius = context.appRadius.lgBorder;
    final glowSize = spacing.xxxl * 9;
    final highlight = context.appColors.overviewSurfaceHighlight;

    return Container(
      width: double.infinity,
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[start, Color.lerp(start, end, 0.58)!, end],
          ),
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(color: borderColor),
          ),
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: Stack(
            children: <Widget>[
              Positioned(
                top: -glowSize * 0.44,
                right: -glowSize * 0.20,
                child: IgnorePointer(
                  child: SizedBox(
                    width: glowSize,
                    height: glowSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: <Color>[
                            glowColor,
                            glowColor.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: spacing.xxl * 2,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          highlight,
                          highlight.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: padding ?? EdgeInsets.all(spacing.xl),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
