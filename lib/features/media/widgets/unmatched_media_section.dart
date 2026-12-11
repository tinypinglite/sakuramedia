import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_library_browse_api.dart';
import 'package:sakuramedia/features/media/providers/media_library_browse_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_placeholders.dart';
import 'package:sakuramedia/features/media/widgets/unmatched_media_dialogs.dart';
import 'package:sakuramedia/features/player/widgets/clip_playback.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_update_bar.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_left_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// JAV 扫描媒体库的「未匹配」池管理区块（播放预览 / 搜索匹配 / 手动建片 / 重试 / 忽略）。
class UnmatchedMediaSection extends ConsumerStatefulWidget {
  const UnmatchedMediaSection({
    super.key,
    required this.libraryId,
    required this.mobile,
    required this.onChanged,
  });

  final int libraryId;
  final bool mobile;
  final VoidCallback onChanged;

  @override
  ConsumerState<UnmatchedMediaSection> createState() =>
      _UnmatchedMediaSectionState();
}

class _UnmatchedMediaSectionState extends ConsumerState<UnmatchedMediaSection> {
  bool _retryingAll = false;

  Future<void> _refresh() async {
    await ref
        .read(libraryUnmatchedProvider(widget.libraryId).notifier)
        .refresh();
    widget.onChanged();
  }

  Future<void> _playPreview(UnmatchedMediaDto item) async {
    final rawUrl = item.playUrl;
    if (rawUrl == null || rawUrl.isEmpty) return;
    await launchClipPlayback(
      context,
      streamUrl: rawUrl,
      title: item.fileName,
      providerKey: item.playProviderKey,
      mobileOverride: widget.mobile,
    );
  }

