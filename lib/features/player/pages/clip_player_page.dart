import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/player/widgets/media_playback_info_button.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_controls.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/themed_video_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

/// 移动端单切片全屏横屏播放页：进入锁定横屏沉浸式、退出恢复原方向。
class MobileClipPlayerPage extends ConsumerStatefulWidget {
  const MobileClipPlayerPage({
    super.key,
    required this.streamUrl,
    required this.title,
  });

  final String streamUrl;
  final String title;

  @override
  ConsumerState<MobileClipPlayerPage> createState() =>
      _MobileClipPlayerPageState();
}

class _MobileClipPlayerPageState extends ConsumerState<MobileClipPlayerPage> {
  Player? _player;
  VideoController? _controller;
  bool _hasResolvedUrl = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  void _open() {
    if (!mounted) return;
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    final resolvedUrl = resolveMediaUrl(
      rawUrl: widget.streamUrl,
      baseUrl: baseUrl,
    );
    if (resolvedUrl == null || resolvedUrl.isEmpty) {
      setState(() => _hasResolvedUrl = false);
      return;
    }
    final playback = createManagedVideoPlayback();
    setState(() {
      _player = playback.player;
      _controller = playback.videoController;
    });
    playback.player.open(Media(resolvedUrl));
  }

  void _handleBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PlayerPageShell(
      mobile: true,
      enableAppFullscreen: false,
      onBack: _handleBack,
      builder: (context, orientationLock, _, _) =>
          _buildBody(context, orientationLock),
    );
  }

  Widget _buildBody(
    BuildContext context,
    PlayerOrientationLock? orientationLock,
  ) {
    final l10n = AppLocalizations.of(context);
    if (!_hasResolvedUrl) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        backButtonKey: const Key('mobile-clip-player-back-button'),
        child: Center(
          child: AppEmptyState(message: l10n.clipInvalidPlaybackUrl),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) {
      return wrapWithMoviePlayerBackButton(
        onBackPressed: _handleBack,
        backButtonKey: const Key('mobile-clip-player-back-button'),
        child: const Center(child: VideoLoadingIndicator()),
      );
    }
    final title = widget.title.trim();
    return ThemedVideoPlayer(
      videoController: controller,
      useTouchOptimizedControls: true,
      videoKey: const Key('mobile-clip-player-video'),
      orientationLock: orientationLock,
      topControls: [
        ...buildMoviePlayerTopControls(
          movieNumber: title.isEmpty ? l10n.clipFallbackTitle : title,
          onBackPressed: _handleBack,
          trailingControls: <Widget>[
            MediaPlaybackInfoButton(player: controller.player),
          ],
          orientationLock: orientationLock,
        ),
      ],
      bottomControls: const <Widget>[
        MaterialPlayOrPauseButton(),
        MaterialPositionIndicator(),
        Spacer(),
      ],
    );
  }
}
