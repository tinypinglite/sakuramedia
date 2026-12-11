import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_manual_scrape_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_bordered_clip.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

enum MovieManualScrapeDiffStatus { missing, changed, same }

String manualScrapeFieldLabel(
  MovieManualScrapeField field,
  AppLocalizations l10n,
) {
  return switch (field) {
    MovieManualScrapeField.title => l10n.movieManualScrapeFieldTitle,
    MovieManualScrapeField.summary => l10n.movieManualScrapeFieldSummary,
    MovieManualScrapeField.coverImage => l10n.movieManualScrapeFieldCoverImage,
    MovieManualScrapeField.plotImages => l10n.movieManualScrapeFieldPlotImages,
    MovieManualScrapeField.releaseDate =>
      l10n.movieManualScrapeFieldReleaseDate,
    MovieManualScrapeField.durationMinutes =>
      l10n.movieManualScrapeFieldDurationMinutes,
    MovieManualScrapeField.makerName => l10n.movieManualScrapeFieldMakerName,
    MovieManualScrapeField.directorName =>
      l10n.movieManualScrapeFieldDirectorName,
    MovieManualScrapeField.seriesName => l10n.movieManualScrapeFieldSeriesName,
    MovieManualScrapeField.actors => l10n.movieManualScrapeFieldActors,
    MovieManualScrapeField.tags => l10n.movieManualScrapeFieldTags,
  };
}

MovieManualScrapeDiffStatus resolveManualScrapeDiffStatus({
  required MovieManualScrapeField field,
  required MovieDetailDto movie,
  required MovieManualScrapePreviewDto preview,
}) {
  switch (field) {
    case MovieManualScrapeField.title:
      return _compareText(movie.title, preview.title ?? '');
    case MovieManualScrapeField.summary:
      return _compareText(movie.summary, preview.summary);
    case MovieManualScrapeField.coverImage:
      final currentCover = movie.coverImage?.origin.trim() ?? '';
      return currentCover.isEmpty
          ? MovieManualScrapeDiffStatus.missing
          : MovieManualScrapeDiffStatus.changed;
    case MovieManualScrapeField.plotImages:
      return movie.plotImages.isEmpty
          ? MovieManualScrapeDiffStatus.missing
          : MovieManualScrapeDiffStatus.changed;
    case MovieManualScrapeField.releaseDate:
      final current = _formatIsoDate(movie.releaseDate);
      final scraped = (preview.releaseDateText ?? '').trim();
      return _compareText(current, scraped);
    case MovieManualScrapeField.durationMinutes:
      if (movie.durationMinutes <= 0) {
        return MovieManualScrapeDiffStatus.missing;
      }
      return movie.durationMinutes == preview.durationMinutes
          ? MovieManualScrapeDiffStatus.same
          : MovieManualScrapeDiffStatus.changed;
    case MovieManualScrapeField.makerName:
      return _compareText(movie.makerName, preview.makerName ?? '');
    case MovieManualScrapeField.directorName:
      return _compareText(movie.directorName, preview.directorName ?? '');
    case MovieManualScrapeField.seriesName:
      return _compareText(movie.seriesName, preview.seriesName ?? '');
    case MovieManualScrapeField.actors:
      if (movie.actors.isEmpty) return MovieManualScrapeDiffStatus.missing;
      return _sameActorList(movie.actors, preview.actors)
          ? MovieManualScrapeDiffStatus.same
          : MovieManualScrapeDiffStatus.changed;
    case MovieManualScrapeField.tags:
      if (movie.tags.isEmpty) return MovieManualScrapeDiffStatus.missing;
      final currentTags = movie.tags
          .map((tag) => tag.name.trim())
          .where((name) => name.isNotEmpty)
          .toSet();
      final scrapedTags = preview.tags
          .map((tag) => tag.trim())
          .where((name) => name.isNotEmpty)
          .toSet();
      return setEquals(currentTags, scrapedTags)
          ? MovieManualScrapeDiffStatus.same
          : MovieManualScrapeDiffStatus.changed;
  }
}

/// 放在 `AppPickerIosSection` 内的单个字段对比行。
///
/// 沿用 `AppPickerIosRow` 的交互约定：点击整行切换选中并触发轻量触感，
/// 右侧用品牌色对勾表达勾选态，不套额外卡片壳和 Material Checkbox。
class MovieManualScrapeFieldRow extends StatelessWidget {
  const MovieManualScrapeFieldRow({
    super.key,
    required this.field,
    required this.movie,
    required this.preview,
    required this.selected,
    required this.enabled,
    required this.onToggle,
  });

  final MovieManualScrapeField field;
  final MovieDetailDto movie;
  final MovieManualScrapePreviewDto preview;
  final bool selected;
  final bool enabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final accent = Theme.of(context).colorScheme.primary;
    final diffStatus = resolveManualScrapeDiffStatus(
      field: field,
      movie: movie,
      preview: preview,
    );

