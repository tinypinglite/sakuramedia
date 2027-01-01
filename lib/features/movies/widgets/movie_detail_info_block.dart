import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_bar.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_menu.dart';
import 'package:sakuramedia/features/movies/widgets/movie_rating_inline_panel.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';

/// 影片详情照片下方的标题操作信息块：标题全宽在上，下方宽屏左右双列、窄屏上下堆叠。
class MovieDetailInfoBlock extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final reviewEnabled = ref.watch(reviewFeaturesEnabledProvider);
    final statsFields = statsEnabled
        ? ref.watch(pluginBindingsProvider).value?.statsFields
        : null;
    final interaction = isPlaceholder
        ? const MovieDetailInteractionState()
        : ref.watch(movieDetailInteractionProvider(movieNumber));
    final derived = interaction.derive(movie);
    final selectedMedia = derived.selectedMedia;

    final metaItems = _resolveMetaItems(
      context,
      movie,
      statsFields,
      showStats: statsEnabled,
      showReview: reviewEnabled,
      mobile: mobile,
      movieNumber: movieNumber,
      interactive: !isPlaceholder,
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

    final actionsWidget = MovieDetailActionBar(
      movieNumber: movieNumber,
      mobile: mobile,
      movie: movie,
      isPlaceholder: isPlaceholder,
    );
    final infoColumn = hasInfo
        ? _MovieDetailMetaColumn(
            movieNumber: movieNumber,
            isPlaceholder: isPlaceholder,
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
            constraints.maxWidth >= wideBreakpoint;
        return Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.sm, spacing.md, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow.isNotEmpty) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: SelectionArea(
                        child: Text(
                          eyebrow,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.captionMid,
                        ),
                      ),
                    ),
                    if (!isPlaceholder) ...[
                      SizedBox(width: spacing.xs),
                      MovieNumberCopyButton(movieNumber: eyebrow),
                    ],
                  ],
                ),
                if (title.isNotEmpty) SizedBox(height: spacing.xs),
              ],
              if (title.isNotEmpty)
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.title,
                ),
              if (!isPlaceholder && derived.isBlacklisted) ...[
                if (title.isNotEmpty || eyebrow.isNotEmpty)
                  SizedBox(height: spacing.sm),
                _BlacklistedMovieNotice(
                  isWide: isWide,
                  isLoading:
                      interaction.activeMovieAction ==
                      MovieDetailActionType.toggleBlacklist,
                  isDisabled: derived.isActionControlsLocked,
                  onUnblacklist: () => unblacklistMovieFromDetail(
                    context,
                    ref,
                    movieNumber: movieNumber,
                  ),
                ),
              ],
              SizedBox(height: isWide ? spacing.md : spacing.xs),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(width: actionsColumnWidth, child: actionsWidget),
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
}

class _MovieDetailMetaColumn extends StatelessWidget {
  const _MovieDetailMetaColumn({
    required this.movieNumber,
    required this.isPlaceholder,
    required this.metaItems,
    required this.fileSizeLabel,
    required this.watchLabel,
    required this.watchTooltip,
  });

  final String movieNumber;
  final bool isPlaceholder;
  final List<_MetaItem> metaItems;
  final String? fileSizeLabel;
  final String? watchLabel;
  final String? watchTooltip;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (metaItems.isNotEmpty)
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var index = 0; index < metaItems.length; index++) ...[
                if (index > 0) Text('·', style: context.appText.captionMuted),
                _buildMetaItemWidget(
                  context,
                  metaItems[index],
                  tokens,
                  spacing,
                ),
              ],
            ],
          ),
        if (!isPlaceholder) ...[
          SizedBox(height: spacing.sm),
          MovieRatingInlinePanel(movieNumber: movieNumber),
        ],
        if (fileSizeLabel != null) ...[
          SizedBox(height: spacing.xs),
          Text(
            fileSizeLabel!,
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
                      watchLabel!,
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
}

typedef _MetaItem = ({
  IconData? icon,
  Color? iconColor,
  String text,
  Key? key,
  VoidCallback? onTap,
});

_MetaItem _metaItem(
  String text, {
  IconData? icon,
  Color? iconColor,
  Key? key,
  VoidCallback? onTap,
}) => (icon: icon, iconColor: iconColor, text: text, key: key, onTap: onTap);

Widget _buildMetaItemWidget(
  BuildContext context,
  _MetaItem item,
  AppComponentTokens tokens,
  AppSpacing spacing,
) {
  final textColor = item.onTap == null
      ? null
      : Theme.of(context).colorScheme.primary;
  final style = textColor == null
      ? context.appText.caption
      : context.appText.caption.copyWith(color: textColor);
  final Widget labelWidget = item.icon == null
      ? Text(item.text, style: style)
      : Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              item.icon,
              size: tokens.iconSizeXs,
              color: item.iconColor ?? context.appTextPalette.secondary,
            ),
            SizedBox(width: spacing.xs),
            Text(item.text, style: style),
          ],
        );
  final onTap = item.onTap;
  if (onTap == null) {
    return labelWidget;
  }
  return AppInteractiveSurface(
    key: item.key,
    onTap: onTap,
    focusRingRadius: context.appRadius.xsBorder,
    child: labelWidget,
  );
}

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
  final title = movie.title.trim();
  return title.isEmpty || title == number ? '' : title;
}

