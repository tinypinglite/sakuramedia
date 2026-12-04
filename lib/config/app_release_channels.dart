/// 应用前后端仓库、静态版本清单与发布页地址。
///
/// [StatusApi] 通过 GitHub Pages 静态清单一次性读取前后端最新正式版本，避免
/// 客户端直连 `api.github.com` 触发匿名限流；版本浮层用发布页地址打开浏览器。
abstract final class AppReleaseChannels {
  static const String frontendRepo = 'tinypinglite/sakuramedia';
  static const String backendRepo = 'tinypinglite/sakuramediabe';

  static const String releaseFeedUrl =
      'https://tinypinglite.github.io/sakuramedia-plugin-market/app-releases.json';

  static const String frontendPageUrl =
      'https://github.com/$frontendRepo/releases/latest';
  static const String backendPageUrl =
      'https://github.com/$backendRepo/releases/latest';

  static const String wikiBaseUrl = 'https://tinypinglite.github.io/sakuramedia';

  /// 按当前语言构造 Wiki 地址：中文走 `/zh-CN/<path>`，英文走 `/<path>`。
  static String wikiUrl(String path, {required bool isChinese}) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    final prefix = isChinese ? 'zh-CN/' : '';
    return '$wikiBaseUrl/$prefix$normalized';
  }
}
