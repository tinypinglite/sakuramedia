import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/features/image_search/presentation/actions/image_search_launcher.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/features/player/widgets/landscape_player_system_ui.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/status/presentation/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart';
import 'package:sakuramedia/widgets/base/media/video/player_app_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/media/video/throttling_player.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/features/media/widgets/media_thumbnail_action_support.dart';

typedef PlayerPageShellBuilder =
    Widget Function(
      BuildContext context,
      PlayerOrientationLock? orientationLock,
      bool isAppFullscreen,
      VoidCallback exitAppFullscreen,
    );

/// 统一承载所有内嵌播放页的外层生命周期：
/// - `mobile == true`：进入/退出横屏沉浸系统栏、维护方向锁、启用边缘滑退拦截；
/// - `mobile == false`：桌面应用内全屏（含窗口全屏与 Esc 退出）。
class PlayerPageShell extends StatefulWidget {
  const PlayerPageShell({
    super.key,
    required this.mobile,
    required this.onBack,
    required this.builder,
    this.enableAppFullscreen = true,
    this.backgroundColorBuilder,
  });

  final bool mobile;
  final VoidCallback onBack;
  final PlayerPageShellBuilder builder;
  final bool enableAppFullscreen;
  final Color Function(BuildContext context, bool isAppFullscreen)?
  backgroundColorBuilder;

  @override
  State<PlayerPageShell> createState() => _PlayerPageShellState();
}

class _PlayerPageShellState extends State<PlayerPageShell>
    with PlayerAppFullscreenStateMixin<PlayerPageShell> {
  PlayerOrientationLock? _orientationLock;

  @override
  bool get applySystemFullscreenForAppFullscreen => !widget.mobile;

  @override
  void initState() {
    super.initState();
    if (widget.mobile) {
      _orientationLock = PlayerOrientationLock();
      unawaited(enterLandscapePlayerSystemUi());
    }
  }

  @override
  void dispose() {
    disposePlayerAppFullscreen();
    final lock = _orientationLock;
    if (lock != null) {
      lock.dispose();
      unawaited(restoreSystemUiAfterLandscapePlayer());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.builder(
      context,
      _orientationLock,
      isAppFullscreen,
      exitAppFullscreen,
    );
    final scaffold = PlayerSwipeBackGuard(
      enabled: widget.mobile,
      onBack: widget.onBack,
      child: Scaffold(
        backgroundColor:
            widget.backgroundColorBuilder?.call(context, isAppFullscreen) ??
            Colors.black,
        body: widget.enableAppFullscreen
            ? PlayerAppFullscreenScope(
                isFullscreen: isAppFullscreen,
                onToggle: toggleAppFullscreen,
                child: child,
              )
            : child,
      ),
    );
    return widget.mobile ? wrapWithPlayerImmersiveOverlay(scaffold) : scaffold;
  }
}

/// 创建默认的限流播放器与硬解自适应控制器。
({ThrottlingPlayer player, VideoController videoController})
createManagedVideoPlayback({
  PlayerConfiguration configuration = const PlayerConfiguration(),
}) {
  final player = ThrottlingPlayer(configuration: configuration);
  return (
    player: player,
    videoController: VideoController(
      player,
      configuration: const VideoControllerConfiguration(hwdec: 'auto'),
    ),
  );
}

/// 播放页通用返回：优先 `go_router` pop，否则回落到指定路径或根 Navigator。
void popPlayerRoute(
  BuildContext context, {
  String? fallbackPath,
  bool allowNavigatorFallback = false,
}) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  if (fallbackPath != null && fallbackPath.isNotEmpty) {
    context.go(fallbackPath);
    return;
  }
  if (allowNavigatorFallback) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }
}

/// 在按 offset 升序排列的缩略图列表中，定位当前播放秒数对应的活动缩略图下标。
int? resolveActiveThumbnailIndex(
  List<MovieMediaThumbnailDto> thumbnails,
  int playbackSeconds,
) {
  if (thumbnails.isEmpty) return null;
  var candidate = 0;
  for (var index = 0; index < thumbnails.length; index++) {
    if (thumbnails[index].offsetSeconds <= playbackSeconds) {
      candidate = index;
      continue;
    }
    break;
  }
  return candidate;
}

