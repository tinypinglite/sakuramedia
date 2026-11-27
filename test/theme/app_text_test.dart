import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/theme.dart';

/// 锁死 `AppText` 每个角色对应的 (字号, 字重, 颜色)。
///
/// 这套期望值来自旧 `resolveAppTextStyle(size:, weight:, tone:)` 的语义，
/// 重构时代码里 600+ 处调用点被机械替换成角色名，这里保证替换没改掉视觉。
void main() {
  final theme = sakuraDesktopThemeData;
  final text = theme.appText;
  final palette = theme.appTextPalette;

  void expectRole(
    String name,
    TextStyle actual, {
    required double size,
    required FontWeight weight,
    required Color color,
  }) {
    expect(actual.fontSize, size, reason: '$name 字号');
    expect(actual.fontWeight, weight, reason: '$name 字重');
    expect(actual.color, color, reason: '$name 颜色');
    expect(actual.fontFamily, text.fontFamily, reason: '$name 字体族');
  }

  const w400 = FontWeight.w400;
  const w500 = FontWeight.w500;
  const w600 = FontWeight.w600;

  test('字号阶梯', () {
    expectRole(
      'micro',
      text.micro,
      size: 10,
      weight: w400,
      color: palette.muted,
    );
    expectRole(
      'caption',
      text.caption,
      size: 12,
      weight: w400,
      color: palette.secondary,
    );
    expectRole(
      'body',
      text.body,
      size: 14,
      weight: w400,
      color: palette.primary,
    );
    expectRole(
      'subtitle',
      text.subtitle,
      size: 16,
      weight: w600,
      color: palette.primary,
    );
    expectRole(
      'title',
      text.title,
      size: 18,
      weight: w600,
      color: palette.primary,
    );
    expectRole(
      'headline',
      text.headline,
      size: 20,
      weight: w600,
      color: palette.primary,
    );
    expectRole(
      'display',
      text.display,
      size: 24,
      weight: w600,
      color: palette.primary,
    );
    expectRole(
      'displayLarge',
      text.displayLarge,
      size: 32,
      weight: w600,
      color: palette.primary,
    );
    expectRole(
      'displayHuge',
      text.displayHuge,
      size: 48,
      weight: w600,
      color: palette.primary,
    );
  });

  test('字重与换色变体', () {
    expectRole(
      'captionMid',
      text.captionMid,
      size: 12,
      weight: w500,
      color: palette.secondary,
    );
    expectRole(
      'captionStrong',
      text.captionStrong,
      size: 12,
      weight: w600,
      color: palette.secondary,
    );
    expectRole(
      'captionMuted',
      text.captionMuted,
      size: 12,
      weight: w400,
      color: palette.muted,
    );
    expectRole(
      'captionError',
      text.captionError,
      size: 12,
      weight: w400,
      color: palette.error,
    );
    expectRole(
      'captionWarning',
      text.captionWarning,
      size: 12,
      weight: w400,
      color: palette.warning,
    );
    expectRole(
      'bodySoft',
      text.bodySoft,
      size: 14,
      weight: w400,
      color: palette.secondary,
    );
    expectRole(
      'bodyMuted',
      text.bodyMuted,
      size: 14,
      weight: w400,
      color: palette.muted,
    );
    expectRole(
      'bodyMid',
      text.bodyMid,
      size: 14,
      weight: w500,
      color: palette.primary,
    );
    expectRole(
      'bodyBold',
      text.bodyBold,
      size: 14,
      weight: w600,
      color: palette.primary,
    );
    expectRole(
      'subtitleMid',
      text.subtitleMid,
      size: 16,
      weight: w500,
      color: palette.primary,
    );
    expectRole(
      'microSoft',
      text.microSoft,
      size: 10,
      weight: w400,
      color: palette.secondary,
    );
  });

  test('Material 兜底文字样式与 AppText 对齐', () {
    // 裸 `Text` 靠 `DefaultTextStyle`（= textTheme.bodyMedium）拿样式，
    // 旧实现把它换成了没有颜色的空壳，这里锁死不再回归。
    expect(theme.textTheme.bodyMedium!.fontSize, text.body.fontSize);
    expect(theme.textTheme.bodyMedium!.fontWeight, text.body.fontWeight);
    expect(theme.textTheme.bodyMedium!.color, text.body.color);
    expect(theme.textTheme.bodySmall!.fontSize, text.caption.fontSize);
    expect(theme.textTheme.bodySmall!.color, text.caption.color);
    expect(theme.textTheme.labelSmall!.fontSize, text.micro.fontSize);
  });

  test('深色主题只换颜色，不换字号字重', () {
    final dark = buildSakuraDesktopThemeData(brightness: Brightness.dark);
    final darkText = dark.appText;
    expect(darkText.body.fontSize, text.body.fontSize);
    expect(darkText.body.fontWeight, text.body.fontWeight);
    expect(darkText.body.color, dark.appTextPalette.primary);
    expect(darkText.caption.color, dark.appTextPalette.secondary);
    expect(dark.appTextPalette.primary, isNot(palette.primary));
  });

  test('tone 取色与 role 颜色同源', () {
    for (final tone in AppTextTone.values) {
      expect(theme.appTextPalette.colorFor(tone), switch (tone) {
        AppTextTone.primary => palette.primary,
        AppTextTone.secondary => palette.secondary,
        AppTextTone.tertiary => palette.tertiary,
        AppTextTone.muted => palette.muted,
        AppTextTone.accent => palette.accent,
        AppTextTone.onMedia => palette.onMedia,
        AppTextTone.info => palette.info,
        AppTextTone.warning => palette.warning,
        AppTextTone.error => palette.error,
        AppTextTone.success => palette.success,
      }, reason: '$tone');
    }
  });
}
