import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/player/pages/clip_player_page.dart';
import 'package:sakuramedia/features/player/pages/video_collection_play_page.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:sakuramedia/features/player/widgets/quick_play_dialog.dart';

/// 切片 / 预览媒体播放入口（桌面 / 移动统一）：已配置外部播放器时优先交给它；否则移动端
/// 推全屏横屏 [MobileClipPlayerPage]，桌面弹 [QuickPlayDialog] 轻量弹窗。
Future<void> launchClipPlayback(
  BuildContext context, {
  required String streamUrl,
  required String title,
  String? providerKey,
  bool? mobileOverride,
}) async {
  final launchedExternal = await tryLaunchConfiguredExternalPlayer(
    context,
    title: title.trim().isEmpty
        ? AppLocalizations.of(context).clipFallbackTitle
        : title,
    resolveUrl: () async => resolveAbsoluteMediaUrl(context, streamUrl),
  );
  if (launchedExternal || !context.mounted) {
    return;
  }
  final useMobile = mobileOverride ?? isMobileAppPlatform();
  if (useMobile) {
    // 用根 Navigator 推全屏页，覆盖底部导航；切片自带 streamUrl 直接传入，
    // 无需经 go_router 把签名地址放进 URL。
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => MobileClipPlayerPage(
          streamUrl: streamUrl,
          title: title,
          providerKey: providerKey,
        ),
      ),
    );
    return;
  }
  await showAppDialog<void>(
    context: context,
    builder: (dialogContext) => QuickPlayDialog(
      title: title,
      fallbackTitle: AppLocalizations.of(context).clipFallbackTitle,
      noPlayableMessage: AppLocalizations.of(context).clipInvalidPlaybackUrl,
      resolveMedia: (innerContext) async {
        final url = resolveAbsoluteMediaUrl(innerContext, streamUrl);
        return url == null ? null : QuickPlayMedia(url, providerKey: providerKey);
      },
    ),
  );
}

/// 临时视频队列连续播放入口（如文件夹浏览连续播放）；保持 `player/pages/` 封装在 player 域内。
Future<void> launchVideoQueuePlayback(
  BuildContext context, {
  required List<VideoCollectionItemDto> initialItems,
  int startIndex = 0,
  required bool mobile,
}) async {
  await Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => VideoCollectionPlayPage(
        initialItems: initialItems,
        startIndex: startIndex,
        mobile: mobile,
      ),
    ),
  );
}