    final (badgeLabel, badgeTone) = switch (diffStatus) {
      MovieManualScrapeDiffStatus.missing => (
        l10n.movieManualScrapeStatusMissing,
        AppBadgeTone.primary,
      ),
      MovieManualScrapeDiffStatus.changed => (
        l10n.movieManualScrapeStatusChanged,
        AppBadgeTone.warning,
      ),
      MovieManualScrapeDiffStatus.same => (
        l10n.movieManualScrapeStatusSame,
        AppBadgeTone.neutral,
      ),
    };

    return Semantics(
      selected: selected,
      child: AppInteractiveSurface(
        key: Key('manual-scrape-field-${field.wireValue}'),
        enabled: enabled,
        focusRing: false,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onToggle();
              }
            : null,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.lg,
            vertical: spacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            manualScrapeFieldLabel(field, l10n),
                            style: context.appText.bodyBold,
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        AppBadge(
                          label: badgeLabel,
                          tone: badgeTone,
                          size: AppBadgeSize.compact,
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.xs),
                    _buildFieldComparison(context, l10n),
                  ],
                ),
              ),
              SizedBox(width: spacing.md),
              SizedBox(
                width: tokens.iconSizeMd,
                height: tokens.iconSizeMd,
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: tokens.iconSizeMd,
                        color: accent,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldComparison(BuildContext context, AppLocalizations l10n) {
    return switch (field) {
      MovieManualScrapeField.coverImage => _buildCoverComparison(context, l10n),
      MovieManualScrapeField.plotImages => _buildPlotComparison(context, l10n),
      MovieManualScrapeField.actors => _buildActorsComparison(context, l10n),
      MovieManualScrapeField.tags => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.tags.map((tag) => tag.name).join(' · '),
        scrapedValue: preview.tags.join(' · '),
      ),
      MovieManualScrapeField.title => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.title,
        scrapedValue: preview.title ?? '',
      ),
      MovieManualScrapeField.summary => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.summary,
        scrapedValue: preview.summary,
      ),
      MovieManualScrapeField.releaseDate => _buildTextComparison(
        context,
        l10n,
        currentValue: _formatIsoDate(movie.releaseDate),
        scrapedValue: preview.releaseDateText ?? '',
      ),
      MovieManualScrapeField.durationMinutes => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.durationMinutes > 0
            ? l10n.movieManualScrapeDurationMinutes(movie.durationMinutes)
            : '',
        scrapedValue: preview.durationMinutes != null
            ? l10n.movieManualScrapeDurationMinutes(preview.durationMinutes!)
            : '',
      ),
      MovieManualScrapeField.makerName => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.makerName,
        scrapedValue: preview.makerName ?? '',
      ),
      MovieManualScrapeField.directorName => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.directorName,
        scrapedValue: preview.directorName ?? '',
      ),
      MovieManualScrapeField.seriesName => _buildTextComparison(
        context,
        l10n,
        currentValue: movie.seriesName,
        scrapedValue: preview.seriesName ?? '',
      ),
    };
  }

  Widget _buildTextComparison(
    BuildContext context,
    AppLocalizations l10n, {
    required String currentValue,
    required String scrapedValue,
  }) {
    final spacing = context.appSpacing;
    final trimmedCurrent = currentValue.trim();
    final trimmedScraped = scrapedValue.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabeledTextRow(
          label: l10n.movieManualScrapeCurrentValueLabel,
          value: trimmedCurrent.isEmpty
              ? l10n.movieManualScrapeEmptyValue
              : trimmedCurrent,
          valueStyle: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.xs),
        _LabeledTextRow(
          label: l10n.movieManualScrapeScrapedValueLabel,
          value: trimmedScraped,
          valueStyle: context.appText.bodySoft,
        ),
      ],
    );
  }

  Widget _buildActorsComparison(BuildContext context, AppLocalizations l10n) {
    final currentActors = movie.actors
        .map((actor) => actor.displayName)
        .join(' · ');
    final scrapedActors = preview.actors.map((actor) => actor.name).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTextComparison(
          context,
          l10n,
          currentValue: currentActors,
          scrapedValue: scrapedActors,
        ),
        if (movie.isActorsManuallyManaged) ...[
          SizedBox(height: context.appSpacing.xs),
          Text(
            l10n.movieManualScrapeManualActorsHint,
            style: context.appText.captionWarning,
          ),
        ],
      ],
    );
  }

  Widget _buildCoverComparison(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final currentUrl = movie.coverImage?.origin.trim() ?? '';
    final scrapedUrl = preview.coverImageUrl?.trim() ?? '';
    final height =
        context.appComponentTokens.importMetadataCandidateCoverHeight;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _CoverPreviewBox(
            label: l10n.movieManualScrapeCurrentValueLabel,
            imageUrl: currentUrl,
            emptyLabel: l10n.movieManualScrapeNoCover,
            height: height,
          ),
        ),
        SizedBox(width: spacing.md),
        Expanded(
          child: _CoverPreviewBox(
            label: l10n.movieManualScrapeScrapedValueLabel,
            imageUrl: scrapedUrl,
            emptyLabel: l10n.movieManualScrapeNoCover,
            height: height,
          ),
        ),
      ],
    );
  }

  Widget _buildPlotComparison(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final thumbWidth = tokens.movieDetailPlotPreviewThumbnailWidth;
    final thumbHeight = tokens.movieDetailPlotPreviewThumbnailHeight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${l10n.movieManualScrapeCurrentValueLabel} '
          '${l10n.movieManualScrapePlotCount(movie.plotImages.length)}'
          '  →  '
          '${l10n.movieManualScrapeScrapedValueLabel} '
          '${l10n.movieManualScrapePlotCount(preview.plotImageUrls.length)}',
          style: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.sm),
        SizedBox(
          height: thumbHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: preview.plotImageUrls.length,
            separatorBuilder: (_, _) => SizedBox(width: spacing.xs),
            itemBuilder: (context, index) => AppBorderedClip(
              width: thumbWidth,
              height: thumbHeight,
              borderRadius: context.appRadius.smBorder,
              borderColor: context.appColors.borderSubtle,
              backgroundColor: context.appColors.surfaceMuted,
              child: MaskedImage(
                url: preview.plotImageUrls[index],
                fit: BoxFit.cover,
                memCacheWidth: thumbWidth.round() * 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LabeledTextRow extends StatelessWidget {
  const _LabeledTextRow({
    required this.label,
    required this.value,
    required this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label · ', style: context.appText.captionMuted),
        Expanded(child: Text(value, style: valueStyle)),
      ],
    );
  }
}

class _CoverPreviewBox extends StatelessWidget {
  const _CoverPreviewBox({
    required this.label,
    required this.imageUrl,
    required this.emptyLabel,
    required this.height,
  });

  final String label;
  final String imageUrl;
  final String emptyLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.appText.captionMuted),
        SizedBox(height: spacing.xs),
        AppBorderedClip(
          height: height,
          borderRadius: context.appRadius.smBorder,
          borderColor: colors.borderSubtle,
          backgroundColor: colors.surfaceMuted,
          child: SizedBox(
            width: double.infinity,
            height: height,
            child: imageUrl.isEmpty
                ? Center(
                    child: Text(
                      emptyLabel,
                      style: context.appText.captionMuted,
                    ),
                  )
                : MaskedImage(
                    url: imageUrl,
                    fit: BoxFit.contain,
                    placeholderColor: colors.surfaceMuted,
                  ),
          ),
        ),
      ],
    );
  }
}

