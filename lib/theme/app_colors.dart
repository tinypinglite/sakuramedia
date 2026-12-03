import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme/app_theme_color.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  static const Color glassFallbackTintDark = Color(0xFFFFFFFF);

  const AppColors({
    required this.surfacePage,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.modalBarrier,
    required this.noticeSurface,
    required this.highlight,
    required this.overviewSurfaceHighlight,
    required this.desktopSidebarGlassTint,
    required this.windowsSidebarGlassTint,
    required this.desktopSidebarGlassHover,
    required this.desktopSidebarGlassActive,
    required this.sidebarBackground,
    required this.sidebarHoverBackground,
    required this.sidebarActiveBackground,
    required this.subscriptionHeartIcon,
    required this.borderSubtle,
    required this.borderStrong,
    required this.divider,
    required this.selectionSurface,
    required this.selectionBorder,
    required this.infoSurface,
    required this.warningSurface,
    required this.errorSurface,
    required this.errorAccentForeground,
    required this.successSurface,
    required this.mediaOverlaySoft,
    required this.mediaOverlayStrong,
    required this.mediaOverlayBorder,
    required this.mediaOverlayPlayableIcon,
    required this.mediaOverlayResolutionText,
    required this.mediaOverlayWatchedIcon,
    required this.mediaOverlayHeartIcon,
    required this.mediaOverlayHeartSurface,
    required this.movieCardPlayableBadgeBackground,
    required this.movieDetailEmptyBackground,
    required this.movieDetailHeroBackgroundStart,
    required this.movieDetailHeroBackgroundEnd,
    required this.movieDetailDurationIcon,
    required this.movieDetailScoreIcon,
    required this.movieDetailHeatIcon,
  });

  const AppColors.defaults() : this._light();

  const AppColors._light({Color? selectionSurface, Color? selectionBorder})
    : surfacePage = const Color(0xFFF5F5F5),
      surfaceCard = const Color(0xFFFFFFFF),
      surfaceElevated = const Color(0xFFFFFFFF),
      surfaceMuted = const Color(0xFFF1F1F1),
      modalBarrier = const Color(0x3D000000),
      noticeSurface = const Color(0xFFF3F3F3),
      highlight = const Color(0xFFFFFFFF),
      overviewSurfaceHighlight = const Color.fromRGBO(255, 255, 255, 0.22),
      desktopSidebarGlassTint = const Color(0x33F7F3F0),
      windowsSidebarGlassTint = const Color(0xEBEFEFEF),
      desktopSidebarGlassHover = const Color(0x80FFFFFF),
      desktopSidebarGlassActive = const Color(0x99FFFFFF),
      sidebarBackground = const Color(0xFFD7D9D9),
      sidebarHoverBackground = const Color(0xFFC3C5C5),
      sidebarActiveBackground = const Color(0xFFC3C5C5),
      subscriptionHeartIcon = const Color(0xFFD44B5C),
      borderSubtle = const Color(0xFFE5E5E5),
      borderStrong = const Color(0xFFD6D6D6),
      divider = const Color(0xFFE8E8E8),
      selectionSurface = selectionSurface ?? const Color(0xFFF7ECEB),
      selectionBorder = selectionBorder ?? const Color(0xFF6B2D2A),
      infoSurface = const Color(0xFFEFF6FF),
      warningSurface = const Color(0xFFFFF4E5),
      errorSurface = const Color(0xFFFFF1EF),
      errorAccentForeground = const Color(0xFFF04438),
      successSurface = const Color(0xFFECFDF3),
      mediaOverlaySoft = const Color(0x14000000),
      mediaOverlayStrong = const Color(0x85000000),
      mediaOverlayBorder = const Color(0x6BE5E5E5),
      mediaOverlayPlayableIcon = const Color(0xFF69B1FF),
      mediaOverlayResolutionText = const Color(0xFF91CAFF),
      mediaOverlayWatchedIcon = const Color(0xFF4CD08A),
      mediaOverlayHeartIcon = const Color(0xFFFF6B7A),
      mediaOverlayHeartSurface = const Color(0xA62B1217),
      movieCardPlayableBadgeBackground = const Color(0xFF1677FF),
      movieDetailEmptyBackground = const Color(0xFFF0ECEA),
      movieDetailHeroBackgroundStart = const Color(0xFF000000),
      movieDetailHeroBackgroundEnd = const Color(0xFF000000),
      movieDetailDurationIcon = const Color(0xFFB26A1F),
      movieDetailScoreIcon = const Color(0xFFD29B18),
      movieDetailHeatIcon = const Color(0xFFD84C57);

  /// 深色中性规格；品牌槽位先用酒红暗色占位，由 [of] 按主题色覆盖。
  const AppColors._darkNeutral({
    Color? selectionSurface,
    Color? selectionBorder,
  }) : surfacePage = const Color(0xFF121212),
       surfaceCard = const Color(0xFF1E1E1E),
       surfaceElevated = const Color(0xFF262626),
       surfaceMuted = const Color(0xFF2A2A2A),
       modalBarrier = const Color(0x52000000),
       noticeSurface = const Color(0xFF232323),
       highlight = const Color(0xFFFFFFFF),
       overviewSurfaceHighlight = const Color.fromRGBO(255, 255, 255, 0.035),
       desktopSidebarGlassTint = const Color(0x4D181315),
       windowsSidebarGlassTint = const Color(0xEB1E1E1E),
       desktopSidebarGlassHover = const Color(0x14FFFFFF),
       desktopSidebarGlassActive = const Color(0x1FFFFFFF),
       sidebarBackground = const Color(0xFF1A1A1A),
       sidebarHoverBackground = const Color(0x14FFFFFF),
       sidebarActiveBackground = const Color(0x1FFFFFFF),
       subscriptionHeartIcon = const Color(0xFFE06A75),
       borderSubtle = const Color(0x1FFFFFFF),
       borderStrong = const Color(0x2EFFFFFF),
       divider = const Color(0x14FFFFFF),
       selectionSurface = selectionSurface ?? const Color(0xFF3A2422),
       selectionBorder = selectionBorder ?? const Color(0xFFE9A29B),
       infoSurface = const Color(0xFF14263D),
       warningSurface = const Color(0xFF3A2A15),
       errorSurface = const Color(0xFF3A1D1B),
       errorAccentForeground = const Color(0xFFFF6B5E),
       successSurface = const Color(0xFF122E1F),
       mediaOverlaySoft = const Color(0x14000000),
       mediaOverlayStrong = const Color(0x85000000),
       mediaOverlayBorder = const Color(0x6BFFFFFF),
       mediaOverlayPlayableIcon = const Color(0xFF69B1FF),
       mediaOverlayResolutionText = const Color(0xFF91CAFF),
       mediaOverlayWatchedIcon = const Color(0xFF4CD08A),
       mediaOverlayHeartIcon = const Color(0xFFFF6B7A),
       mediaOverlayHeartSurface = const Color(0xA62B1217),
       movieCardPlayableBadgeBackground = const Color(0xFF1677FF),
       movieDetailEmptyBackground = const Color(0xFF2A2725),
       movieDetailHeroBackgroundStart = const Color(0xFF000000),
       movieDetailHeroBackgroundEnd = const Color(0xFF000000),
       movieDetailDurationIcon = const Color(0xFFD19045),
       movieDetailScoreIcon = const Color(0xFFE2B34A),
       movieDetailHeatIcon = const Color(0xFFE87881);

  static AppColors of({
    required AppThemeColor themeColor,
    required Brightness brightness,
  }) {
    final brand = themeColor.forBrightness(brightness);
    return brightness == Brightness.dark
        ? AppColors._darkNeutral(
            selectionSurface: brand.selectionSurface,
            selectionBorder: brand.selectionBorder,
          )
        : AppColors._light(
            selectionSurface: brand.selectionSurface,
            selectionBorder: brand.selectionBorder,
          );
  }

  final Color surfacePage;
  final Color surfaceCard;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color modalBarrier;
  final Color noticeSurface;
  final Color highlight;
  final Color overviewSurfaceHighlight;
  final Color desktopSidebarGlassTint;

  /// Windows 的系统模糊比 macOS vibrancy 更透明，tint 需要更实，
  /// 避免背景窗口内容干扰导航文字。
  final Color windowsSidebarGlassTint;
  final Color desktopSidebarGlassHover;
  final Color desktopSidebarGlassActive;
  final Color sidebarBackground;
  final Color sidebarHoverBackground;
  final Color sidebarActiveBackground;
  final Color subscriptionHeartIcon;
  final Color borderSubtle;
  final Color borderStrong;
  final Color divider;
  final Color selectionSurface;
  final Color selectionBorder;
  final Color infoSurface;
  final Color warningSurface;
  final Color errorSurface;
  final Color errorAccentForeground;
  final Color successSurface;
  final Color mediaOverlaySoft;
  final Color mediaOverlayStrong;

  /// 媒体图上的胶囊/圆形角标描边：亮色用灰白、暗色用半透明白，保证在深色叠加层上可见。
  final Color mediaOverlayBorder;

  /// 深色烟熏封面角标内的前景/底色（明暗主题均落在深色遮罩上，保持统一高对比度）。
  final Color mediaOverlayPlayableIcon;
  final Color mediaOverlayResolutionText;
  final Color mediaOverlayWatchedIcon;
  final Color mediaOverlayHeartIcon;
  final Color mediaOverlayHeartSurface;
  final Color movieCardPlayableBadgeBackground;
  final Color movieDetailEmptyBackground;
  final Color movieDetailHeroBackgroundStart;
  final Color movieDetailHeroBackgroundEnd;
  final Color movieDetailDurationIcon;
  final Color movieDetailScoreIcon;
  final Color movieDetailHeatIcon;

  /// 由 [of] 按明暗与主题色工厂构造，不提供逐字段运行期覆写。
  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors || identical(this, other)) {
      return this;
    }
    return AppColors(
      surfacePage: Color.lerp(surfacePage, other.surfacePage, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      modalBarrier: Color.lerp(modalBarrier, other.modalBarrier, t)!,
      noticeSurface: Color.lerp(noticeSurface, other.noticeSurface, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      overviewSurfaceHighlight: Color.lerp(
        overviewSurfaceHighlight,
        other.overviewSurfaceHighlight,
        t,
      )!,
      desktopSidebarGlassTint: Color.lerp(
        desktopSidebarGlassTint,
        other.desktopSidebarGlassTint,
        t,
      )!,
      windowsSidebarGlassTint: Color.lerp(
        windowsSidebarGlassTint,
        other.windowsSidebarGlassTint,
        t,
      )!,
      desktopSidebarGlassHover: Color.lerp(
        desktopSidebarGlassHover,
        other.desktopSidebarGlassHover,
        t,
      )!,
      desktopSidebarGlassActive: Color.lerp(
        desktopSidebarGlassActive,
        other.desktopSidebarGlassActive,
        t,
      )!,
      sidebarBackground: Color.lerp(
        sidebarBackground,
        other.sidebarBackground,
        t,
      )!,
      sidebarHoverBackground: Color.lerp(
        sidebarHoverBackground,
        other.sidebarHoverBackground,
        t,
      )!,
      sidebarActiveBackground: Color.lerp(
        sidebarActiveBackground,
        other.sidebarActiveBackground,
        t,
      )!,
      subscriptionHeartIcon: Color.lerp(
        subscriptionHeartIcon,
        other.subscriptionHeartIcon,
        t,
      )!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      selectionSurface: Color.lerp(
        selectionSurface,
        other.selectionSurface,
        t,
      )!,
      selectionBorder: Color.lerp(selectionBorder, other.selectionBorder, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      errorSurface: Color.lerp(errorSurface, other.errorSurface, t)!,
      errorAccentForeground: Color.lerp(
        errorAccentForeground,
        other.errorAccentForeground,
        t,
      )!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      mediaOverlaySoft: Color.lerp(
        mediaOverlaySoft,
        other.mediaOverlaySoft,
        t,
      )!,
      mediaOverlayStrong: Color.lerp(
        mediaOverlayStrong,
        other.mediaOverlayStrong,
        t,
      )!,
      mediaOverlayBorder: Color.lerp(
        mediaOverlayBorder,
        other.mediaOverlayBorder,
        t,
      )!,
      mediaOverlayPlayableIcon: Color.lerp(
        mediaOverlayPlayableIcon,
        other.mediaOverlayPlayableIcon,
        t,
      )!,
      mediaOverlayResolutionText: Color.lerp(
        mediaOverlayResolutionText,
        other.mediaOverlayResolutionText,
        t,
      )!,
      mediaOverlayWatchedIcon: Color.lerp(
        mediaOverlayWatchedIcon,
        other.mediaOverlayWatchedIcon,
        t,
      )!,
      mediaOverlayHeartIcon: Color.lerp(
        mediaOverlayHeartIcon,
        other.mediaOverlayHeartIcon,
        t,
      )!,
      mediaOverlayHeartSurface: Color.lerp(
        mediaOverlayHeartSurface,
        other.mediaOverlayHeartSurface,
        t,
      )!,
      movieCardPlayableBadgeBackground: Color.lerp(
        movieCardPlayableBadgeBackground,
        other.movieCardPlayableBadgeBackground,
        t,
      )!,
      movieDetailEmptyBackground: Color.lerp(
        movieDetailEmptyBackground,
        other.movieDetailEmptyBackground,
        t,
      )!,
      movieDetailHeroBackgroundStart: Color.lerp(
        movieDetailHeroBackgroundStart,
        other.movieDetailHeroBackgroundStart,
        t,
      )!,
      movieDetailHeroBackgroundEnd: Color.lerp(
        movieDetailHeroBackgroundEnd,
        other.movieDetailHeroBackgroundEnd,
        t,
      )!,
      movieDetailDurationIcon: Color.lerp(
        movieDetailDurationIcon,
        other.movieDetailDurationIcon,
        t,
      )!,
      movieDetailScoreIcon: Color.lerp(
        movieDetailScoreIcon,
        other.movieDetailScoreIcon,
        t,
      )!,
      movieDetailHeatIcon: Color.lerp(
        movieDetailHeatIcon,
        other.movieDetailHeatIcon,
        t,
      )!,
    );
  }
}

extension AppColorsThemeDataX on ThemeData {
  AppColors get appColors =>
      extension<AppColors>() ?? const AppColors.defaults();
}

/// 在当前 alpha 基础上按 [factor] 再淡化，得到「更弱」的颜色。
///
/// 对 alpha 为 1 的实色 token 等价于 `withValues(alpha: factor)`；
/// 对深色下本身就是半透明白的描边/分隔 token（[AppColors.borderSubtle] 等），
/// 使用 `withValues(alpha: factor)` 会把透明度「替换」成 factor 而反向变亮，
/// 这里改为相乘，保证深浅色下都是「更弱」的语义。
extension AppColorFadeX on Color {
  Color fadedBy(double factor) => withValues(alpha: a * factor);
}

extension AppColorsBuildContextX on BuildContext {
  AppColors get appColors => Theme.of(this).appColors;
}
