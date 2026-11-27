import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_merge_playback_candidates.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/rating/movie_rating_inline_panel.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/external_player_preference_provider.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/plugins/data/dto/plugin_binding_dto.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_bindings_provider.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugin_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 影片详情照片下方的标题操作信息块：直连详情交互与能力 Provider，
/// 标题全宽在上，下方宽屏左右双列（左操作列 / 右信息列）、窄屏上下堆叠。
class MovieDetailInfoBlock extends ConsumerStatefulWidget {
  const MovieDetailInfoBlock({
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

  /// 宽窄屏分界：以下走上下堆叠，以上走左右双列。
  static const double wideBreakpoint = 600;

  /// 左操作列固定宽：六个键一行，每键 6×46 + 5×4 = 296。
  static const double actionsColumnWidth = 296;

  @override
  ConsumerState<MovieDetailInfoBlock> createState() =>
      _MovieDetailInfoBlockState();
}

class _MovieDetailInfoBlockState extends ConsumerState<MovieDetailInfoBlock> {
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
    final movie = widget.movie;
    final placeholder = widget.isPlaceholder;

    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final reviewEnabled = ref.watch(reviewFeaturesEnabledProvider);
    final statsFields = statsEnabled
        ? ref.watch(pluginBindingsProvider).value?.statsFields
        : null;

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

    final metaItems = _resolveMetaItems(
      context,
      movie,
      statsFields,
      showStats: statsEnabled,
      showReview: reviewEnabled,
    );
    final fileSizeLabel =
        selectedMedia != null && selectedMedia.fileSizeBytes > 0
        ? formatFileSize(selectedMedia.fileSizeBytes)
        : null;
    final progress = _latestProgress(movie);
    final watchLabel = progress == null
        ? null
        : l10n.moviePageWatchLabel(
            formatMediaTimecode(progress.lastPositionSeconds),
          );
    final watchedAt = progress?.lastWatchedAt?.toLocal();
    final watchTooltip = watchedAt == null || watchLabel == null
        ? watchLabel
        : l10n.moviePageWatchLabelWithDate(
            watchLabel,
            formatAppDateTime(watchedAt),
          );
    final hasInfo =
        metaItems.isNotEmpty || fileSizeLabel != null || watchLabel != null;

    final actionsWidget = _buildActionsColumn(
      context,
      l10n: l10n,
      interaction: interaction,
      derived: derived,
      reviewEnabled: reviewEnabled,
      canMergePlayback: canMergePlayback,
    );
    final infoColumn = hasInfo
        ? _buildInfoColumn(
            context,
            metaItems: metaItems,
            fileSizeLabel: fileSizeLabel,
            watchLabel: watchLabel,
            watchTooltip: watchTooltip,
          )
        : const SizedBox.shrink();

    final eyebrow = movie.movieNumber.trim();
    final title = _resolveOverlayTitle(movie);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide =
            !constraints.maxWidth.isFinite ||
            constraints.maxWidth >= MovieDetailInfoBlock.wideBreakpoint;
        return Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.sm, spacing.md, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow.isNotEmpty) ...[
                Text(
                  eyebrow,
                  key: const Key('movie-detail-hero-overlay-eyebrow'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMid,
                ),
                if (title.isNotEmpty) SizedBox(height: spacing.xs),
              ],
              if (title.isNotEmpty)
                Text(
                  title,
                  key: const Key('movie-detail-hero-overlay-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.title,
                ),
              SizedBox(height: isWide ? spacing.md : spacing.xs),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: MovieDetailInfoBlock.actionsColumnWidth,
                      child: actionsWidget,
                    ),
                    if (hasInfo) ...[
                      SizedBox(width: spacing.md),
                      Expanded(child: infoColumn),
                    ],
                  ],
                )
              else
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasInfo) ...[infoColumn, SizedBox(height: spacing.sm)],
                    actionsWidget,
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoColumn(
    BuildContext context, {
    required List<_MetaItem> metaItems,
    required String? fileSizeLabel,
    required String? watchLabel,
    required String? watchTooltip,
  }) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (metaItems.isNotEmpty)
          Wrap(
            key: const Key('movie-detail-hero-overlay-meta'),
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var index = 0; index < metaItems.length; index++) ...[
                if (index > 0) Text('·', style: context.appText.captionMuted),
                _buildMetaSegment(context, metaItems[index]),
              ],
            ],
          ),
        if (!widget.isPlaceholder) ...[
          SizedBox(height: spacing.sm),
          MovieRatingInlinePanel(movieNumber: widget.movieNumber),
        ],
        if (fileSizeLabel != null) ...[
          SizedBox(height: spacing.xs),
          Text(
            fileSizeLabel,
            key: const Key('movie-detail-hero-overlay-size'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.caption,
          ),
        ],
        if (watchLabel != null) ...[
          SizedBox(height: spacing.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: watchTooltip ?? watchLabel,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: tokens.iconSizeXs,
                    color: context.appTextPalette.secondary,
                  ),
                  SizedBox(width: spacing.xs),
                  Flexible(
                    child: Text(
                      watchLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.caption,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMetaSegment(BuildContext context, _MetaItem item) {
    final content = item.icon == null
        ? Text(item.text, style: context.appText.caption)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.icon,
                size: context.appComponentTokens.iconSizeXs,
                color: item.iconColor ?? context.appTextPalette.secondary,
              ),
              SizedBox(width: context.appSpacing.xs),
              Text(item.text, style: context.appText.caption),
            ],
          );
    return KeyedSubtree(key: item.key, child: content);
  }

  Widget _buildActionsColumn(
    BuildContext context, {
    required AppLocalizations l10n,
    required MovieDetailInteractionState interaction,
    required MovieDetailDerived derived,
    required bool reviewEnabled,
    required bool canMergePlayback,
  }) {
    final spacing = context.appSpacing;
    final iconSize = context.appComponentTokens.iconSizeSm;
    final secondary = context.appTextPalette.secondary;
    final heartColor = context.appColors.subscriptionHeartIcon;
    final movie = widget.movie;
    final placeholder = widget.isPlaceholder;
    final selectedMedia = derived.selectedMedia;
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
        placeholder ||
            derived.isActionControlsLocked ||
            derived.isBlacklisted ||
            isSubscriptionUpdating
        ? null
        : () => unawaited(
            toggleMovieDetailSubscription(
              context,
              ref,
              movieNumber: widget.movieNumber,
              isSubscribed: derived.isSubscribed,
            ),
          );
    final onFavoriteTap =
        placeholder || derived.isActionControlsLocked || isFavoriteUpdating
        ? null
        : () => unawaited(
            toggleMovieDetailFavorite(
              context,
              ref,
              movie: movie,
              isFavorite: isFavorite,
            ),
          );
    final onMoreActionsTap = placeholder || derived.isActionControlsLocked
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
        : () => unawaited(
            openMovieDetailInspector(
              context,
              ref,
              movie: movie,
              selectedMedia: selectedMedia,
              pane: pane,
              mobile: widget.mobile,
            ),
          );

    final keys = <Widget>[
      _InfoActionKey(
        key: const Key('movie-detail-hero-subscription-icon'),
        tooltip: derived.isSubscribed
            ? l10n.movieWidgetSubscribed
            : l10n.movieWidgetSubscribe,
        onTap: onSubscriptionTap,
        child: _InfoActionStateSwitcher(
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
      _InfoActionKey(
        key: const Key('movie-detail-playlist-trigger'),
        tooltip: movie.playlists.isEmpty
            ? l10n.moviePagePlaylistAddAction
            : l10n.moviePagePlaylistManageAction,
        onTap: placeholder
            ? () {}
            : () => unawaited(
                openMovieDetailPlaylistPicker(
                  context,
                  ref,
                  movie: movie,
                  mobile: widget.mobile,
                ),
              ),
        child: Icon(
          Icons.playlist_add_rounded,
          size: iconSize,
          color: secondary,
        ),
      ),
      _InfoActionKey(
        key: const Key('movie-detail-hero-favorite-icon'),
        tooltip: isFavorite
            ? l10n.movieWidgetRemoveFavorite
            : l10n.movieWidgetFavoriteMovie,
        onTap: onFavoriteTap,
        child: _InfoActionStateSwitcher(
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
        _InfoActionKey(
          key: const Key('movie-detail-hero-review-icon'),
          tooltip: l10n.movieWidgetReview,
          onTap: inspectorTap(MovieDetailInspectorPane.review),
          child: Icon(
            Icons.chat_bubble_outline_rounded,
            size: iconSize,
            color: secondary,
          ),
        ),
      _InfoActionKey(
        key: const Key('movie-detail-hero-thumbnail-icon'),
        tooltip: l10n.movieWidgetThumbnail,
        onTap: inspectorTap(MovieDetailInspectorPane.thumbnail),
        child: Icon(
          Icons.photo_library_outlined,
          size: iconSize,
          color: secondary,
        ),
      ),
      _InfoMoreKey(isUpdating: isMoreActionsUpdating, onTap: onMoreActionsTap),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onPlayTap != null || isPlayLoading)
          _InfoPlayButton(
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

typedef _MetaItem = ({Key? key, IconData? icon, Color? iconColor, String text});

MovieMediaProgressDto? _latestProgress(MovieDetailDto movie) {
  MovieMediaProgressDto? latest;
  for (final media in movie.mediaItems) {
    final progress = media.progress;
    if (progress == null) continue;
    if (latest == null ||
        (progress.lastWatchedAt != null &&
            (latest.lastWatchedAt == null ||
                progress.lastWatchedAt!.isAfter(latest.lastWatchedAt!)))) {
      latest = progress;
    }
  }
  return latest;
}

String _resolveOverlayTitle(MovieDetailDto movie) {
  final number = movie.movieNumber.trim();
  final title = movie.preferredTitle.trim();
  return title.isEmpty || title == number ? '' : title;
}

List<_MetaItem> _resolveMetaItems(
  BuildContext context,
  MovieDetailDto movie,
  List<PluginStatsFieldDto>? statsFields, {
  required bool showStats,
  required bool showReview,
}) {
  final colors = context.appColors;
  final l10n = AppLocalizations.of(context);
  final fields = <String, PluginStatsFieldDto>{
    for (final field in statsFields ?? const <PluginStatsFieldDto>[])
      if (field.key.isNotEmpty) field.key: field,
  };
  final interactionItems = showStats
      ? _orderedInteractionEntries(movie.interactionStats, fields)
            .where((entry) => showReview || entry.key != 'comment_count')
            .map<_MetaItem>((entry) {
              final field = fields[entry.key];
              final label = (field?.label.isNotEmpty ?? false)
                  ? field!.label
                  : _fallbackInteractionLabel(entry.key, l10n);
              final value = entry.value;
              final isFloat =
                  field?.valueType == 'float' ||
                  (field == null && value is double);
              final formatted = isFloat
                  ? value.toDouble().toStringAsFixed(1)
                  : formatAppCompactCount(value.round());
              final unit = field?.unit?.trim() ?? '';
              return (
                key: Key('movie-detail-meta-stat-${entry.key}'),
                icon: null,
                iconColor: null,
                text: '$label $formatted$unit',
              );
            })
      : const <_MetaItem>[];

  return <_MetaItem>[
    ...interactionItems,
    if (showStats && movie.heat > 0)
      (
        key: const Key('movie-detail-meta-heat'),
        icon: Icons.local_fire_department_rounded,
        iconColor: colors.movieDetailHeatIcon,
        text: formatAppCompactCount(movie.heat),
      ),
    if (movie.releaseDate != null)
      (
        key: null,
        icon: null,
        iconColor: null,
        text: l10n.moviePageMetaReleased(formatAppDate(movie.releaseDate!)),
      ),
    if (movie.durationMinutes > 0)
      (
        key: null,
        icon: Icons.schedule_outlined,
        iconColor: colors.movieDetailDurationIcon,
        text: l10n.moviePageMetaDuration(movie.durationMinutes),
      ),
    if (movie.makerName.trim().isNotEmpty)
      (
        key: null,
        icon: null,
        iconColor: null,
        text: l10n.moviePageMetaStudio(movie.makerName.trim()),
      ),
    if (movie.directorName.trim().isNotEmpty)
      (
        key: null,
        icon: null,
        iconColor: null,
        text: l10n.moviePageMetaDirector(movie.directorName.trim()),
      ),
  ];
}

List<MapEntry<String, num>> _orderedInteractionEntries(
  Map<String, num>? stats,
  Map<String, PluginStatsFieldDto> fields,
) {
  if (stats == null || stats.isEmpty) return const <MapEntry<String, num>>[];
  final entries = <MapEntry<String, num>>[];
  final seen = <String>{};
  for (final field in fields.values) {
    final value = stats[field.key];
    if (value != null && value > 0) {
      entries.add(MapEntry<String, num>(field.key, value));
      seen.add(field.key);
    }
  }
  for (final entry in stats.entries) {
    if (entry.value > 0 && seen.add(entry.key)) {
      entries.add(entry);
    }
  }
  return entries;
}

String _fallbackInteractionLabel(String key, AppLocalizations l10n) =>
    switch (key) {
      'score' => l10n.sharedInteractionScore,
      'score_number' => l10n.sharedInteractionScoreNumber,
      'watched_count' => l10n.sharedInteractionWatchedCount,
      'want_watch_count' => l10n.sharedInteractionWantWatchCount,
      'comment_count' => l10n.sharedInteractionCommentCount,
      _ => key,
    };

class _InfoPlayButton extends StatelessWidget {
  const _InfoPlayButton({
    required this.onPlayTap,
    required this.isPlayLoading,
    required this.playLabel,
  });

  final VoidCallback? onPlayTap;
  final bool isPlayLoading;
  final String? playLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = colorScheme.onPrimary;
    final labelText = playLabel ?? AppLocalizations.of(context).movieWidgetPlay;
    final iconDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.fast;

    return Container(
      height: tokens.buttonHeightMd,
      decoration: BoxDecoration(
        color: colorScheme.primary,
        borderRadius: context.appRadius.pillBorder,
      ),
      child: AppInteractiveSurface(
        enabled: onPlayTap != null,
        key: const Key('movie-detail-hero-play-button'),
        onTap: onPlayTap,
        child: Center(
          child: _InfoActionStateSwitcher(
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

class _InfoActionKey extends StatelessWidget {
  const _InfoActionKey({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: AppInteractiveSurface(
        enabled: onTap != null,
        onTap: onTap,
        semanticLabel: tooltip,
        child: SizedBox(
          height: context.appComponentTokens.buttonHeightMd,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _InfoMoreKey extends StatelessWidget {
  const _InfoMoreKey({required this.isUpdating, required this.onTap});

  final bool isUpdating;
  final Future<void> Function(Offset globalPosition)? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    final button = SizedBox(
      key: const Key('movie-detail-hero-more-actions-button'),
      height: tokens.buttonHeightMd,
      child: Center(
        child: isUpdating
            ? AppInlineSpinner(
                key: const Key('movie-detail-hero-more-actions-loading'),
                color: context.appTextPalette.secondary,
              )
            : Icon(
                Icons.more_horiz_rounded,
                size: tokens.iconSizeSm,
                color: context.appTextPalette.secondary,
              ),
      ),
    );
    final tooltip = AppLocalizations.of(context).movieWidgetMoreActions;
    if (onTap == null || isUpdating) {
      return Tooltip(message: tooltip, child: button);
    }
    return Tooltip(
      message: tooltip,
      child: AppInteractiveSurface(
        onTap: () {},
        onTapDown: (details) => onTap!(details.globalPosition),
        focusRingRadius: context.appRadius.smBorder,
        child: button,
      ),
    );
  }
}

class _InfoActionStateSwitcher extends StatelessWidget {
  const _InfoActionStateSwitcher({required this.duration, required this.child});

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
