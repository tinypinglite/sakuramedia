import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';

void main() {
  group('明暗主题交互叠色', () {
    test('深色主题使用深色主文字色生成 hover/highlight/focus 与按钮叠色', () {
      for (final theme in <ThemeData>[
        buildSakuraDesktopThemeData(brightness: Brightness.dark),
        buildSakuraMobileThemeData(brightness: Brightness.dark),
      ]) {
        final darkInk = theme.appTextPalette.primary;
        final overlay = theme.appOverlayTokens;
        final expectedHover = darkInk.withValues(alpha: overlay.hoverAlpha);
        final expectedPress = darkInk.withValues(alpha: overlay.pressAlpha);

        expect(darkInk, isNot(const AppTextPalette.light().primary));
        expect(theme.hoverColor, expectedHover);
        expect(theme.highlightColor, expectedPress);
        expect(theme.focusColor, expectedPress);

        final buttonOverlay = theme.elevatedButtonTheme.style!.overlayColor!;
        expect(
          buttonOverlay.resolve(<WidgetState>{WidgetState.hovered}),
          expectedHover,
        );
        expect(
          buttonOverlay.resolve(<WidgetState>{WidgetState.pressed}),
          expectedPress,
        );
        expect(
          buttonOverlay.resolve(<WidgetState>{WidgetState.focused}),
          expectedPress,
        );
        expect(buttonOverlay.resolve(<WidgetState>{}), isNull);
      }
    });

    test('浅色主题使用浅色主文字色生成交互叠色', () {
      final theme = buildSakuraDesktopThemeData();
      final lightInk = theme.appTextPalette.primary;
      final overlay = theme.appOverlayTokens;

      expect(theme.hoverColor, lightInk.withValues(alpha: overlay.hoverAlpha));
      expect(
        theme.highlightColor,
        lightInk.withValues(alpha: overlay.pressAlpha),
      );
    });
  });

  group('主题色注入', () {
    test('所有 AppThemeColor 在明暗模式下都正确注入品牌槽位', () {
      for (final themeColor in AppThemeColor.values) {
        for (final brightness in Brightness.values) {
          final theme = buildSakuraDesktopThemeData(
            brightness: brightness,
            themeColor: themeColor,
          );
          final brand = themeColor.forBrightness(brightness);

          expect(theme.appColors.selectionSurface, brand.selectionSurface);
          expect(theme.appColors.selectionBorder, brand.selectionBorder);
          expect(theme.appTextPalette.accent, brand.accent);
        }
      }
    });
  });

  group('ThemeExtension 插值与短路', () {
    test('AppColors.lerp 相同实例短路，明暗切换平滑插值', () {
      final light = AppColors.of(
        themeColor: AppThemeColor.crimson,
        brightness: Brightness.light,
      );
      final dark = AppColors.of(
        themeColor: AppThemeColor.crimson,
        brightness: Brightness.dark,
      );

      expect(identical(light.lerp(light, 0.5), light), isTrue);

      final mid = light.lerp(dark, 0.5);
      expect(
        mid.surfacePage,
        Color.lerp(light.surfacePage, dark.surfacePage, 0.5),
      );
      expect(
        mid.selectionBorder,
        Color.lerp(light.selectionBorder, dark.selectionBorder, 0.5),
      );
    });

    test('AppShadows.lerp 相同实例短路，明暗切换平滑插值阴影色', () {
      const light = AppShadows.defaults();
      const dark = AppShadows.dark();

      expect(identical(light.lerp(light, 0.5), light), isTrue);

      final mid = light.lerp(dark, 0.5);
      expect(mid.color, Color.lerp(light.color, dark.color, 0.5));
      expect(
        mid.indicatorColor,
        Color.lerp(light.indicatorColor, dark.indicatorColor, 0.5),
      );
    });

    test('AppText.lerp 相同实例短路，插值色板并按阈值切换字体族', () {
      const a = AppText(fontFamily: null, palette: AppTextPalette.light());
      const b = AppText(
        fontFamily: kAppWindowsFontFamily,
        palette: AppTextPalette.dark(),
      );

      expect(identical(a.lerp(a, 0.5), a), isTrue);

      final early = a.lerp(b, 0.25);
      expect(early.fontFamily, isNull);
      expect(
        early.palette.primary,
        Color.lerp(a.palette.primary, b.palette.primary, 0.25),
      );

      final late = a.lerp(b, 0.75);
      expect(late.fontFamily, kAppWindowsFontFamily);
      expect(
        late.palette.primary,
        Color.lerp(a.palette.primary, b.palette.primary, 0.75),
      );
    });
  });

  group('AppText 与 Material 兜底对齐', () {
    test('Material 兜底文字样式与 AppText 对齐，深色主题只换颜色不换字号字重', () {
      final light = sakuraDesktopThemeData;
      final lightText = light.appText;

      // 裸 `Text` 靠 `DefaultTextStyle`（= textTheme.bodyMedium）拿样式，
      // 防止回归成无颜色空壳。
      expect(light.textTheme.bodyMedium!.fontSize, lightText.body.fontSize);
      expect(light.textTheme.bodyMedium!.fontWeight, lightText.body.fontWeight);
      expect(light.textTheme.bodyMedium!.color, lightText.body.color);
      expect(light.textTheme.bodySmall!.fontSize, lightText.caption.fontSize);
      expect(light.textTheme.bodySmall!.color, lightText.caption.color);
      expect(light.textTheme.labelSmall!.fontSize, lightText.micro.fontSize);

      final dark = buildSakuraDesktopThemeData(brightness: Brightness.dark);
      final darkText = dark.appText;
      expect(darkText.body.fontSize, lightText.body.fontSize);
      expect(darkText.body.fontWeight, lightText.body.fontWeight);
      expect(darkText.body.color, dark.appTextPalette.primary);
      expect(darkText.caption.color, dark.appTextPalette.secondary);
      expect(dark.appTextPalette.primary, isNot(light.appTextPalette.primary));
    });
  });
}
