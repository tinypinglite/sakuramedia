import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_video_fit_button.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/features/player/widgets/single_media_player_host.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

/// 移动端单切片全屏横屏播放页：进入锁定横屏沉浸式、退出恢复原方向。
class MobileClipPlayerPage extends ConsumerWidget {
  const MobileClipPlayerPage({
    super.key,
    required this.streamUrl,
    required this.title,
    this.providerKey,
  });

  final String streamUrl;
  final String title;
  final String? providerKey;

  void _handleBack(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final trimmedTitle = title.trim();
    return PlayerPageShell(
      mobile: true,
      enableAppFullscreen: false,
      onBack: () => _handleBack(context),
      builder: (context, orientationLock, _, _) => SingleMediaPlayerHost(
        noPlayableMessage: l10n.clipInvalidPlaybackUrl,
        resolveTarget: (_) async {
          final resolvedUrl = resolveMediaUrl(
            rawUrl: streamUrl,
            baseUrl: ref.read(sessionStoreProvider).baseUrl,
          );
          if (resolvedUrl == null || resolvedUrl.isEmpty) return null;
          return SingleMediaPlaybackTarget(
            url: resolvedUrl,
            providerKey: providerKey,
          );
        },
        loadingBuilder: (context) => wrapWithMoviePlayerBackButton(
          onBackPressed: () => _handleBack(context),
          child: const Center(child: VideoLoadingIndicator()),
        ),
        errorBuilder: (context, message, _) => wrapWithMoviePlayerBackButton(
          onBackPressed: () => _handleBack(context),
          child: Center(child: AppEmptyState(message: message)),
        ),
        builder: (context, controller) => ThemedVideoPlayer(
          videoController: controller,
          useTouchOptimizedControls: true,
          orientationLock: orientationLock,
          topControls: [
            ...buildMoviePlayerTopControls(
              movieNumber: trimmedTitle.isEmpty
                  ? l10n.clipFallbackTitle
                  : trimmedTitle,
              onBackPressed: () => _handleBack(context),
              trailingControls: <Widget>[
                MediaPlaybackInfoButton(player: controller.player),
                const MoviePlayerVideoFitButton(),
              ],
              orientationLock: orientationLock,
            ),
          ],
          bottomControls: const <Widget>[
            MaterialPlayOrPauseButton(),
            MaterialPositionIndicator(),
            Spacer(),
          ],
        ),
      ),
    );
  }
}
