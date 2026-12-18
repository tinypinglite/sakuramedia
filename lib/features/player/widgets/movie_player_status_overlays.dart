import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_back_overlay.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_interleave_coordinator.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_playback_info.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/media/video/video_loading_indicator.dart';

/// 播放器表面之上的状态浮层栈：首帧加载遮罩、播放失败浮层、返回按钮与交错异常横幅。
class MoviePlayerStatusOverlayLayer extends StatelessWidget {
  const MoviePlayerStatusOverlayLayer({
    super.key,
    required this.isSurfaceReadyListenable,
    required this.hasPlaybackError,
    required this.interleave,
    required this.overlaysOpen,
    required this.compactControls,
    required this.backgroundColor,
    required this.onRetryPlayback,
    required this.onReloadInterleaveMode,
    required this.child,
    this.onBackPressed,
  });

  final ValueListenable<bool> isSurfaceReadyListenable;
  final bool hasPlaybackError;
  final MoviePlayerInterleaveCoordinator interleave;
  final bool overlaysOpen;
  final bool compactControls;
  final Color backgroundColor;
  final VoidCallback onRetryPlayback;
  final ValueChanged<MoviePlayerInterleaveMode> onReloadInterleaveMode;
  final VoidCallback? onBackPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final interleaveMode = interleave.mode;
    final hasNoAudioTrack = interleave.hasConfirmedNoAudioTrack;
    final showInterleaveBanner = interleave.shouldShowBanner(
      hasPlaybackError: hasPlaybackError,
      overlaysOpen: overlaysOpen,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: isSurfaceReadyListenable,
      child: child,
      builder: (context, isReady, stage) => Stack(
        fit: StackFit.expand,
        children: [
          stage!,
          if (!isReady)
            Positioned.fill(
              child: ColoredBox(
                key: const Key('movie-player-surface-ready-mask'),
                color: backgroundColor,
                child: Center(
                  child: VideoLoadingIndicator(
                    label: AppLocalizations.of(
                      context,
                    ).widgetMoviePlayerLoading,
                  ),
                ),
              ),
            ),
          if (hasPlaybackError)
            MoviePlayerPlaybackErrorOverlay(
              onRetry: onRetryPlayback,
              interleaveAbnormal: interleave.signal != null,
              interleaveMode: interleaveMode,
              onRetrySplitAudio:
                  interleave.signal != null &&
                      interleaveMode == MoviePlayerInterleaveMode.normal &&
                      !hasNoAudioTrack
                  ? () => onReloadInterleaveMode(
                      MoviePlayerInterleaveMode.splitAudio,
                    )
                  : null,
              onRetryWithoutAudio:
                  interleaveMode == MoviePlayerInterleaveMode.splitAudio
                  ? () => onReloadInterleaveMode(
                      MoviePlayerInterleaveMode.audioDisabled,
                    )
                  : null,
              onRetryNormal: interleaveMode != MoviePlayerInterleaveMode.normal
                  ? () =>
                        onReloadInterleaveMode(MoviePlayerInterleaveMode.normal)
                  : null,
            ),
          if ((!isReady || hasPlaybackError) && onBackPressed != null)
            MoviePlayerBackOverlay(onPressed: onBackPressed!),
          if (showInterleaveBanner)
            Positioned(
              top:
                  MediaQuery.of(context).padding.top +
                  context.appOverlayTokens.playerControlBarTopInset +
                  56 +
                  context.appSpacing.sm,
              left: context.appSpacing.md,
              right: context.appSpacing.md,
              child: SafeArea(
                top: false,
                bottom: false,
                child: MoviePlayerInterleaveBanner(
                  interleaveMode: interleaveMode,
                  splitAudioFailed: interleave.splitAudioFailed,
                  compact: compactControls,
                  onTrySplitAudio:
                      interleaveMode == MoviePlayerInterleaveMode.normal &&
                          !hasNoAudioTrack
                      ? () => onReloadInterleaveMode(
                          MoviePlayerInterleaveMode.splitAudio,
                        )
                      : null,
                  onTryWithoutAudio:
                      interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
                          interleave.splitAudioFailed
                      ? () => onReloadInterleaveMode(
                          MoviePlayerInterleaveMode.audioDisabled,
                        )
                      : null,
                  onRestoreNormal:
                      interleaveMode != MoviePlayerInterleaveMode.normal
                      ? () => onReloadInterleaveMode(
                          MoviePlayerInterleaveMode.normal,
                        )
                      : null,
                  onDismiss: interleave.dismissBanner,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MoviePlayerInterleaveBanner extends StatelessWidget {
  const MoviePlayerInterleaveBanner({
    super.key,
    required this.interleaveMode,
    required this.onDismiss,
    this.splitAudioFailed = false,
    this.compact = false,
    this.onTrySplitAudio,
    this.onTryWithoutAudio,
    this.onRestoreNormal,
  });

  final MoviePlayerInterleaveMode interleaveMode;
  final bool splitAudioFailed;
  final bool compact;
  final VoidCallback onDismiss;
  final VoidCallback? onTrySplitAudio;
  final VoidCallback? onTryWithoutAudio;
  final VoidCallback? onRestoreNormal;

  bool get _isNeutralStatus =>
      interleaveMode == MoviePlayerInterleaveMode.audioDisabled ||
      (interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
          !splitAudioFailed);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final colorScheme = Theme.of(context).colorScheme;
    final isNeutral = _isNeutralStatus;
    final foregroundColor = isNeutral
        ? context.appTextPalette.onMedia
        : colorScheme.onErrorContainer;
    final backgroundColor = isNeutral
        ? colors.mediaOverlayStrong
        : colorScheme.errorContainer;
    final message = switch (interleaveMode) {
      MoviePlayerInterleaveMode.normal =>
        l10n.widgetMoviePlayerInterleaveWarning,
      MoviePlayerInterleaveMode.splitAudio =>
        splitAudioFailed
            ? l10n.widgetMoviePlayerInterleaveSplitFailedBanner
            : l10n.widgetMoviePlayerInterleaveSplitActiveBanner,
      MoviePlayerInterleaveMode.audioDisabled =>
        l10n.widgetMoviePlayerInterleaveAudioDisabledBanner,
    };
    final icon = switch (interleaveMode) {
      MoviePlayerInterleaveMode.normal => Icons.warning_amber_rounded,
      MoviePlayerInterleaveMode.splitAudio =>
        splitAudioFailed
            ? Icons.warning_amber_rounded
            : Icons.graphic_eq_rounded,
      MoviePlayerInterleaveMode.audioDisabled => Icons.volume_off_rounded,
    };
    final actionButton = _buildActionButton(l10n);
    final closeButton = IconButton(
      key: const Key('movie-player-interleave-dismiss'),
      tooltip: l10n.widgetMoviePlayerInterleaveDismiss,
      onPressed: onDismiss,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      icon: Icon(
        Icons.close,
        size: context.appComponentTokens.iconSizeXs,
        color: foregroundColor,
      ),
    );
    final text = Text(
      message,
      style: context.appText.body.copyWith(color: foregroundColor),
    );

    return Container(
      key: const Key('movie-player-interleave-warning'),
      padding: EdgeInsets.only(
        left: spacing.md,
        top: spacing.sm,
        bottom: spacing.sm,
        right: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: context.appRadius.mdBorder,
        border: isNeutral ? Border.all(color: colors.mediaOverlayBorder) : null,
      ),
      child: compact && actionButton != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      icon,
                      size: context.appComponentTokens.iconSizeSm,
                      color: foregroundColor,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(child: text),
                    closeButton,
                  ],
                ),
                SizedBox(height: spacing.xs),
                Align(alignment: Alignment.centerRight, child: actionButton),
              ],
            )
          : Row(
              children: [
                Icon(
                  icon,
                  size: context.appComponentTokens.iconSizeSm,
                  color: foregroundColor,
                ),
                SizedBox(width: spacing.sm),
                Expanded(child: text),
                if (actionButton != null) ...[
                  SizedBox(width: spacing.sm),
                  actionButton,
                ],
                SizedBox(width: spacing.xs),
                closeButton,
              ],
            ),
    );
  }

  Widget? _buildActionButton(AppLocalizations l10n) {
    return switch (interleaveMode) {
      MoviePlayerInterleaveMode.normal =>
        onTrySplitAudio == null
            ? null
            : AppButton(
                key: const Key('movie-player-interleave-try-split'),
                label: l10n.widgetMoviePlayerInterleaveTrySplit,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onTrySplitAudio,
              ),
      MoviePlayerInterleaveMode.splitAudio when splitAudioFailed =>
        onTryWithoutAudio == null
            ? null
            : AppButton(
                key: const Key('movie-player-interleave-try-no-audio'),
                label: l10n.widgetMoviePlayerInterleaveTryNoAudio,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onTryWithoutAudio,
              ),
      MoviePlayerInterleaveMode.splitAudio =>
        onRestoreNormal == null
            ? null
            : AppButton(
                label: l10n.widgetMoviePlayerInterleaveRestoreNormal,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onRestoreNormal,
              ),
      MoviePlayerInterleaveMode.audioDisabled =>
        onRestoreNormal == null
            ? null
            : AppButton(
                label: l10n.widgetMoviePlayerInterleaveRestoreAudio,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.tonal,
                onPressed: onRestoreNormal,
              ),
    };
  }
}

class MoviePlayerPlaybackErrorOverlay extends StatelessWidget {
  const MoviePlayerPlaybackErrorOverlay({
    super.key,
    required this.onRetry,
    this.interleaveAbnormal = false,
    this.interleaveMode = MoviePlayerInterleaveMode.normal,
    this.onRetrySplitAudio,
    this.onRetryWithoutAudio,
    this.onRetryNormal,
  });

  final VoidCallback onRetry;
  final bool interleaveAbnormal;
  final MoviePlayerInterleaveMode interleaveMode;
  final VoidCallback? onRetrySplitAudio;
  final VoidCallback? onRetryWithoutAudio;
  final VoidCallback? onRetryNormal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final extraButtons = <Widget>[
      if (interleaveMode == MoviePlayerInterleaveMode.normal &&
          interleaveAbnormal &&
          onRetrySplitAudio != null)
        AppButton(
          key: const Key('movie-player-playback-error-try-split'),
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveTrySplit,
          onPressed: onRetrySplitAudio,
        ),
      if (interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
          onRetryWithoutAudio != null)
        AppButton(
          key: const Key('movie-player-playback-error-try-no-audio'),
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveTryNoAudio,
          onPressed: onRetryWithoutAudio,
        ),
      if (interleaveMode == MoviePlayerInterleaveMode.splitAudio &&
          onRetryNormal != null)
        AppButton(
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveRestoreNormal,
          onPressed: onRetryNormal,
        ),
      if (interleaveMode == MoviePlayerInterleaveMode.audioDisabled &&
          onRetryNormal != null)
        AppButton(
          key: const Key('movie-player-playback-error-restore-audio'),
          variant: AppButtonVariant.tonal,
          label: l10n.widgetMoviePlayerInterleaveRestoreAudio,
          onPressed: onRetryNormal,
        ),
    ];
    final message = switch (interleaveMode) {
      MoviePlayerInterleaveMode.audioDisabled =>
        l10n.widgetMoviePlayerInterleaveAudioDisabledErrorHint,
      MoviePlayerInterleaveMode.splitAudio =>
        l10n.widgetMoviePlayerInterleaveSplitFailedErrorHint,
      MoviePlayerInterleaveMode.normal =>
        interleaveAbnormal
            ? l10n.widgetMoviePlayerInterleaveErrorHint
            : kIsWeb
            ? l10n.widgetMoviePlayerWebPlaybackUnavailable
            : l10n.widgetMoviePlayerPlaybackUnavailable,
    };

    return ColoredBox(
      key: const Key('movie-player-playback-error-overlay'),
      color: context.appColors.movieDetailHeroBackgroundStart,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(context.appSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: context.appComponentTokens.iconSizeLg,
                color: context.appTextPalette.onMedia,
              ),
              SizedBox(height: context.appSpacing.md),
              Text(
                l10n.widgetMoviePlayerPlaybackFailed,
                textAlign: TextAlign.center,
                style: context.appText.title.copyWith(
                  color: context.appTextPalette.onMedia,
                ),
              ),
              SizedBox(height: context.appSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: context.appText.body.copyWith(
                  color: context.appTextPalette.onMedia,
                ),
              ),
              SizedBox(height: context.appSpacing.lg),
              Wrap(
                spacing: context.appSpacing.sm,
                runSpacing: context.appSpacing.sm,
                alignment: WrapAlignment.center,
                children: [
                  AppButton(
                    variant: AppButtonVariant.primary,
                    label: l10n.commonRetry,
                    onPressed: onRetry,
                  ),
                  ...extraButtons,
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
