import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';

enum AppMediaBadgeSize { compact, prominent }

/// 封面/视频角标的无模糊光学玻璃表面（0 BackdropFilter / 0 saveLayer / 0 ClipRRect）。
///
/// 通过单次 [CustomPainter] 绘制三层轻量矢量：
/// 1. 半透深底（微顺顶光渐变）；
/// 2. 顶部镜面洗光 + 底部厚度暗边；
/// 3. 顶部中央主光、两侧衰减、底部微反光的环绕高光描边。
///
/// 供 [AppMediaBadge]、影片状态胶囊与订阅圆标共用，保证列表滚动性能与统一材质。
class AppMediaBadgeSurface extends StatelessWidget {
  const AppMediaBadgeSurface({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.rimColor,
    this.subtle = false,
  });

  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;

  /// 环绕边光色；为空时使用纯白 `onMedia`。
  final Color? rimColor;

  /// 更轻透的次级底色（如未订阅圆标），降低常驻存在感。
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final radius = context.appRadius.pillBorder;
    final onMedia = context.appTextPalette.onMedia;
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;

    Widget content = Center(
      widthFactor: width == null ? 1 : null,
      heightFactor: height == null ? 1 : null,
      child: child,
    );
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    Widget surface = CustomPaint(
      painter: _MediaBadgeSurfacePainter(
        borderRadius: radius,
        baseColor: context.appColors.mediaOverlayStrong,
        highlightColor: onMedia,
        rimColor: rimColor ?? onMedia,
        subtle: subtle,
        highContrast: highContrast,
      ),
      child: content,
    );
    if (width != null || height != null) {
      surface = SizedBox(width: width, height: height, child: surface);
    }
    return surface;
  }
}

/// 封面角落圆形光学玻璃切换按钮：视觉直径沿用 `movieCardSubscribeButtonSize`，
/// 点击热区外扩至 `subscriptionHeartHitSize`。
///
/// [onTap] 为空时退化为只读圆标（不拦整卡点击）；更新中仍保留命中吸收防止穿透。
class AppMediaBadgeToggleButton extends StatelessWidget {
  const AppMediaBadgeToggleButton({
    super.key,
    required this.isActive,
    this.isUpdating = false,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.activeColor,
    this.activeRimColor,
    this.onTap,
    this.tooltip,
  });

  final bool isActive;
  final bool isUpdating;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final Color activeColor;
  final Color? activeRimColor;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;
    final hitSize = tokens.subscriptionHeartHitSize;
    final visualSize = tokens.movieCardSubscribeButtonSize;

    final circle = AppMediaBadgeSurface(
      width: visualSize,
      height: visualSize,
      subtle: !isActive,
      rimColor: isActive ? (activeRimColor ?? activeColor) : onMedia,
      child: isUpdating
          ? AppInlineSpinner(color: isActive ? activeColor : onMedia)
          : Icon(
              isActive ? activeIcon : inactiveIcon,
              size: tokens.iconSizeXs,
              color: isActive ? activeColor : onMedia.withValues(alpha: 0.85),
            ),
    );

    if (onTap == null) {
      return IgnorePointer(
        child: SizedBox.square(
          dimension: hitSize,
          child: Center(child: circle),
        ),
      );
    }

    final interactive = AppInteractiveSurface(
      pressedOpacity: isUpdating ? 1 : 0.7,
      focusRingRadius: context.appRadius.pillBorder,
      semanticLabel: tooltip,
      onTap: () {
        if (isUpdating) return;
        triggerSelectionHaptic();
        onTap!();
      },
      child: SizedBox.square(
        dimension: hitSize,
        child: Center(child: circle),
      ),
    );

    final tooltipText = tooltip;
    if (tooltipText == null || tooltipText.isEmpty) {
      return interactive;
    }
    return Tooltip(message: tooltipText, child: interactive);
  }
}

class _MediaBadgeSurfacePainter extends CustomPainter {
  const _MediaBadgeSurfacePainter({
    required this.borderRadius,
    required this.baseColor,
    required this.highlightColor,
    required this.rimColor,
    required this.subtle,
    required this.highContrast,
  });

  final BorderRadius borderRadius;
  final Color baseColor;
  final Color highlightColor;
  final Color rimColor;
  final bool subtle;
  final bool highContrast;

  static const double _strokeWidth = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;
    final outer = borderRadius.toRRect(rect).scaleRadii();
    final strokeRRect = outer.deflate(_strokeWidth / 2);

    if (highContrast) {
      final fillPaint = Paint()
        ..color = baseColor.withValues(alpha: subtle ? 0.68 : 0.88);
      canvas.drawRRect(outer, fillPaint);

      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _strokeWidth
        ..color = rimColor.withValues(alpha: 0.48);
      canvas.drawRRect(strokeRRect, rimPaint);
      return;
    }

