import 'package:material_ui/material_ui.dart';

/// 表单控件尺寸令牌：区分桌面（[defaults]）与移动（[mobile]）两套预设。
@immutable
class AppFormTokens extends ThemeExtension<AppFormTokens> {
  const AppFormTokens._({
    this.miniFieldHorizontalPadding = 10,
    this.fieldVerticalPadding = 14,
    this.miniFieldHeight = 28,
    this.miniMenuItemHeight = 34,
    this.compactFieldHeight = 36,
    this.menuItemHeight = 40,
    this.menuMaxHeight = 240,
  });

  const AppFormTokens.defaults() : this._();

  const AppFormTokens.mobile()
    : this._(
        miniFieldHorizontalPadding: 12,
        fieldVerticalPadding: 16,
        miniFieldHeight: 32,
        miniMenuItemHeight: 38,
        compactFieldHeight: 40,
        menuItemHeight: 44,
        menuMaxHeight: 260,
      );

  final double labelGap = 8;
  final double fieldHorizontalPadding = 16;
  final double menuGap = 4;

  final double miniFieldHorizontalPadding;
  final double fieldVerticalPadding;
  final double miniFieldHeight;
  final double miniMenuItemHeight;
  final double compactFieldHeight;
  final double menuItemHeight;
  final double menuMaxHeight;

  /// 由桌面/移动预设构造，不提供逐字段运行期覆写。
  @override
  AppFormTokens copyWith() => this;

  @override
  AppFormTokens lerp(ThemeExtension<AppFormTokens>? other, double t) {
    if (other is! AppFormTokens || identical(this, other)) {
      return this;
    }
    return t < 0.5 ? this : other;
  }
}

extension AppFormTokensThemeDataX on ThemeData {
  AppFormTokens get appFormTokens =>
      extension<AppFormTokens>() ?? const AppFormTokens.defaults();
}

extension AppFormTokensBuildContextX on BuildContext {
  AppFormTokens get appFormTokens => Theme.of(this).appFormTokens;
}
