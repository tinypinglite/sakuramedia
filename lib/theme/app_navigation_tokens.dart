import 'package:material_ui/material_ui.dart';

/// 导航栏与 Tab 尺寸令牌：区分桌面（[defaults]）与移动（[mobile]）两套预设。
@immutable
class AppNavigationTokens extends ThemeExtension<AppNavigationTokens> {
  const AppNavigationTokens._({
    this.desktopTabHeight = 40,
    this.compactTabHeight = 32,
    this.mobileTopTabHeight = 52,
    this.desktopTabLabelTrailingPadding = 10,
  });

  const AppNavigationTokens.defaults() : this._();

  const AppNavigationTokens.mobile()
    : this._(
        desktopTabHeight: 42,
        compactTabHeight: 36,
        mobileTopTabHeight: 36,
        desktopTabLabelTrailingPadding: 12,
      );

  final double desktopTabHeight;
  final double compactTabHeight;
  final double mobileTopTabHeight;
  final double desktopTabLabelTrailingPadding;
  final double compactIndicatorThickness = 3;
  final double desktopIndicatorThickness = 3;

  /// 由桌面/移动预设构造，不提供逐字段运行期覆写。
  @override
  AppNavigationTokens copyWith() => this;

  @override
  AppNavigationTokens lerp(
    ThemeExtension<AppNavigationTokens>? other,
    double t,
  ) {
    if (other is! AppNavigationTokens || identical(this, other)) {
      return this;
    }
    return t < 0.5 ? this : other;
  }
}

extension AppNavigationTokensThemeDataX on ThemeData {
  AppNavigationTokens get appNavigationTokens =>
      extension<AppNavigationTokens>() ?? const AppNavigationTokens.defaults();
}

extension AppNavigationTokensBuildContextX on BuildContext {
  AppNavigationTokens get appNavigationTokens =>
      Theme.of(this).appNavigationTokens;
}
