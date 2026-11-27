import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/clips/data/media_clip_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_mutation_events_provider.dart';
import 'package:sakuramedia/features/clips/widgets/clip_actions_panel.dart';
import 'package:sakuramedia/features/clips/widgets/clip_collection_dialogs.dart';
import 'package:sakuramedia/features/clips/widgets/clip_grid_card.dart';
import 'package:sakuramedia/features/clips/widgets/clip_placeholders.dart';
import 'package:sakuramedia/features/clips/widgets/rename_clip_dialog.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_clips_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_strip.dart';
import 'package:sakuramedia/features/player/widgets/clip_playback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 影片详情页「切片」区块：直连 [movieClipsProvider] 并自持播放/改名/删除/合集动作。
class MovieClipStrip extends ConsumerWidget {
  const MovieClipStrip({
    super.key,
    required this.movieNumber,
    this.isPlaceholder = false,
  });

  final String movieNumber;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final cardWidth =
        context.appComponentTokens.movieDetailPlotThumbnailHeight * (16 / 9);

    if (isPlaceholder) {
      return MovieDetailSection(
        title: l10n.moviePageSectionClips,
        titleKey: const Key('movie-clips-title'),
        child: _buildPlaceholderStrip(
          cardWidth,
          scrollViewKey: const Key('movie-clip-strip-scroll'),
        ),
      );
    }

    final state = ref.watch(movieClipsProvider(movieNumber));
    if (!state.isLoading && state.errorMessage == null && state.clips.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget content;
    if (state.isLoading && state.clips.isEmpty) {
      content = AppSkeletonizer(
        enabled: true,
        child: _buildPlaceholderStrip(
          cardWidth,
          scrollViewKey: const Key('movie-clip-strip-loading'),
        ),
      );
    } else if (state.errorMessage != null) {
      content = MovieDetailStripFeedback(
        feedbackKey: const Key('movie-clip-strip-error'),
        message: state.errorMessage!,
        actionLabel: l10n.commonRetry,
        onAction: () =>
            ref.read(movieClipsProvider(movieNumber).notifier).retry(),
        retryKey: const Key('movie-clip-strip-retry'),
      );
    } else {
      content = MovieDetailStripScroller(
        scrollViewKey: const Key('movie-clip-strip-scroll'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: state.clips
            .map(
              (clip) => SizedBox(
                width: cardWidth,
                child: ClipGridCard(
                  key: Key('movie-clip-strip-card-${clip.clipId}'),
                  clip: clip,
                  onTap: () => unawaited(_openActions(context, ref, clip)),
                  onPlay: () => unawaited(_playClip(context, clip)),
                  onRename: () => unawaited(_renameClip(context, ref, clip)),
                  onDelete: () => unawaited(_deleteClip(context, ref, clip)),
                  onAddToCollection: () =>
                      unawaited(_addToCollection(context, ref, clip)),
                ),
              ),
            )
            .toList(growable: false),
      );
    }

    return MovieDetailSection(
      title: l10n.moviePageSectionClips,
      titleKey: const Key('movie-clips-title'),
      child: content,
    );
  }

  Widget _buildPlaceholderStrip(
    double cardWidth, {
    required Key scrollViewKey,
  }) {
    return MovieDetailStripScroller(
      scrollViewKey: scrollViewKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final clip in clipPlaceholders(count: 4))
          SizedBox(
            width: cardWidth,
            child: ClipGridCard(
              key: Key('movie-clip-strip-card-${clip.clipId}'),
              clip: clip,
              onTap: () {},
            ),
          ),
      ],
    );
  }

  Future<void> _openActions(
    BuildContext context,
    WidgetRef ref,
    MediaClipDto clip,
  ) {
    return showAppAdaptiveModal<void>(
      context: context,
      modalKey: const Key('movie-detail-clip-actions'),
      mobileMaxHeightFactor: 0.62,
      builder: (_) => ClipActionsPanel(
        clip: clip,
        keyPrefix: 'movie-detail-clip',
        onPlay: () => _playClip(context, clip),
        onAddToCollection: () => _addToCollection(context, ref, clip),
        onRename: () => _renameClip(context, ref, clip),
        onDelete: () => _deleteClip(context, ref, clip),
      ),
    );
  }

  Future<void> _playClip(BuildContext context, MediaClipDto clip) {
    return launchClipPlayback(
      context,
      streamUrl: clip.streamUrl,
      title: clip.title,
    );
  }

  Future<void> _renameClip(
    BuildContext context,
    WidgetRef ref,
    MediaClipDto clip,
  ) async {
    final l10n = AppLocalizations.of(context);
    final newTitle = await showRenameClipDialog(
      context,
      initialTitle: clip.title,
    );
    if (!context.mounted || newTitle == null) return;
    try {
      final updated = await ref
          .read(clipsApiProvider)
          .updateClipTitle(clipId: clip.clipId, title: newTitle);
      if (!context.mounted) return;
      ref.read(movieClipsProvider(movieNumber).notifier).replaceClip(updated);
      showToast(l10n.movieControllerClipRenamed, tone: AppToastTone.success);
    } catch (error) {
      if (!context.mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.movieControllerClipRenameFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _deleteClip(
    BuildContext context,
    WidgetRef ref,
    MediaClipDto clip,
  ) async {
    final l10n = AppLocalizations.of(context);
    final clipTitle = clip.title.trim();
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.movieControllerClipDeleteTitle,
      message: clipTitle.isEmpty
          ? l10n.movieControllerClipDeleteMessageUnnamed
          : l10n.movieControllerClipDeleteMessage(clipTitle),
      danger: true,
      confirmLabel: l10n.commonDelete,
      confirmKey: const Key('movie-clip-delete-confirm-button'),
    );
    if (!context.mounted || !confirmed) return;
    try {
      await ref.read(clipsApiProvider).deleteClip(clipId: clip.clipId);
      if (!context.mounted) return;
      ref.read(clipMutationEventsProvider.notifier).reportDeleted(clip.clipId);
      showToast(l10n.movieControllerClipDeleted, tone: AppToastTone.success);
    } catch (error) {
      if (!context.mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.movieControllerClipDeleteFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _addToCollection(
    BuildContext context,
    WidgetRef ref,
    MediaClipDto clip,
  ) async {
    await showAddToClipCollectionDialog(context, clipId: clip.clipId);
    if (!context.mounted) return;
    ref
        .read(clipMutationEventsProvider.notifier)
        .reportCollectionMembershipChanged(clipId: clip.clipId);
  }
}