/// 播放页右侧缩略图右键/长按动作菜单的统一编排（以图搜片 / 保存 / 时刻标记 / 播放）。
Future<void> showPlayerThumbnailActionMenu({
  required BuildContext context,
  required WidgetRef ref,
  required MovieMediaThumbnailDto thumbnail,
  required Offset globalPosition,
  required String fileName,
  required String imageSearchRoutePath,
  required Future<void> Function() onPlay,
  String? imageSearchFallbackPath,
  bool Function()? isStillValid,
}) async {
  if (thumbnail.mediaId <= 0 || thumbnail.thumbnailId <= 0) {
    return;
  }
  final point = await tryFindMediaPointForThumbnail(
    ref: ref,
    thumbnail: thumbnail,
  );
  if (!context.mounted || (isStillValid != null && !isStillValid())) {
    return;
  }
  final action = await showAppActionMenu<AppImageActionType>(
    context: context,
    globalPosition: globalPosition,
    items: buildImageActionMenuItems(
      buildMediaThumbnailActionDescriptors(
        l10n: AppLocalizations.of(context),
        showSearchSimilar: ref.read(imageSearchEnabledProvider),
        thumbnail: thumbnail,
        point: point,
      ),
    ),
  );
  if (!context.mounted || action == null) {
    return;
  }
  await handleMediaThumbnailAction(
    context: context,
    ref: ref,
    thumbnail: thumbnail,
    action: action,
    point: point,
    fileName: fileName,
    onSearchSimilar: () => launchImageSearchFromUrl(
      context,
      imageUrl: thumbnail.image.origin,
      routePath: imageSearchRoutePath,
      fallbackPath: imageSearchFallbackPath,
      fileName: fileName,
      replaceRouteStack: true,
    ),
    onPlay: onPlay,
  );
}

class MoviePlayerLoadingState extends StatelessWidget {
  const MoviePlayerLoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const Key('movie-player-loading-state'),
      color: context.appColors.movieDetailHeroBackgroundStart,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const SizedBox.expand(key: Key('movie-player-left-blackout')),
          Center(
            child: VideoLoadingIndicator(
              label: AppLocalizations.of(context).moviePagePlayerLoading,
            ),
          ),
        ],
      ),
    );
  }
}

class MoviePlayerErrorState extends StatelessWidget {
  const MoviePlayerErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoviePlayerPanelMessage(
      title: l10n.moviePagePlayerLoadFailedTitle,
      message: message,
      icon: Icons.play_disabled_outlined,
      actionLabel: l10n.commonRetry,
      onAction: onRetry,
    );
  }
}

class MoviePlayerEmptyState extends StatelessWidget {
  const MoviePlayerEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoviePlayerPanelMessage(
      title: l10n.moviePagePlayerEmptyTitle,
      message: l10n.moviePagePlayerEmptyMessage,
      icon: Icons.play_circle_outline_rounded,
    );
  }
}

class MoviePlayerPanelMessage extends StatelessWidget {
  const MoviePlayerPanelMessage({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.appColors.movieDetailHeroBackgroundStart,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: EdgeInsets.all(context.appSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: context.appComponentTokens.iconSize2xl,
                  color: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(height: context.appSpacing.lg),
                Text(
                  title,
                  style: context.appText.title.copyWith(
                    color: context.appTextPalette.onMedia,
                  ),
                ),
                SizedBox(height: context.appSpacing.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: context.appText.bodySoft.copyWith(
                    color: context.appTextPalette.onMedia.withValues(
                      alpha: 0.8,
                    ),
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  SizedBox(height: context.appSpacing.lg),
                  AppButton(
                    label: actionLabel!,
                    variant: AppButtonVariant.primary,
                    onPressed: onAction,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
