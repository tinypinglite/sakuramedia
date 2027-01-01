import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/player/widgets/single_media_player_host.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_shortcut_help.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_controls_theme.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';

class QuickPlayMedia {
  const QuickPlayMedia(this.url, {this.httpHeaders, this.providerKey});

  final String url;
  final Map<String, String>? httpHeaders;
  final String? providerKey;
}

/// 「点小图 → 弹小窗立刻播」的桌面轻量播放弹窗。
class QuickPlayDialog extends StatelessWidget {
  const QuickPlayDialog({
    super.key,
    required this.title,
    required this.fallbackTitle,
    required this.resolveMedia,
    required this.noPlayableMessage,
    this.errorFallback,
    this.guardInitialSeek = false,
    this.subtitle,
  });

  final String title;
  final String fallbackTitle;
  final Future<QuickPlayMedia?> Function(BuildContext context) resolveMedia;
  final String noPlayableMessage;
  final String? errorFallback;
  final bool guardInitialSeek;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final trimmedTitle = title.trim();
    return AppDesktopDialog(
      width: context.appComponentTokens.clipPlayerDialogWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(right: spacing.xl),
            child: Text(
              trimmedTitle.isEmpty ? fallbackTitle : trimmedTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.subtitle,
            ),
          ),
          if (subtitle != null) ...[SizedBox(height: spacing.sm), subtitle!],
          SizedBox(height: spacing.md),
          ClipRRect(
            borderRadius: context.appRadius.smBorder,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(
                color: Colors.black,
                child: SingleMediaPlayerHost(
                  noPlayableMessage: noPlayableMessage,
                  errorFallback: errorFallback,
                  resolveTarget: (innerContext) async {
                    final media = await resolveMedia(innerContext);
                    if (media == null || media.url.isEmpty) return null;
                    return SingleMediaPlaybackTarget(
                      url: media.url,
                      httpHeaders: media.httpHeaders,
                      providerKey: media.providerKey,
                    );
                  },
                  errorBuilder: (context, errorMessage, retry) => Center(
                    child: AppErrorState(
                      key: const Key('quick-play-error-state'),
                      title: AppLocalizations.of(context).baseActionFailed,
                      message: errorMessage,
                      onRetry: retry,
                      retryKey: const Key('quick-play-retry-button'),
                      variant: AppStatePanelVariant.section,
                    ),
                  ),
                  builder: (context, controller) => ThemedVideoPlayer(
                    videoController: controller,
                    useTouchOptimizedControls: false,
                    guardInitialSeek: guardInitialSeek,
                    topControls: [
                      const Spacer(),
                      MediaPlaybackInfoButton(player: controller.player),
                      const MoviePlayerVideoFitButton(),
                      const MoviePlayerShortcutsButton(),
                    ],
                    bottomControls: const <Widget>[
                      SakuraDesktopPlayOrPauseButton(),
                      SakuraDesktopVolumeButton(),
                      MaterialPositionIndicator(),
                      Spacer(),
                      PlayerAppFullscreenButton(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 时刻卡「小图快播」入口：先取详情、拿首个可播源。
Future<void> showVideoQuickPlayDialog(
  BuildContext context, {
  required int videoId,
  required String title,
  Widget? subtitle,
}) async {
  if (await tryLaunchExternalVideoPlayback(
    context,
    videoId: videoId,
    title: title,
  )) {
    return;
  }
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  return showAppDialog<void>(
    context: context,
    builder: (dialogContext) => QuickPlayDialog(
      title: title,
      fallbackTitle: l10n.widgetMediaVideo,
      noPlayableMessage: l10n.widgetMediaNoPlayableMedia,
      guardInitialSeek: true,
      subtitle: subtitle,
      resolveMedia: (innerContext) async {
        final source = await resolveVideoPlaybackMedia(
          innerContext,
          videoId: videoId,
        );
        if (source == null) return null;
        return QuickPlayMedia(
          withPlaybackAttemptId(source.url),
          httpHeaders: source.httpHeaders,
          providerKey: source.providerKey,
        );
      },
    ),
  );
}
