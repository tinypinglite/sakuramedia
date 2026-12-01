import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

import 'test_api_bundle.dart';

/// 搭测试树：`ProviderScope + MaterialApp + OKToast` 一键完成。
///
/// 传 [bundle] 时自动拼 `bundle.riverpodOverrides()`，再叠加 [overrides]（后者优先）。
/// 传 [mobile] 时按桌面/移动预设自动补齐尺寸、主题、`AppPlatformScope`、
/// `AppSurfaceRuntime` 与默认 `Scaffold` 外壳。
Future<void> pumpWithProviders(
  WidgetTester tester, {
  required Widget home,
  List<Override> overrides = const [],
  TestApiBundle? bundle,
  bool? mobile,
  AppPlatform? appPlatform,
  Size? physicalSize,
  ThemeData? theme,
  bool wrapInOkToast = true,
  bool withAppLocalizations = true,
  Widget Function(Widget)? wrap,
  Locale? locale,
  Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates,
  Iterable<Locale>? supportedLocales,
}) async {
  final resolvedSize =
      physicalSize ??
      (mobile == null
          ? null
          : mobile
          ? const Size(390, 844)
          : const Size(1440, 900));
  final resolvedTheme =
      theme ??
      (mobile == null
          ? null
          : (mobile ? sakuraMobileThemeData : sakuraDesktopThemeData).copyWith(
              platform: mobile ? TargetPlatform.iOS : TargetPlatform.macOS,
            ));
  final resolvedPlatform =
      appPlatform ??
      (mobile == null
          ? null
          : mobile
          ? AppPlatform.mobile
          : AppPlatform.desktop);

  var child = home;
  if (wrap != null) {
    child = wrap(child);
  } else if (mobile != null) {
    child = Scaffold(body: child);
  }

  Widget app = MaterialApp(
    home: child,
    theme: resolvedTheme,
    builder: wrapInOkToast
        ? (context, child) => OKToast(child: child ?? const SizedBox.shrink())
        : null,
    locale: locale ?? (withAppLocalizations ? const Locale('zh') : null),
    localizationsDelegates:
        localizationsDelegates ??
        (withAppLocalizations
            ? <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ]
            : null),
    supportedLocales:
        supportedLocales ??
        (withAppLocalizations
            ? const <Locale>[Locale('zh'), Locale('en')]
            : const <Locale>[Locale('en', 'US')]),
  );

  if (resolvedPlatform != null) {
    app = AppPlatformScope(platform: resolvedPlatform, child: app);
  }

  app = ProviderScope(
    overrides: <Override>[
      if (bundle != null) ...bundle.riverpodOverrides(),
      ...overrides,
    ],
    child: app,
  );

  if (mobile != null) {
    app = AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: app,
    );
  }

  if (resolvedSize != null) {
    tester.view.physicalSize = resolvedSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(app);
}
