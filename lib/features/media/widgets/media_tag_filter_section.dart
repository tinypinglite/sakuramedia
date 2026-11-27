import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/providers/media_tags_provider.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';

/// 影片列表、女优详情与智能播放列表共用的「媒体文件标签」筛选分节。
class MediaTagFilterSection extends ConsumerWidget {
  const MediaTagFilterSection({
    super.key,
    required this.mediaTagIds,
    required this.mediaTagMatch,
    required this.onChanged,
    this.selectionStyle = AppFilterChipSelectionStyle.neutral,
  });

  final List<int> mediaTagIds;
  final TagMatchMode mediaTagMatch;
  final void Function(List<int> tagIds, TagMatchMode matchMode) onChanged;
  final AppFilterChipSelectionStyle selectionStyle;

  void _toggleTag(int tagId) {
    final next = List<int>.of(mediaTagIds);
    if (!next.remove(tagId)) next.add(tagId);
    onChanged(next, mediaTagMatch);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tagsAsync = ref.watch(mediaTagsProvider);
    final tags = tagsAsync.value ?? const [];

    return Column(
      key: const Key('movie-media-tag-filter-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.movieMediaTagFilterTitle,
                style: context.appText.captionMid,
              ),
            ),
            if (mediaTagIds.isNotEmpty)
              AppTextButton(
                key: const Key('movie-media-tag-filter-clear'),
                label: l10n.movieMediaTagFilterClear,
                size: AppTextButtonSize.xSmall,
                onPressed: () => onChanged(const <int>[], mediaTagMatch),
              ),
          ],
        ),
        SizedBox(height: spacing.sm),
        if (tagsAsync.isLoading && tagsAsync.value == null)
          const AppInlineSpinner()
        else if (tagsAsync.hasError && tagsAsync.value == null)
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.mediaTagsLoadFailedTitle,
                  style: context.appText.captionError,
                ),
              ),
              AppTextButton(
                key: const Key('movie-media-tag-filter-retry'),
                label: l10n.commonRetry,
                size: AppTextButtonSize.xSmall,
                onPressed: () => ref.read(mediaTagsProvider.notifier).reload(),
              ),
            ],
          )
        else if (tags.isEmpty)
          Text(l10n.mediaTagsEmpty, style: context.appText.captionMuted)
        else
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              for (final tag in tags)
                AppFilterChip(
                  key: Key('movie-media-tag-filter-${tag.id}'),
                  label: tag.name,
                  selected: mediaTagIds.contains(tag.id),
                  selectionStyle: selectionStyle,
                  onPressed: () => _toggleTag(tag.id),
                ),
            ],
          ),
        if (mediaTagIds.length > 1) ...[
          SizedBox(height: spacing.md),
          Row(
            children: [
              Text(
                l10n.movieMediaTagFilterSelectedCount(mediaTagIds.length),
                style: context.appText.caption,
              ),
              const Spacer(),
              AppTagMatchModeToggle(
                matchMode: mediaTagMatch,
                buttonKeyPrefix: 'movie-media-tag-match',
                onChanged: (mode) => onChanged(mediaTagIds, mode),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