  Future<void> _retryAll() async {
    if (_retryingAll) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _retryingAll = true);
    try {
      final accepted = await ref
          .read(mediaLibraryBrowseApiProvider)
          .retryUnmatched(libraryId: widget.libraryId);
      if (!mounted) return;
      showToast(
        l10n.unmatchedRetrySubmittedToast(accepted.taskRunId),
        tone: AppToastTone.success,
      );
      _refresh();
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaLibraryScanFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _retryingAll = false);
    }
  }

  Future<void> _toggleStatus(UnmatchedMediaDto item, String nextStatus) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(mediaLibraryBrowseApiProvider)
          .updateUnmatchedStatus(
            libraryId: widget.libraryId,
            mediaIds: <int>[item.mediaId],
            matchStatus: nextStatus,
          );
      if (!mounted) return;
      showToast(l10n.commonSaved, tone: AppToastTone.success);
      ref
          .read(libraryUnmatchedProvider(widget.libraryId).notifier)
          .removeMediaItem(item.mediaId);
      widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaLibraryScanFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _openSearchMatch(UnmatchedMediaDto item) async {
    final matched = await showUnmatchedSearchMatchDialog(
      context,
      libraryId: widget.libraryId,
      item: item,
      mobile: widget.mobile,
    );
    if (!mounted || matched == null) return;
    showToast(
      AppLocalizations.of(context).unmatchedMatchedToast(matched),
      tone: AppToastTone.success,
    );
    ref
        .read(libraryUnmatchedProvider(widget.libraryId).notifier)
        .removeMediaItem(item.mediaId);
    widget.onChanged();
  }

  Future<void> _openCreateMovie(UnmatchedMediaDto item) async {
    final createdNumber = await showUnmatchedCreateMovieDialog(
      context,
      libraryId: widget.libraryId,
      item: item,
      mobile: widget.mobile,
    );
    if (!mounted || createdNumber == null) return;
    showToast(
      AppLocalizations.of(context).unmatchedMatchedToast(createdNumber),
      tone: AppToastTone.success,
    );
    ref
        .read(libraryUnmatchedProvider(widget.libraryId).notifier)
        .removeMediaItem(item.mediaId);
    widget.onChanged();
  }

  Widget _buildSkeletonList(AppSpacing spacing) {
    final placeholders = unmatchedMediaPlaceholders(
      count: widget.mobile ? 4 : 6,
    );
    return AppSkeletonizer.sliver(
      enabled: true,
      child: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => Padding(
            padding: EdgeInsets.only(bottom: spacing.sm),
            child: _UnmatchedItemCard(
              item: placeholders[index],
              isIgnored: false,
              onPlay: () {},
              onSearchMatch: () {},
              onCreateMovie: () {},
              onToggleIgnore: () {},
            ),
          ),
          childCount: placeholders.length,
          addAutomaticKeepAlives: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final asyncState = ref.watch(libraryUnmatchedProvider(widget.libraryId));
    final notifier = ref.read(
      libraryUnmatchedProvider(widget.libraryId).notifier,
    );
    final status = asyncState.value?.status ?? 'unmatched';
    final filterUpdate = asyncState.value?.paged.filterUpdate;
    final currentItems = asyncState.value?.paged.items ?? const [];

    final Widget contentSliver;
    if (asyncState.isLoading && !asyncState.hasValue) {
      contentSliver = _buildSkeletonList(spacing);
    } else if (asyncState.hasError && !asyncState.hasValue) {
      final message = apiErrorMessage(
        asyncState.error!,
        fallback: l10n.mediaLibraryLoadFailedFallback,
        l10n: l10n,
      );
      contentSliver = SliverToBoxAdapter(
        child: widget.mobile
            ? AppMobileSectionError(
                title: l10n.mediaLibraryLoadFailedTitle,
                message: message,
                onRetry: notifier.reload,
              )
            : AppSectionError(
                title: l10n.mediaLibraryLoadFailedTitle,
                message: message,
                onRetry: notifier.reload,
              ),
      );
    } else {
      final paged = asyncState.requireValue.paged;
      final isFilteringEmpty =
          (paged.filterUpdate.isWaiting || paged.filterUpdate.isLoading) &&
          paged.items.isEmpty;
      if (isFilteringEmpty) {
        contentSliver = _buildSkeletonList(spacing);
      } else if (paged.items.isEmpty && !paged.filterUpdate.hasFailed) {
        contentSliver = SliverToBoxAdapter(
          child: AppEmptyState(
            message: status == 'ignored'
                ? l10n.unmatchedIgnoredEmpty
                : l10n.unmatchedEmpty,
          ),
        );
      } else if (paged.items.isEmpty) {
        contentSliver = const SliverToBoxAdapter(child: SizedBox.shrink());
      } else {
        final items = paged.items;
        contentSliver = SliverMainAxisGroup(
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => Padding(
                  padding: EdgeInsets.only(bottom: spacing.sm),
                  child: _UnmatchedItemCard(
                    item: items[index],
                    isIgnored: status == 'ignored',
                    onPlay: () => _playPreview(items[index]),
                    onSearchMatch: () => _openSearchMatch(items[index]),
                    onCreateMovie: () => _openCreateMovie(items[index]),
                    onToggleIgnore: () => _toggleStatus(
                      items[index],
                      status == 'ignored' ? 'unmatched' : 'ignored',
                    ),
                  ),
                ),
                childCount: items.length,
                addAutomaticKeepAlives: false,
              ),
            ),
            PagedLoadMoreFooterSliver(
              watchFooter: (ref) => ref.watch(
                libraryUnmatchedProvider(
                  widget.libraryId,
                ).select((s) => pagedLoadMoreFooterSnapshot(s.value?.paged)),
              ),
              onLoadMore: (ref) => ref
                  .read(libraryUnmatchedProvider(widget.libraryId).notifier)
                  .loadMore(),
            ),
          ],
        );
      }
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AppSegmentedControl<String>(
                          items: <AppSegmentedItem<String>>[
                            AppSegmentedItem<String>(
                              value: 'unmatched',
                              label: l10n.unmatchedStatusPending,
                            ),
                            AppSegmentedItem<String>(
                              value: 'ignored',
                              label: l10n.unmatchedStatusIgnored,
                            ),
                          ],
                          selected: status,
                          onChanged: notifier.setStatus,
                        ),
                      ),
                    ),
                    if (status == 'unmatched') ...[
                      SizedBox(width: spacing.sm),
                      AppButton(
                        label: l10n.unmatchedActionRetryAll,
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.small,
                        isLoading: _retryingAll,
                        onPressed: _retryingAll ? null : _retryAll,
                      ),
                    ],
                  ],
                ),
                if (filterUpdate != null && filterUpdate.hasFailed)
                  AppFilterUpdateBar(
                    state: filterUpdate,
                    hasPreviousItems: currentItems.isNotEmpty,
                    onRetry: notifier.retryFilter,
                  ),
              ],
            ),
          ),
        ),
        contentSliver,
      ],
    );
  }
}

