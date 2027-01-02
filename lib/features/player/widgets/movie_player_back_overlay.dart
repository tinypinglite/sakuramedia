import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/providers/player_video_fit_preference_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/media/video/player_orientation_lock.dart';
import 'package:sakuramedia/widgets/base/navigation/app_back_button.dart';

const Duration _videoFitToastDuration = Duration(milliseconds: 1200);

class _MoviePlayerOverlayIconButton extends StatelessWidget {
  const _MoviePlayerOverlayIconButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final button = AppInteractiveSurface(
      onTap: onPressed,
      child: SizedBox(
        width: context.appOverlayTokens.playerBackBadgeMinHeight,
        height: context.appOverlayTokens.playerBackBadgeMinHeight,
        child: Icon(
          icon,
          size: context.appComponentTokens.iconSizeSm,
          color: active
              ? context.appTextPalette.accent
              : context.appTextPalette.onMedia,
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

class MoviePlayerBackButton extends StatelessWidget {
  const MoviePlayerBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppBackButton(
      variant: AppBackButtonVariant.mediaOverlay,
      onPressed: onPressed,
    );
  }
}

class MoviePlayerInfoButton extends StatelessWidget {
  const MoviePlayerInfoButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _MoviePlayerOverlayIconButton(
      icon: Icons.info_outline_rounded,
      onPressed: onPressed,
      tooltip: AppLocalizations.of(context).widgetMoviePlayerInfoTooltip,
    );
  }
}

/// 播放器顶栏画面填充模式切换按钮：适应 → 填充 → 拉伸。
class MoviePlayerVideoFitButton extends ConsumerWidget {
  const MoviePlayerVideoFitButton({super.key});

  static String _modeLabel(AppLocalizations l10n, PlayerVideoFitMode mode) =>
      switch (mode) {
        PlayerVideoFitMode.contain => l10n.widgetMoviePlayerVideoFitContain,
        PlayerVideoFitMode.cover => l10n.widgetMoviePlayerVideoFitCover,
        PlayerVideoFitMode.fill => l10n.widgetMoviePlayerVideoFitFill,
      };

  static IconData _modeIcon(PlayerVideoFitMode mode) => switch (mode) {
    PlayerVideoFitMode.contain => Icons.fit_screen_outlined,
    PlayerVideoFitMode.cover => Icons.crop_free_rounded,
    PlayerVideoFitMode.fill => Icons.open_in_full_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode =
        ref.watch(playerVideoFitPreferenceControllerProvider).value ??
        PlayerVideoFitMode.contain;
    return _MoviePlayerOverlayIconButton(
      icon: _modeIcon(mode),
      active: mode != PlayerVideoFitMode.contain,
      tooltip: l10n.widgetMoviePlayerVideoFitTooltip(_modeLabel(l10n, mode)),
      onPressed: () {
        final next = mode.next;
        ref.read(playerVideoFitPreferenceControllerProvider.notifier).cycle();
        dismissAllToast();
        showToast(
          l10n.widgetMoviePlayerVideoFitTooltip(_modeLabel(l10n, next)),
          context: context,
          duration: _videoFitToastDuration,
        );
      },
    );
  }
}

/// 移动端播放页的方向锁开关：锁定横屏 ↔ 跟随系统方向。
class MoviePlayerOrientationLockButton extends StatelessWidget {
  const MoviePlayerOrientationLockButton({super.key, required this.lock});

  final PlayerOrientationLock lock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: lock,
      builder: (context, _) {
        final isLocked = lock.isLocked;
        return _MoviePlayerOverlayIconButton(
          icon: isLocked
              ? Icons.screen_lock_rotation_rounded
              : Icons.screen_rotation_rounded,
          tooltip: isLocked
              ? l10n.widgetMoviePlayerUnlockOrientation
              : l10n.widgetMoviePlayerLockOrientation,
          onPressed: lock.toggle,
        );
      },
    );
  }
}

class MoviePlayerCurrentNumberBadge extends StatelessWidget {
  const MoviePlayerCurrentNumberBadge({
    super.key,
    required this.movieNumber,
    this.compact = false,
  });

  final String movieNumber;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    final maxWidth = compact ? 66.0 : overlayTokens.playerBackBadgeMaxWidth;

    return Material(
      type: MaterialType.transparency,
      borderRadius: context.appRadius.pillBorder,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SizedBox(
          height: overlayTokens.playerBackBadgeMinHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : overlayTokens.controlTrailingGap,
            ),
            child: Align(
              widthFactor: 1,
              alignment: Alignment.centerLeft,
              child: Text(
                movieNumber.trim(),
                style:
                    (compact ? context.appText.caption : context.appText.body)
                        .copyWith(color: context.appTextPalette.onMedia),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MoviePlayerBackWithNumberControl extends StatelessWidget {
  const MoviePlayerBackWithNumberControl({
    super.key,
    required this.onPressed,
    required this.movieNumber,
    this.compact = false,
    this.flexibleNumber = false,
  });

  final VoidCallback onPressed;
  final String movieNumber;
  final bool compact;
  final bool flexibleNumber;

  @override
  Widget build(BuildContext context) {
    final badge = MoviePlayerCurrentNumberBadge(
      movieNumber: movieNumber,
      compact: compact,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MoviePlayerBackButton(onPressed: onPressed),
        SizedBox(width: context.appSpacing.xs / 2),
        if (flexibleNumber) Flexible(child: badge) else badge,
      ],
    );
  }
}

class MoviePlayerBackOverlay extends StatelessWidget {
  const MoviePlayerBackOverlay({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    // Align(topLeft) 收口 tight 约束，保证在 StackFit.expand 中按钮始终贴左上角。
    return Align(
      alignment: Alignment.topLeft,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: overlayTokens.playerBackOverlayLeft,
            top: overlayTokens.playerBackOverlayTop,
          ),
          child: MoviePlayerBackButton(onPressed: onPressed),
        ),
      ),
    );
  }
}

/// 禁止播放页所在路由的边缘滑退，同时保留系统返回和页面返回按钮。
///
/// `canPop: false` 会让 `CupertinoPage` 不注册侧滑返回；系统返回触发
/// [onPopInvokedWithResult] 后再交给 [onBack]。因此 [onBack] 必须直接
/// `pop`，不能调用会再次咨询 `PopScope` 的 `maybePop`。
class PlayerSwipeBackGuard extends StatelessWidget {
  const PlayerSwipeBackGuard({
    super.key,
    required this.onBack,
    required this.child,
    this.enabled = true,
  });

  final VoidCallback onBack;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return child;
    }
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          onBack();
        }
      },
      child: child,
    );
  }
}

/// 把「播放器未就绪」UI 包进 [Stack]，左上角叠一个独立于 media_kit 的返回按钮。
Widget wrapWithMoviePlayerBackButton({
  required Widget child,
  required VoidCallback onBackPressed,
}) {
  return Stack(
    children: [
      Positioned.fill(child: child),
      MoviePlayerBackOverlay(onPressed: onBackPressed),
    ],
  );
}
