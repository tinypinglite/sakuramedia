import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/player/widgets/player_page_shell.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

/// 单媒体播放目标描述（供单播页与桌面快播弹窗共用）。
class SingleMediaPlaybackTarget {
  const SingleMediaPlaybackTarget({
    required this.url,
    this.httpHeaders,
    this.providerKey,
    this.initialPositionSeconds,
  });

  final String url;
  final Map<String, String>? httpHeaders;
  final String? providerKey;
  final int? initialPositionSeconds;
}

/// 统一承载单媒体播放的异步解析、播放器生命周期、首帧/错误处理与重试。
class SingleMediaPlayerHost extends StatefulWidget {
  const SingleMediaPlayerHost({
    super.key,
    required this.resolveTarget,
    required this.noPlayableMessage,
    required this.errorBuilder,
    required this.builder,
    this.errorFallback,
    this.loadingBuilder,
    this.onPlayerCreated,
  });

  final Future<SingleMediaPlaybackTarget?> Function(BuildContext context)
  resolveTarget;
  final String noPlayableMessage;
  final String? errorFallback;
  final WidgetBuilder? loadingBuilder;
  final Widget Function(
    BuildContext context,
    String errorMessage,
    VoidCallback retry,
  )
  errorBuilder;
  final Widget Function(BuildContext context, VideoController controller)
  builder;
  final void Function(ThrottlingPlayer player)? onPlayerCreated;

  @override
  State<SingleMediaPlayerHost> createState() => _SingleMediaPlayerHostState();
}

class _SingleMediaPlayerHostState extends State<SingleMediaPlayerHost> {
  ThrottlingPlayer? _player;
  VideoController? _controller;
  bool _isLoading = true;
  String? _errorMessage;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _requestVersion++;
    _player?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final version = _requestVersion;
    if (!mounted) return;
    try {
      final target = await widget.resolveTarget(context);
      if (!mounted || version != _requestVersion) return;
      if (target == null || target.url.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = widget.noPlayableMessage;
        });
        return;
      }
      final playback = createManagedVideoPlayback();
      widget.onPlayerCreated?.call(playback.player);
      setState(() {
        _isLoading = false;
        _player = playback.player;
        _controller = playback.videoController;
      });
      await playback.player.open(
        Media(
          target.url,
          extras: playbackExtrasForProvider(target.providerKey),
          httpHeaders:
              target.httpHeaders ??
              playbackHttpHeadersForProvider(target.providerKey),
        ),
      );
      if (!mounted || version != _requestVersion) return;
      final initialPositionSeconds = target.initialPositionSeconds;
      if (initialPositionSeconds != null && initialPositionSeconds > 0) {
        await playback.player.seek(
          Duration(seconds: initialPositionSeconds),
          immediate: true,
        );
      }
    } catch (error) {
      if (!mounted || version != _requestVersion) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isLoading = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: widget.errorFallback ?? l10n.widgetMediaLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  void _retry() {
    _requestVersion++;
    _player?.dispose();
    _player = null;
    _controller = null;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final errorMessage = _errorMessage;
    if (errorMessage != null) {
      return widget.errorBuilder(context, errorMessage, _retry);
    }
    final controller = _controller;
    if (_isLoading || controller == null) {
      return widget.loadingBuilder?.call(context) ??
          const Center(child: VideoLoadingIndicator());
    }
    return widget.builder(context, controller);
  }
}