class _UnmatchedItemCard extends StatelessWidget {
  const _UnmatchedItemCard({
    required this.item,
    required this.isIgnored,
    required this.onPlay,
    required this.onSearchMatch,
    required this.onCreateMovie,
    required this.onToggleIgnore,
  });

  final UnmatchedMediaDto item;
  final bool isIgnored;
  final VoidCallback onPlay;
  final VoidCallback onSearchMatch;
  final VoidCallback onCreateMovie;
  final VoidCallback onToggleIgnore;

  String _localizedErrorReason(AppLocalizations l10n, String reason) =>
      switch (reason) {
        'no_number' => l10n.unmatchedReasonNoNumber,
        'scrape_disabled' => l10n.unmatchedReasonScrapeDisabled,
        'metadata_fetch_failed' => l10n.unmatchedReasonMetadataFetchFailed,
        'nfo_parse_failed' => l10n.unmatchedReasonNfoParseFailed,
        'image_download_failed' => l10n.unmatchedReasonImageDownloadFailed,
        _ => reason,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final previewUrl = item.previewImageUrl;

    return AppLeftCoverCard(
      coverWidth: tokens.importMetadataCandidateCoverWidth,
      bodyMinHeight: tokens.importMetadataCandidateCoverHeight,
      bodyPadding: EdgeInsets.all(spacing.md),
      cover: previewUrl != null && previewUrl.isNotEmpty
          ? MaskedImage(url: previewUrl, fit: BoxFit.cover)
          : ColoredBox(color: context.appColors.surfaceMuted),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.fileName,
            style: context.appText.bodyBold,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: spacing.xs),
          Text(
            '${item.relativePath} · ${formatFileSize(item.fileSizeBytes)}',
            style: context.appText.captionMuted,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (item.matchErrorReason != null ||
              item.parsedMovieNumber != null) ...[
            SizedBox(height: spacing.xs),
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: [
                if (item.matchErrorReason != null)
                  AppBadge(
                    label: _localizedErrorReason(l10n, item.matchErrorReason!),
                    tone: AppBadgeTone.warning,
                    size: AppBadgeSize.compact,
                  ),
                if (item.parsedMovieNumber != null)
                  AppBadge(
                    label: item.parsedMovieNumber!,
                    size: AppBadgeSize.compact,
                  ),
              ],
            ),
          ],
          if (item.matchErrorDetail != null &&
              item.matchErrorDetail!.trim().isNotEmpty) ...[
            SizedBox(height: spacing.xs),
            Text(
              item.matchErrorDetail!.trim(),
              style: context.appText.captionMuted,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          SizedBox(height: spacing.md),
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              if (item.playUrl != null)
                AppButton(
                  label: l10n.unmatchedActionPlay,
                  variant: AppButtonVariant.secondary,
                  size: AppButtonSize.small,
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: onPlay,
                ),
              if (!isIgnored) ...[
                AppButton(
                  label: l10n.unmatchedActionSearchMatch,
                  variant: AppButtonVariant.primary,
                  size: AppButtonSize.small,
                  icon: const Icon(Icons.search_rounded),
                  onPressed: onSearchMatch,
                ),
                AppButton(
                  label: l10n.unmatchedActionCreateMovie,
                  variant: AppButtonVariant.secondary,
                  size: AppButtonSize.small,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  onPressed: onCreateMovie,
                ),
              ],
              AppButton(
                label: isIgnored
                    ? l10n.unmatchedActionRestore
                    : l10n.unmatchedActionIgnore,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.small,
                onPressed: onToggleIgnore,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
