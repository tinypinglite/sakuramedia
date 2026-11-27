import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/player/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_pill_wrap.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_subtitle_viewer.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';

class MovieSubtitleSection extends ConsumerWidget {
  const MovieSubtitleSection({
    super.key,
    required this.movieNumber,
    this.isPlaceholder = false,
  });

  final String movieNumber;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (isPlaceholder) {
      final items = movieSubtitlePlaceholders();
      return MovieDetailSection(
        title: l10n.moviePageSectionSubtitlesCount(items.length),
        titleKey: const Key('movie-subtitles-title'),
        child: _buildPills(context, items, interactive: false),
      );
    }

    final subtitlesState = ref.watch(movieSubtitlesProvider(movieNumber));
    final items =
        subtitlesState.asData?.value.items ?? const <MovieSubtitleItemDto>[];
    final isLoading = subtitlesState.isLoading;
    final hasError = subtitlesState.hasError;

    if (!isLoading && !hasError && items.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget content;
    if (isLoading && items.isEmpty) {
      content = AppSkeletonizer(
        enabled: true,
        child: _buildPills(
          context,
          movieSubtitlePlaceholders(),
          interactive: false,
        ),
      );
    } else if (hasError) {
      content = AppErrorState(
        key: const Key('movie-subtitles-error'),
        icon: Icons.subtitles_outlined,
        title: l10n.movieWidgetSubtitleListLoadFailed,
        message: l10n.errorRetryLater,
        onRetry: () => ref.invalidate(movieSubtitlesProvider(movieNumber)),
        retryKey: const Key('movie-subtitles-retry'),
        variant: AppStatePanelVariant.section,
      );
    } else {
      content = _buildPills(context, items, interactive: true);
    }

    return MovieDetailSection(
      title: items.isEmpty
          ? l10n.moviePageSectionSubtitles
          : l10n.moviePageSectionSubtitlesCount(items.length),
      titleKey: const Key('movie-subtitles-title'),
      child: content,
    );
  }

  Widget _buildPills(
    BuildContext context,
    List<MovieSubtitleItemDto> pills, {
    required bool interactive,
  }) {
    final l10n = AppLocalizations.of(context);
    return MovieDetailPillWrap(
      key: const Key('movie-subtitles-list'),
      emptyMessage: l10n.movieWidgetNoSubtitles,
      items: [
        for (final item in pills)
          MovieDetailPillItem(
            key: Key('movie-subtitle-item-${item.subtitleId}'),
            label: item.displayName(l10n),
            onTap: interactive
                ? () => unawaited(showMovieSubtitleViewer(context, item: item))
                : null,
          ),
      ],
    );
  }
}