    // 1. 半透深底：保留轻微透色，同时保证纯白海报角上的可读对比度。
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          baseColor.withValues(alpha: subtle ? 0.34 : 0.60),
          baseColor.withValues(alpha: subtle ? 0.44 : 0.66),
        ],
      ).createShader(rect);
    canvas.drawRRect(outer, bodyPaint);

    // 2. 顶部镜面洗光 + 底部暗厚边，单次绘制模拟薄玻璃体积感。
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          highlightColor.withValues(alpha: subtle ? 0.14 : 0.18),
          highlightColor.withValues(alpha: subtle ? 0.02 : 0.03),
          baseColor.withValues(alpha: 0),
          baseColor.withValues(alpha: subtle ? 0.14 : 0.22),
        ],
        stops: const <double>[0.0, 0.44, 0.56, 1.0],
      ).createShader(rect);
    canvas.drawRRect(outer.deflate(_strokeWidth), sheenPaint);

    // 3. 顶光环绕边：显式使用 [0, 2π] 正区间从 3 点钟方向顺时针起扫
    //    （0.0=3点, 0.25=6点, 0.50=9点, 0.75=12点, 1.0=3点），
    //    避免负 startAngle 在 Impeller/SweepGradient 归一化后把 12点→3点 截断为纯 top 并在 3 点跳变。
    final top = rimColor.withValues(alpha: subtle ? 0.42 : 0.52);
    final side = rimColor.withValues(alpha: subtle ? 0.14 : 0.18);
    final low = rimColor.withValues(alpha: subtle ? 0.06 : 0.08);
    final bottom = rimColor.withValues(alpha: subtle ? 0.16 : 0.22);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: 0.0,
        endAngle: math.pi * 2,
        colors: <Color>[side, low, bottom, low, side, top, side],
        stops: const <double>[0.0, 0.15, 0.25, 0.35, 0.50, 0.75, 1.0],
      ).createShader(rect);
    canvas.drawRRect(strokeRRect, rimPaint);
  }

  @override
  bool shouldRepaint(_MediaBadgeSurfacePainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.baseColor != baseColor ||
        oldDelegate.highlightColor != highlightColor ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.subtle != subtle ||
        oldDelegate.highContrast != highContrast;
  }
}

/// 视频/封面上的无模糊光学玻璃角标：4K/8K、热度、排名、时长共用同一份静态材质。
///
/// 不读取背景、不做模糊，只靠 [AppMediaBadgeSurface] 的矢量边光与顶部光泽呈现通透感；
/// 需要固定尺寸时传 [width] / [height]。
class AppMediaBadge extends StatelessWidget {
  const AppMediaBadge({
    super.key,
    required this.label,
    this.leading,
    this.width,
    this.height,
    this.padding,
    this.size = AppMediaBadgeSize.compact,
  });

  /// 媒体时长角标；与 4K/热度/排名共用同一份光学玻璃材质。
  factory AppMediaBadge.duration({
    Key? key,
    required int seconds,
    Widget? leading,
    double? width,
    double? height,
    EdgeInsetsGeometry? padding,
    AppMediaBadgeSize size = AppMediaBadgeSize.compact,
  }) {
    return AppMediaBadge(
      key: key,
      label: formatMediaTimecode(seconds),
      leading: leading,
      width: width,
      height: height,
      padding: padding,
      size: size,
    );
  }

  final String label;
  final Widget? leading;
  final double? width;
  final double? height;

  /// 固定尺寸角标可传 `EdgeInsets.zero`，避免默认内边距把文字挤没。
  final EdgeInsetsGeometry? padding;
  final AppMediaBadgeSize size;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final compact = size == AppMediaBadgeSize.compact;
    final iconSize = compact ? tokens.iconSize3xs : tokens.iconSize2xs;
    final textStyle = compact
        ? context.appText.micro.copyWith(
            fontWeight: FontWeight.w500,
            color: context.appTextPalette.onMedia,
            height: 13 / 10,
            letterSpacing: 0.12,
          )
        : context.appText.captionStrong.copyWith(
            color: context.appTextPalette.onMedia,
            height: 1,
            leadingDistribution: TextLeadingDistribution.even,
          );

    return AppMediaBadgeSurface(
      width: width,
      height: height,
      padding:
          padding ??
          EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (leading != null) ...[
            IconTheme(
              data: IconThemeData(
                size: iconSize,
                color: context.appTextPalette.onMedia,
              ),
              child: leading!,
            ),
            SizedBox(width: spacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
        ],
      ),
    );
  }
}
