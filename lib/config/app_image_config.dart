class AppImageConfig {
  static const int imageCacheMaximumSize = 1200;
  static const int imageCacheMaximumSizeBytes = 192 * 1024 * 1024;

  // 通过 `flutter run --dart-define-from-file=.env` 覆盖,`.env` 已 gitignore。
  // 开启后不发起远端图片请求，优先用 `assets/blur_placeholders/` 下的本地风景图随机替换，
  // 目录无图时回退为纯色遮罩块（开发时防误展示）。
  static bool enableBlur = const bool.fromEnvironment(
    'ENABLE_BLUR',
    defaultValue: false,
  );
}
