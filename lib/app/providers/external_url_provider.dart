import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/config/app_release_channels.dart';
import 'package:sakuramedia/core/platform/clipboard_copy.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:url_launcher/url_launcher.dart';

/// 用系统浏览器打开外部链接；测试通过 override 注入假实现。
typedef ExternalUrlOpener = Future<bool> Function(Uri uri);

final externalUrlOpenerProvider = Provider<ExternalUrlOpener>((ref) {
  return (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  };
});

/// 打开外部链接，失败时复制地址并给出 Toast 提示。
Future<void> openExternalUrlWithFallback(
  BuildContext context,
  WidgetRef ref,
  String url,
) async {
  final uri = Uri.tryParse(url);
  if (uri == null) {
    return;
  }
  final l10n = appL10n(context);
  final opened = await ref.read(externalUrlOpenerProvider)(uri);
  if (opened || !context.mounted) {
    return;
  }
  final copied = await copyTextToClipboard(url);
  if (!context.mounted) {
    return;
  }
  showToast(
    copied ? l10n.shellBrowserOpenFailedCopied : l10n.shellBrowserOpenFailed,
    tone: AppToastTone.error,
  );
}

/// 按当前界面语言打开对应路径的 Wiki 文档。
Future<void> openWikiGuide(
  BuildContext context,
  WidgetRef ref,
  String path,
) {
  final isChinese = Localizations.localeOf(context).languageCode == 'zh';
  return openExternalUrlWithFallback(
    context,
    ref,
    AppReleaseChannels.wikiUrl(path, isChinese: isChinese),
  );
}
