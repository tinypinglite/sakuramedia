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

    test('平台预设 ThemeExtension 按中点离散切换且相同实例短路', () {
      const desktopComp = AppComponentTokens.defaults();
      const mobileComp = AppComponentTokens.mobile();
      expect(
        identical(desktopComp.lerp(desktopComp, 0.5), desktopComp),
        isTrue,
      );
      expect(identical(desktopComp.lerp(mobileComp, 0.4), desktopComp), isTrue);
      expect(identical(desktopComp.lerp(mobileComp, 0.5), mobileComp), isTrue);

      const desktopForm = AppFormTokens.defaults();
      const mobileForm = AppFormTokens.mobile();
      expect(identical(desktopForm.lerp(mobileForm, 0.4), desktopForm), isTrue);
      expect(identical(desktopForm.lerp(mobileForm, 0.5), mobileForm), isTrue);

      const desktopNav = AppNavigationTokens.defaults();
      const mobileNav = AppNavigationTokens.mobile();
      expect(identical(desktopNav.lerp(mobileNav, 0.4), desktopNav), isTrue);
      expect(identical(desktopNav.lerp(mobileNav, 0.5), mobileNav), isTrue);
    });
  });

  group('桌面与移动预设契约', () {
    test('AppComponentTokens 桌面与移动分档数值保持准确', () {
      final desktop = buildSakuraDesktopThemeData().appComponentTokens;
      final mobile = buildSakuraMobileThemeData().appComponentTokens;

      expect(desktop.buttonHeightMd, 36);
      expect(mobile.buttonHeightMd, 40);
      expect(desktop.buttonHeightSm, 32);
      expect(mobile.buttonHeightSm, 36);
      expect(desktop.buttonHeightXs, 28);
      expect(mobile.buttonHeightXs, 32);
      expect(desktop.buttonHeight2xs, 24);
      expect(mobile.buttonHeight2xs, 28);
      expect(desktop.buttonHorizontalPaddingMd, 14);
      expect(mobile.buttonHorizontalPaddingMd, 16);
      expect(desktop.buttonHorizontalPaddingSm, 10);
      expect(mobile.buttonHorizontalPaddingSm, 12);
      expect(desktop.buttonHorizontalPaddingXs, 8);
      expect(mobile.buttonHorizontalPaddingXs, 10);
      expect(desktop.buttonHorizontalPadding2xs, 6);
      expect(mobile.buttonHorizontalPadding2xs, 8);
      expect(desktop.switchTrackWidth, 36);
      expect(mobile.switchTrackWidth, 44);
      expect(desktop.switchTrackHeight, 20);
      expect(mobile.switchTrackHeight, 24);
      expect(desktop.switchThumbDiameter, 16);
      expect(mobile.switchThumbDiameter, 18);
      expect(desktop.downloadTaskCoverWidth, 220);
      expect(mobile.downloadTaskCoverWidth, 96);
      expect(desktop.importMetadataCandidateCoverWidth, 160);
      expect(mobile.importMetadataCandidateCoverWidth, 128);
      expect(desktop.importMetadataCandidateCoverHeight, 90);
      expect(mobile.importMetadataCandidateCoverHeight, 72);
      expect(desktop.listRowCoverWidth, 234);
      expect(mobile.listRowCoverWidth, 92);
      expect(desktop.listGroupHeaderCoverWidth, 120);
      expect(mobile.listGroupHeaderCoverWidth, 96);
      expect(desktop.listGroupHeaderCoverHeight, 68);
      expect(mobile.listGroupHeaderCoverHeight, 54);
      expect(desktop.movieDetailPillHorizontalPadding, 8);
      expect(mobile.movieDetailPillHorizontalPadding, 9);
      expect(desktop.movieDetailPillVerticalPadding, 4);
      expect(mobile.movieDetailPillVerticalPadding, 5);
      expect(desktop.playlistBannerHeight, 100);
      expect(mobile.playlistBannerHeight, 104);
      expect(desktop.mobileBottomNavHeight, 52);
      expect(mobile.mobileBottomNavHeight, 56);
      expect(desktop.mobileLatestMovieCardWidth, 142);
      expect(mobile.mobileLatestMovieCardWidth, 148);
      // 共享固定字段一致
      expect(desktop.listRowCoverHeight, 132);
      expect(mobile.listRowCoverHeight, 132);
      expect(desktop.cardGridMaxColumns, 8);
      expect(mobile.cardGridMaxColumns, 8);
    });

    test('仅动态变化的 6 个类注册为 ThemeExtension，全局常量类直接可用', () {
      final theme = buildSakuraDesktopThemeData();
      expect(theme.extensions.length, 6);
      expect(theme.appSpacing.md, 12);
      expect(theme.appRadius.md, 12);
      expect(theme.appOverlayTokens.hoverAlpha, 0.08);
      expect(theme.appSidebarTokens.expandedFootprintWidth, 236);
      expect(theme.appToastTokens.textSize, 15);
    });
  });
}
