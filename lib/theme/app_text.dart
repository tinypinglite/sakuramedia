import 'package:material_ui/material_ui.dart';

/// 语义文字色调，供 [AppTextPalette.colorFor] 及菜单/指标等组件按状态取色。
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

/// Web 端按需预加载的裁剪字体族（来源于 `web/fonts/ui/`）。
const kAppWebFontFamily = 'SakuraWebSans';

/// 代码 / JSON 编辑区的等宽字体回退链。
const List<String> kAppMonospaceFontFallback = <String>[
  'Menlo',
  'Monaco',
  'Consolas',
  'monospace',
];

/// 文字色令牌。供 [AppText] 与需要独立前景色的图标/边框使用。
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

  const AppTextPalette.light({Color? accent})
    : primary = const Color(0xFF1F1A18),
      secondary = const Color(0xFF342D2A),
      tertiary = const Color(0xFF4D4440),
      muted = const Color(0xFF6B625E),
      accent = accent ?? const Color(0xFF6B2D2A),
      onMedia = const Color(0xFFFFFFFF),
      info = const Color(0xFF175CD3),
      warning = const Color(0xFFB54708),
      error = const Color(0xFFB42318),
      success = const Color(0xFF027A48);

  /// 深色文字规格；`accent` 默认为酒红暗色占位，构建主题时按品牌色注入。
  const AppTextPalette.dark({Color? accent})
    : primary = const Color(0xFFECE6E4),
      secondary = const Color(0xA3FFFFFF),
      tertiary = const Color(0x7AFFFFFF),
      muted = const Color(0x5CFFFFFF),
      accent = accent ?? const Color(0xFFE9A29B),
      onMedia = const Color(0xFFFFFFFF),
      info = const Color(0xFF84ADFF),
      warning = const Color(0xFFFDB022),
      error = const Color(0xFFFF7A70),
      success = const Color(0xFF4CD08A);

  static AppTextPalette of({required Brightness brightness, Color? accent}) {
    return brightness == Brightness.dark
        ? AppTextPalette.dark(accent: accent)
        : AppTextPalette.light(accent: accent);
  }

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

  AppTextPalette lerp(AppTextPalette? other, double t) {
    if (other is! AppTextPalette || identical(this, other)) {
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

/// 应用的文字样式，UI 层取文字样式的统一入口：`context.appText.body`。
///
/// 由两层组成：
/// 1. 9 级字号阶梯（`micro` … `displayHuge`），定义全站允许的字号与默认字重/颜色；
/// 2. 11 个高频字重或换色变体，由阶梯项通过 `.copyWith` 派生（不改字号）。
///
/// 其余偶发组合在调用处对阶梯或变体调用 `.copyWith(...)`（禁止覆写 `fontSize`，
/// 由 `test/theme/theme_source_guard_test.dart` 拦截）。
@immutable
class AppText extends ThemeExtension<AppText> {
  const AppText({required this.fontFamily, required this.palette});

  /// 主题里未注册 [AppText] 时的兜底（单测中直接使用裸 `MaterialApp` 的场景）。
  const AppText.defaults()
    : fontFamily = null,
      palette = const AppTextPalette.light();

  final String? fontFamily;
  final AppTextPalette palette;

  TextStyle _style(double size, FontWeight weight, Color color) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  // 字号阶梯（9 级）
  TextStyle get micro => _style(10, FontWeight.w400, palette.muted);
  TextStyle get caption => _style(12, FontWeight.w400, palette.secondary);
  TextStyle get body => _style(14, FontWeight.w400, palette.primary);
  TextStyle get subtitle => _style(16, FontWeight.w600, palette.primary);
  TextStyle get title => _style(18, FontWeight.w600, palette.primary);
  TextStyle get headline => _style(20, FontWeight.w600, palette.primary);
  TextStyle get display => _style(24, FontWeight.w600, palette.primary);
  TextStyle get displayLarge => _style(32, FontWeight.w600, palette.primary);
  TextStyle get displayHuge => _style(48, FontWeight.w600, palette.primary);

  // 高频字重 / 换色变体（11 个）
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

  /// 由主题构建器按平台字体与明暗色板构造，不提供逐字段运行期覆写。
  @override
  AppText copyWith() => this;

  @override
  AppText lerp(ThemeExtension<AppText>? other, double t) {
    if (other is! AppText || identical(this, other)) {
      return this;
    }
    return AppText(
      fontFamily: t < 0.5 ? fontFamily : other.fontFamily,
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