List<_MetaItem> _resolveMetaItems(
  BuildContext context,
  MovieDetailDto movie,
  List<PluginStatsFieldDto>? statsFields, {
  required bool showStats,
  required bool showReview,
  required bool mobile,
  required String movieNumber,
  required bool interactive,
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
              return _metaItem('$label $formatted$unit');
            })
      : const <_MetaItem>[];

  return <_MetaItem>[
    ...interactionItems,
    if (showStats && movie.heat > 0)
      _metaItem(
        formatAppCompactCount(movie.heat),
        icon: Icons.local_fire_department_rounded,
        iconColor: colors.movieDetailHeatIcon,
      ),
    if (movie.releaseDate != null)
      _metaItem(l10n.moviePageMetaReleased(formatAppDate(movie.releaseDate!))),
    if (movie.durationMinutes > 0)
      _metaItem(
        l10n.moviePageMetaDuration(movie.durationMinutes),
        icon: Icons.schedule_outlined,
        iconColor: colors.movieDetailDurationIcon,
      ),
    if (movie.makerName.trim().isNotEmpty)
      _metaItem(
        l10n.moviePageMetaStudio(movie.makerName.trim()),
        key: const Key('movie-detail-meta-maker'),
        onTap: interactive
            ? () => context.push(
                AppPaths.movieMaker(
                  makerName: movie.makerName.trim(),
                  mobile: mobile,
                ),
                extra: mobile ? null : AppPaths.movieDetail(movieNumber),
              )
            : null,
      ),
    if (movie.directorName.trim().isNotEmpty)
      _metaItem(
        l10n.moviePageMetaDirector(movie.directorName.trim()),
        key: const Key('movie-detail-meta-director'),
        onTap: interactive
            ? () => context.push(
                AppPaths.movieDirector(
                  directorName: movie.directorName.trim(),
                  mobile: mobile,
                ),
                extra: mobile ? null : AppPaths.movieDetail(movieNumber),
              )
            : null,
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

class _BlacklistedMovieNotice extends StatelessWidget {
  const _BlacklistedMovieNotice({
    required this.isWide,
    required this.isLoading,
    required this.isDisabled,
    required this.onUnblacklist,
  });

  final bool isWide;
  final bool isLoading;
  final bool isDisabled;
  final VoidCallback onUnblacklist;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final componentTokens = context.appComponentTokens;
    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.moviePageBlacklistedNoticeTitle,
          style: context.appText.bodyBold,
        ),
        SizedBox(height: spacing.xs),
        Text(
          l10n.moviePageBlacklistedNoticeDescription,
          style: context.appText.caption,
        ),
      ],
    );
    final actionButton = AppButton(
      key: const Key('movie-detail-unblacklist-button'),
      label: l10n.moviePageUnblacklistAction,
      icon: const Icon(Icons.undo_rounded),
      size: AppButtonSize.small,
      variant: AppButtonVariant.tonal,
      isLoading: isLoading,
      onPressed: (isDisabled || isLoading) ? null : onUnblacklist,
    );
    return DecoratedBox(
      key: const Key('movie-detail-blacklisted-notice'),
      decoration: BoxDecoration(
        color: colors.errorSurface,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(
          color: colors.errorAccentForeground.withValues(alpha: 0.28),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          crossAxisAlignment: isWide
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.block_rounded,
              size: componentTokens.iconSizeMd,
              color: context.appTextPalette.error,
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: isWide
                  ? textBlock
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        textBlock,
                        SizedBox(height: spacing.sm),
                        actionButton,
                      ],
                    ),
            ),
            if (isWide) ...[SizedBox(width: spacing.sm), actionButton],
          ],
        ),
      ),
    );
  }
}
