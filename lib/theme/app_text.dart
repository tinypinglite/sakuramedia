import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 字号阶梯。**唯一**允许的字号来源：9 级，一一对应 [AppText] 的同名 getter。
///
/// 阶梯之外的尺寸不存在，也没有参数化出口——需要新尺寸时先改这里，
/// 不要在调用点调 `.copyWith(fontSize:)`。
enum AppTextTone {
  primary,
  secondary,
  tertiary,
  muted,
  accent,
  onMedia,
  info,
  warning,
  error,
  success,
}

/// Windows 上统一用单个中文字体族，避免逐字形回退。
const kAppWindowsFontFamily = 'Microsoft YaHei';

/// 代码 / JSON 编辑区的等宽字体回退链。
const List<String> kAppMonospaceFontFallback = <String>[
  'Menlo',
  'Monaco',
  'Consolas',
  'monospace',
];

/// 文字色令牌。只给 [AppText] 与需要独立前景色的图标/边框使用。
@immutable
class AppTextPalette {
  const AppTextPalette({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.muted,
    required this.accent,
    required this.onMedia,
    required this.info,
    required this.warning,
    required this.error,
    required this.success,
  });

  const AppTextPalette.light()
    : primary = const Color(0xFF1F1A18),
      secondary = const Color(0xFF342D2A),
      tertiary = const Color(0xFF4D4440),
      muted = const Color(0xFF6B625E),
      accent = const Color(0xFF6B2D2A),
      onMedia = const Color(0xFFFFFFFF),
      info = const Color(0xFF175CD3),
      warning = const Color(0xFFB54708),
      error = const Color(0xFFB42318),
      success = const Color(0xFF027A48);

  /// 深色文字规格；`accent` 先用酒红暗色占位，由主题构建按主题色覆盖。
  const AppTextPalette.dark()
    : primary = const Color(0xFFECE6E4),
      secondary = const Color(0xA3FFFFFF),
      tertiary = const Color(0x7AFFFFFF),
      muted = const Color(0x5CFFFFFF),
      accent = const Color(0xFFE9A29B),
      onMedia = const Color(0xFFFFFFFF),
      info = const Color(0xFF84ADFF),
      warning = const Color(0xFFFDB022),
      error = const Color(0xFFFF7A70),
      success = const Color(0xFF4CD08A);

  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color muted;
  final Color accent;
  final Color onMedia;
  final Color info;
  final Color warning;
  final Color error;
  final Color success;

  Color colorFor(AppTextTone tone) {
    return switch (tone) {
      AppTextTone.primary => primary,
      AppTextTone.secondary => secondary,
      AppTextTone.tertiary => tertiary,
      AppTextTone.muted => muted,
      AppTextTone.accent => accent,
      AppTextTone.onMedia => onMedia,
      AppTextTone.info => info,
      AppTextTone.warning => warning,
      AppTextTone.error => error,
      AppTextTone.success => success,
    };
  }

  AppTextPalette copyWith({
    Color? primary,
    Color? secondary,
    Color? tertiary,
    Color? muted,
    Color? accent,
    Color? onMedia,
    Color? info,
    Color? warning,
    Color? error,
    Color? success,
  }) {
    return AppTextPalette(
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      tertiary: tertiary ?? this.tertiary,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      onMedia: onMedia ?? this.onMedia,
      info: info ?? this.info,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  AppTextPalette lerp(AppTextPalette? other, double t) {
    if (other is! AppTextPalette) {
      return this;
    }
    return AppTextPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onMedia: Color.lerp(onMedia, other.onMedia, t)!,
      info: Color.lerp(info, other.info, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

/// 应用的文字样式。**UI 层取文字样式的唯一入口**：`context.appText.body`。
///
/// 结构分两层，只有这两层允许存在：
/// 1. 字号阶梯 —— 9 级，一个尺寸一个名字（micro … displayHuge）。
/// 2. 字重 / 换色变体 —— 必须由阶梯项 `.copyWith` 派生，禁止重写字号字重。
///
/// 加新 getter 的门槛（写死在 guard 测试里）：**≥10 处使用**，或属于 9 级阶梯。
/// 达不到就走 `context.appText.<role>.copyWith(...)`，不要加第 18 个名字。
@immutable
class AppText extends ThemeExtension<AppText> {
  const AppText({required this.fontFamily, required this.palette});

  /// 主题里没注册 [AppText] 时的兜底（单测里直接用裸 `MaterialApp` 的场景）。
  const AppText.defaults()
    : fontFamily = null,
      palette = const AppTextPalette.light();

  final String? fontFamily;
  final AppTextPalette palette;

  TextStyle _s(double size, FontWeight weight, Color color) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  // ── 字号阶梯 ────────────────────────────────────────────────────────
  TextStyle get micro => _s(10, FontWeight.w400, palette.muted);
  TextStyle get caption => _s(12, FontWeight.w400, palette.secondary);
  TextStyle get body => _s(14, FontWeight.w400, palette.primary);
  TextStyle get subtitle => _s(16, FontWeight.w600, palette.primary);
  TextStyle get title => _s(18, FontWeight.w600, palette.primary);
  TextStyle get headline => _s(20, FontWeight.w600, palette.primary);
  TextStyle get display => _s(24, FontWeight.w600, palette.primary);
  TextStyle get displayLarge => _s(32, FontWeight.w600, palette.primary);
  TextStyle get displayHuge => _s(48, FontWeight.w600, palette.primary);

  // ── 字重 / 换色变体 ──────────────────────────────────────────────────
  TextStyle get captionMid => caption.copyWith(fontWeight: FontWeight.w500);
  TextStyle get captionStrong => caption.copyWith(fontWeight: FontWeight.w600);
  TextStyle get captionMuted => caption.copyWith(color: palette.muted);
  TextStyle get captionError => caption.copyWith(color: palette.error);
  TextStyle get captionWarning => caption.copyWith(color: palette.warning);
  TextStyle get bodySoft => body.copyWith(color: palette.secondary);
  TextStyle get bodyMuted => body.copyWith(color: palette.muted);
  TextStyle get bodyMid => body.copyWith(fontWeight: FontWeight.w500);
  TextStyle get bodyBold => body.copyWith(fontWeight: FontWeight.w600);
  TextStyle get subtitleMid => subtitle.copyWith(fontWeight: FontWeight.w500);
  TextStyle get microSoft => micro.copyWith(color: palette.secondary);

  @override
  AppText copyWith({String? fontFamily, AppTextPalette? palette}) {
    return AppText(
      fontFamily: fontFamily ?? this.fontFamily,
      palette: palette ?? this.palette,
    );
  }

  @override
  AppText lerp(ThemeExtension<AppText>? other, double t) {
    if (other is! AppText) {
      return this;
    }
    return AppText(
      fontFamily: fontFamily,
      palette: palette.lerp(other.palette, t),
    );
  }
}

extension AppTextBuildContextX on BuildContext {
  AppText get appText => Theme.of(this).appText;

  /// 文字色令牌；需要给图标/边框上色时用，不要拿它拼 `TextStyle`。
  AppTextPalette get appTextPalette => appText.palette;
}

extension AppTextThemeDataX on ThemeData {
  AppText get appText => extension<AppText>() ?? const AppText.defaults();

  AppTextPalette get appTextPalette => appText.palette;
}