MovieManualScrapeDiffStatus _compareText(String current, String scraped) {
  final a = current.trim();
  final b = scraped.trim();
  if (a.isEmpty) return MovieManualScrapeDiffStatus.missing;
  return a == b
      ? MovieManualScrapeDiffStatus.same
      : MovieManualScrapeDiffStatus.changed;
}

String _formatIsoDate(DateTime? value) {
  if (value == null) return '';
  // releaseDate 表示纯日历日期，直接取年月日避免 UTC 零点按本地时区偏移一天。
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

final RegExp _actorWhitespacePattern = RegExp(r'\s+');

String _normalizeActorKey(String raw) =>
    raw.trim().toLowerCase().replaceAll(_actorWhitespacePattern, '');

Set<String> _localActorKeys(MovieActorDto actor) {
  final keys = <String>{};
  void add(String value) {
    final normalized = _normalizeActorKey(value);
    if (normalized.isNotEmpty) keys.add(normalized);
  }

  add(actor.name);
  add(actor.displayName);
  for (final alias in actor.aliasName.split('/')) {
    add(alias);
  }
  return keys;
}

Set<String> _scrapedActorKeys(MovieManualScrapeActorDto actor) {
  final keys = <String>{};
  void add(String value) {
    final normalized = _normalizeActorKey(value);
    if (normalized.isNotEmpty) keys.add(normalized);
  }

  add(actor.name);
  for (final alias in actor.aliasNames) {
    add(alias);
  }
  return keys;
}

/// 按主名与别名交集一对一匹配演员列表，与后端演员解析口径保持一致。
bool _sameActorList(
  List<MovieActorDto> current,
  List<MovieManualScrapeActorDto> scraped,
) {
  if (current.length != scraped.length) return false;
  final localSets = <Set<String>>[
    for (final actor in current) _localActorKeys(actor),
  ];
  final scrapedSets = <Set<String>>[
    for (final actor in scraped) _scrapedActorKeys(actor),
  ];
  final used = List<bool>.filled(localSets.length, false);
  bool matchFrom(int index) {
    if (index == scrapedSets.length) return true;
    final candidate = scrapedSets[index];
    for (var i = 0; i < localSets.length; i++) {
      if (used[i]) continue;
      if (candidate.any(localSets[i].contains)) {
        used[i] = true;
        if (matchFrom(index + 1)) return true;
        used[i] = false;
      }
    }
    return false;
  }

  return matchFrom(0);
}
