import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/features/movies/widgets/movie_merge_playback_candidates.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/external_player_preference_provider.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 影片详情信息块左侧的操作列：主播放按钮 + 六键分段功能条。
class MovieDetailActionBar extends ConsumerStatefulWidget {
  const MovieDetailActionBar({
    super.key,
    required this.movieNumber,
    required this.mobile,
    required this.movie,
    this.isPlaceholder = false,
  });

  final String movieNumber;
  final bool mobile;
  final MovieDetailDto movie;
  final bool isPlaceholder;

  @override
  ConsumerState<MovieDetailActionBar> createState() =>
      _MovieDetailActionBarState();
}

class _MovieDetailActionBarState extends ConsumerState<MovieDetailActionBar> {
  bool _isOpeningMergePlayback = false;

  Future<void> _openMergePlayback() async {
    if (_isOpeningMergePlayback) return;
    _isOpeningMergePlayback = true;
    try {
      await openMovieMergedPlayback(
        context: context,
        movieNumber: widget.movie.movieNumber,
        movie: widget.movie,
        mobile: widget.mobile,
      );
    } finally {
      _isOpeningMergePlayback = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final iconSize = context.appComponentTokens.iconSizeSm;
    final secondary = context.appTextPalette.secondary;
    final heartColor = context.appColors.subscriptionHeartIcon;
    final movie = widget.movie;
    final placeholder = widget.isPlaceholder;

    final reviewEnabled = ref.watch(reviewFeaturesEnabledProvider);
    final interaction = placeholder
        ? const MovieDetailInteractionState()
        : ref.watch(movieDetailInteractionProvider(widget.movieNumber));
    final derived = interaction.derive(movie);
    final selectedMedia = derived.selectedMedia;

    final externalPreference = placeholder
        ? const AsyncValue<ExternalPlayerSelection>.loading()
        : ref.watch(externalPlayerPreferenceProvider);
    final externalSelection = externalPreference.value;
    final externalAvailable =
        externalPreference.hasValue &&
        externalSelection != null &&
        isExternalPlayerAvailable(externalSelection);
    final canMergePlayback =
        !placeholder &&
        externalPreference.hasValue &&
        hasMovieMergePlaybackCandidate(
          movie,
          supportedExternalLibraryIds: externalAvailable
              ? movie.mergePlaybackCandidates
                    .map((candidate) => candidate.libraryId)
                    .toSet()
              : null,
        );

    final iconDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.fast;
    final resumePosition = selectedMedia == null
        ? null
        : resolvePlaybackResumePosition(
            storedPositionSeconds:
                selectedMedia.progress?.lastPositionSeconds ?? 0,
            durationSeconds: selectedMedia.durationSeconds,
          );
    final isFavorite = movie.playlists.any(
      (playlist) => playlist.kind == PlaylistKind.favorites,
    );
    final isFavoriteUpdating =
        interaction.activeMovieAction == MovieDetailActionType.toggleFavorite;
    final isMoreActionsUpdating =
        interaction.activeMovieAction != null &&
        interaction.activeMovieAction != MovieDetailActionType.toggleFavorite;
    final isSubscriptionUpdating = interaction.isSubscriptionUpdating;
    final isPlayLoading = interaction.isLaunchingPlayback;

    final onPlayTap =
        !placeholder && selectedMedia != null && selectedMedia.hasPlayableUrl
        ? () => launchMovieDetailPlayback(
            context,
            ref,
            movieNumber: widget.movieNumber,
            mobile: widget.mobile,
            movie: movie,
            mediaId: selectedMedia.mediaId,
          )
        : null;
    final onSubscriptionTap =
        placeholder || derived.isActionControlsLocked || isSubscriptionUpdating
        ? null
        : () => toggleMovieDetailSubscription(
            context,
            ref,
            movieNumber: widget.movieNumber,
            isSubscribed: derived.isSubscribed,
          );
    final onFavoriteTap =
        placeholder || derived.isActionControlsLocked || isFavoriteUpdating
        ? null
        : () => toggleMovieDetailFavorite(
            context,
            ref,
            movie: movie,
            isFavorite: isFavorite,
          );
    final onMoreActionsTap =
        placeholder || derived.isActionControlsLocked || isMoreActionsUpdating
        ? null
        : (Offset position) => showAndExecuteMovieDetailActionMenu(
            context,
            ref,
            globalPosition: position,
            movie: movie,
            derived: derived,
            mobile: widget.mobile,
            canMergePlayback: canMergePlayback,
            onMergePlayback: _openMergePlayback,
          );

    VoidCallback inspectorTap(MovieDetailInspectorPane pane) => placeholder
        ? () {}
        : () => openMovieDetailInspector(
            context,
            ref,
            movie: movie,
            selectedMedia: selectedMedia,
            pane: pane,
            mobile: widget.mobile,
          );
    final noMediaThumbnailMessage = placeholder || selectedMedia != null
        ? null
        : _noMediaThumbnailMessage(
            l10n,
            isSubscribed: derived.isSubscribed,
            isBlacklisted: derived.isBlacklisted,
          );

    final keys = <Widget>[
      _ActionKey(
        key: const Key('movie-detail-hero-subscription-icon'),
        tooltip: derived.isSubscribed
            ? l10n.movieWidgetSubscribed
            : l10n.movieWidgetSubscribe,
        onTap: onSubscriptionTap,
        child: _ActionStateSwitcher(
          duration: iconDuration,
          child: isSubscriptionUpdating
              ? AppInlineSpinner(
                  key: const ValueKey<String>(
                    'movie-detail-hero-subscription-loading',
                  ),
                  color: secondary,
                )
              : Icon(
                  key: ValueKey<bool>(derived.isSubscribed),
                  derived.isSubscribed
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: iconSize,
                  color: derived.isSubscribed ? heartColor : secondary,
                ),
        ),
      ),
      _ActionKey(
        tooltip: movie.playlists.isEmpty
            ? l10n.moviePagePlaylistAddAction
            : l10n.moviePagePlaylistManageAction,
        onTap: placeholder
            ? () {}
            : () => openMovieDetailPlaylistPicker(
                context,
                ref,
                movie: movie,
                mobile: widget.mobile,
              ),
        child: Icon(
          Icons.playlist_add_rounded,
          size: iconSize,
          color: secondary,
        ),
      ),
      _ActionKey(
        tooltip: isFavorite
            ? l10n.movieWidgetRemoveFavorite
            : l10n.movieWidgetFavoriteMovie,
        onTap: onFavoriteTap,
        child: _ActionStateSwitcher(
          duration: iconDuration,
          child: isFavoriteUpdating
              ? AppInlineSpinner(
                  key: const ValueKey<String>(
                    'movie-detail-hero-favorite-loading',
                  ),
                  color: secondary,
                )
              : Icon(
                  key: ValueKey<bool>(isFavorite),
                  isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  size: iconSize,
                  color: isFavorite ? heartColor : secondary,
                ),
        ),
      ),
      if (reviewEnabled)
        _ActionKey(
          tooltip: l10n.movieWidgetReview,
          onTap: inspectorTap(MovieDetailInspectorPane.review),
          child: Icon(
            Icons.chat_bubble_outline_rounded,
            size: iconSize,
            color: secondary,
          ),
        ),
      _ActionKey(
        tooltip: noMediaThumbnailMessage ?? l10n.movieWidgetThumbnail,
        onTap: noMediaThumbnailMessage == null
            ? inspectorTap(MovieDetailInspectorPane.thumbnail)
            : () => showToast(noMediaThumbnailMessage, tone: AppToastTone.info),
        child: Icon(
          Icons.photo_library_outlined,
          size: iconSize,
          color: noMediaThumbnailMessage == null
              ? secondary
              : context.appTextPalette.muted,
        ),
      ),
      _ActionKey(
        surfaceKey: const Key('movie-detail-hero-more-actions-button'),
        tooltip: l10n.movieWidgetMoreActions,
        focusRingRadius: context.appRadius.smBorder,
        onTap: onMoreActionsTap == null ? null : () {},
        onTapDown: onMoreActionsTap == null
            ? null
            : (details) => onMoreActionsTap(details.globalPosition),
        child: isMoreActionsUpdating
            ? AppInlineSpinner(color: secondary)
            : Icon(Icons.more_horiz_rounded, size: iconSize, color: secondary),
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onPlayTap != null || isPlayLoading)
          _PlayButton(
            iconDuration: iconDuration,
            onPlayTap: isPlayLoading ? null : onPlayTap,
            isPlayLoading: isPlayLoading,
            playLabel: resumePosition == null ? null : l10n.baseResumeContinue,
          ),
        SizedBox(height: spacing.xs),
        AppSurface(
          borderRadius: context.appRadius.mdBorder,
          role: AppSurfaceRole.control,
          child: Row(
            children: <Widget>[
              for (var index = 0; index < keys.length; index++) ...<Widget>[
                if (index > 0)
                  SizedBox(
                    width: 1,
                    height: iconSize,
                    child: ColoredBox(color: context.appColors.divider),
                  ),
                Expanded(child: keys[index]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.iconDuration,
    required this.onPlayTap,
    required this.isPlayLoading,
    required this.playLabel,
  });

  final Duration iconDuration;
  final VoidCallback? onPlayTap;
  final bool isPlayLoading;
  final String? playLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.appComponentTokens;
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = colorScheme.onPrimary;
    final labelText = playLabel ?? l10n.movieWidgetPlay;

    return Container(
      height: tokens.buttonHeightMd,
      decoration: BoxDecoration(
        color: colorScheme.primary,
        borderRadius: context.appRadius.pillBorder,
      ),
      child: AppInteractiveSurface(
        enabled: onPlayTap != null,
        onTap: onPlayTap,
        child: Center(
          child: _ActionStateSwitcher(
            duration: iconDuration,
            child: isPlayLoading
                ? AppInlineSpinner(
                    key: const ValueKey<String>(
                      'movie-detail-hero-play-loading',
                    ),
                    color: foreground,
                  )
                : Row(
                    key: ValueKey<String>(
                      'movie-detail-hero-play-idle-$labelText',
                    ),
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.play_arrow_rounded,
                        size: tokens.iconSizeSm,
                        color: foreground,
                      ),
                      SizedBox(width: tokens.buttonGapMd),
                      Text(
                        labelText,
                        style: context.appText.bodyMid.copyWith(
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _ActionKey extends StatelessWidget {
  const _ActionKey({
    super.key,
    this.surfaceKey,
    required this.tooltip,
    required this.onTap,
    this.onTapDown,
    this.focusRingRadius,
    required this.child,
  });

  final Key? surfaceKey;
  final String tooltip;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onTapDown;
  final BorderRadius? focusRingRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = SizedBox(
      key: surfaceKey,
      height: context.appComponentTokens.buttonHeightMd,
      child: Center(child: child),
    );
    return Tooltip(
      message: tooltip,
      child: onTap == null && onTapDown == null
          ? content
          : AppInteractiveSurface(
              onTap: onTap,
              onTapDown: onTapDown,
              focusRingRadius: focusRingRadius,
              semanticLabel: onTapDown == null ? tooltip : null,
              child: content,
            ),
    );
  }
}

class _ActionStateSwitcher extends StatelessWidget {
  const _ActionStateSwitcher({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: context.appMotion.standard,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

String _noMediaThumbnailMessage(
  AppLocalizations l10n, {
  required bool isSubscribed,
  required bool isBlacklisted,
}) {
  if (isBlacklisted) return l10n.movieWidgetThumbnailNoMediaBlacklisted;
  if (isSubscribed) return l10n.movieWidgetThumbnailNoMediaSubscribed;
  return l10n.movieWidgetThumbnailNoMedia;
}
