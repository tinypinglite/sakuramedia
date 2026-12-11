import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_library_browse_api.dart';
import 'package:sakuramedia/features/media/providers/media_library_browse_provider.dart';
import 'package:sakuramedia/features/media/widgets/library_detail_slivers.dart';
import 'package:sakuramedia/features/media/widgets/media_placeholders.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/player/widgets/clip_playback.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';

/// 外部扫描库文件夹 / 合集浏览区块：
/// - 顶层与深层目录复用 [CollectionCard] 展示子目录合集（支持自定义封面/展示名）；
/// - 叶子分季目录自动切换为分季分段条（全部 / 当前目录 / 各子目录）；
/// - 任意层支持面包屑回退。
class LibraryFolderBrowseSection extends ConsumerStatefulWidget {
  const LibraryFolderBrowseSection({
    super.key,
    required this.libraryId,
    required this.mobile,
  });

  final int libraryId;
  final bool mobile;

  @override
  ConsumerState<LibraryFolderBrowseSection> createState() =>
      _LibraryFolderBrowseSectionState();
}

class _LibraryFolderBrowseSectionState
    extends ConsumerState<LibraryFolderBrowseSection> {
  static const String _seasonAllKey = '__all__';
  static const String _seasonDirectKey = '__direct__';

  bool _launchingQueue = false;

  Future<void> _refresh() async {
    await ref
        .read(libraryFolderBrowseProvider(widget.libraryId).notifier)
        .refresh();
  }

  void _enterFolder(String targetPath) {
    ref
        .read(libraryFolderBrowseProvider(widget.libraryId).notifier)
        .enterFolder(targetPath);
  }

  Future<void> _playFolderQueue(LibraryFolderBrowseState state) async {
    if (_launchingQueue) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _launchingQueue = true);
    try {
      final api = ref.read(mediaLibraryBrowseApiProvider);
      final allItems = <LibraryFolderMediaItemDto>[];
      var page = 1;
      while (true) {
        final res = await api.browseFolders(
          libraryId: widget.libraryId,
          path: state.path,
          includeDescendantItems: state.includeDescendants,
          subfolder: state.subfolder,
          sort: 'name:asc',
          page: page,
          pageSize: 200,
        );
        allItems.addAll(res.items.items);
        if (allItems.length >= res.items.total || res.items.items.isEmpty) {
          break;
        }
        page += 1;
      }
      final queue = <VideoCollectionItemDto>[];
      var pos = 0;
      for (final item in allItems) {
        if (item.kind != 'video' ||
            item.videoItemId == null ||
            item.playUrl == null ||
            item.playUrl!.isEmpty) {
          continue;
        }
        queue.add(
          VideoCollectionItemDto(
            position: pos++,
            video: VideoItemListItemDto(
              id: item.videoItemId!,
              title: item.title,
              coverImage: item.coverImageUrl != null
                  ? MovieImageDto(id: 0, origin: item.coverImageUrl!)
                  : null,
              durationSeconds: item.durationSeconds,
              fileSizeBytes: item.fileSizeBytes,
              mediaCount: 1,
              canPlay: item.valid,
              createdAt: item.createdAt,
            ),
            playUrl: item.playUrl,
            firstMediaId: item.mediaId,
            playProviderKey: item.playProviderKey,
          ),
        );
      }
      if (!mounted) return;
      if (queue.isEmpty) {
        showToast(l10n.videoCollectionNoPlayable, tone: AppToastTone.info);
        return;
      }
      await launchVideoQueuePlayback(
        context,
        initialItems: queue,
        startIndex: 0,
        mobile: widget.mobile,
      );
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.videoCollectionsLoadFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _launchingQueue = false);
    }
  }

  Future<void> _openMediaItem(LibraryFolderMediaItemDto item) async {
    if (item.kind == 'jav' && item.movieNumber != null) {
      context.push(
        AppPaths.movieDetail(item.movieNumber!, mobile: widget.mobile),
      );
      return;
    }
    if (item.kind == 'video' && item.videoItemId != null) {
      if (await tryLaunchExternalVideoPlayback(
        context,
        videoId: item.videoItemId!,
        title: item.title,
      )) {
        return;
      }
      if (!mounted) return;
      context.push(
        AppPaths.videoPlayer(videoId: item.videoItemId!, mobile: widget.mobile),
      );
      return;
    }
    final rawUrl = item.playUrl;
    if (rawUrl != null && rawUrl.isNotEmpty) {
      await launchClipPlayback(
        context,
        streamUrl: rawUrl,
        title: item.fileName,
        providerKey: item.playProviderKey,
        mobileOverride: widget.mobile,
      );
    }
  }

  Future<void> _setAsFolderCover(
    String folderPath,
    LibraryFolderMediaItemDto item,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(mediaLibraryBrowseApiProvider)
          .upsertFolderMeta(
            libraryId: widget.libraryId,
            folderPath: folderPath,
            coverMediaId: item.mediaId,
          );
      if (!mounted) return;
      showToast(l10n.commonSaved, tone: AppToastTone.success);
      _refresh();
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.libraryFolderMetaSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _openFolderMenu(
    BuildContext context,
    LibrarySubfolderCardDto folder,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<String>(
      context: context,
      globalPosition: globalPosition,
      title: folder.effectiveName,
      items: [
        AppMenuItem<String>(
          value: 'edit',
          label: l10n.libraryBrowseFolderEditMeta,
          icon: Icons.edit_outlined,
        ),
        AppMenuItem<String>(
          value: 'reset',
          label: l10n.libraryBrowseFolderResetMeta,
          icon: Icons.restart_alt_rounded,
          showDividerBefore: true,
        ),
      ],
    );
    if (!mounted) return;
    if (action == 'edit') {
      await _editFolderName(folder.path, folder.displayName);
    } else if (action == 'reset') {
      await _resetFolderMeta(folder.path);
    }
  }

  Future<void> _editFolderName(
    String folderPath,
    String? currentDisplayName,
  ) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: currentDisplayName ?? '');
    final formKey = GlobalKey<FormState>();
    final saved = await showAppAdaptiveModal<String>(
      context: context,
      variant: widget.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      desktopWidth: context.appLayoutTokens.dialogWidthSm,
      builder: (modalCtx) {
        final body = AppTextField(
          controller: controller,
          label: l10n.libraryBrowseFolderDisplayName,
          onFieldSubmitted: (_) =>
              Navigator.of(modalCtx).pop(controller.text.trim()),
        );
        void submit() => Navigator.of(modalCtx).pop(controller.text.trim());
        return widget.mobile
            ? AppBottomFormSheet(
                formKey: formKey,
                title: l10n.libraryBrowseFolderEditMeta,
                submitLabel: l10n.commonSave,
                onSubmit: submit,
                body: body,
              )
            : AppBottomFormSheet.desktop(
                formKey: formKey,
                title: l10n.libraryBrowseFolderEditMeta,
                submitLabel: l10n.commonSave,
                onSubmit: submit,
                body: body,
              );
      },
    );
    controller.dispose();
    if (!mounted || saved == null) return;
    try {
      await ref
          .read(mediaLibraryBrowseApiProvider)
          .upsertFolderMeta(
            libraryId: widget.libraryId,
            folderPath: folderPath,
            displayName: saved,
          );
      if (!mounted) return;
      showToast(l10n.commonSaved, tone: AppToastTone.success);
      _refresh();
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.libraryFolderMetaSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _resetFolderMeta(String folderPath) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(mediaLibraryBrowseApiProvider)
          .deleteFolderMeta(
            libraryId: widget.libraryId,
            folderPath: folderPath,
          );
      if (!mounted) return;
      showToast(l10n.commonSaved, tone: AppToastTone.success);
      _refresh();
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.libraryFolderMetaSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Widget _buildLoadingSkeleton(AppSpacing spacing) {
    final placeholderFolders = librarySubfolderPlaceholders(
      count: widget.mobile ? 2 : 4,
    );
    final placeholderItems = libraryFolderMediaItemPlaceholders(
      count: widget.mobile ? 4 : 8,
    );
    return SliverMainAxisGroup(
      slivers: [
        AppSkeletonizer.sliver(
          enabled: true,
          child: AppAdaptiveCardSliver<LibrarySubfolderCardDto>(
            items: placeholderFolders,
            childAspectRatio: 16 / 9,
            itemBuilder: (context, folder, _) => CollectionCard(
              title: folder.effectiveName,
              count: folder.itemCount,
              countIcon: Icons.video_library_outlined,
              coverUrl: null,
              onTap: () {},
            ),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
        AppSkeletonizer.sliver(
          enabled: true,
          child: AppAdaptiveCardSliver<LibraryFolderMediaItemDto>(
            items: placeholderItems,
            childAspectRatio: 16 / 9,
            itemBuilder: (context, item, _) => LibraryFolderMediaCard(
              item: item,
              canSetFolderCover: false,
              onTap: () {},
              onSetFolderCover: () {},
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final asyncBrowse = ref.watch(
      libraryFolderBrowseProvider(widget.libraryId),
    );
    final notifier = ref.read(
      libraryFolderBrowseProvider(widget.libraryId).notifier,
    );

    return asyncBrowse.when(
      loading: () => _buildLoadingSkeleton(spacing),
      error: (error, _) {
        final message = apiErrorMessage(
          error,
          fallback: l10n.mediaLibraryLoadFailedFallback,
          l10n: l10n,
        );
        return SliverToBoxAdapter(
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
      },
      data: (state) {
        final browse = state.browse;
        final items = state.paged.items;
        final showLeafSeasons = browse.isLeafSeasonLevel;
        final seasonItems = <AppSegmentedItem<String>>[
          AppSegmentedItem<String>(
            value: _seasonAllKey,
            label: l10n.libraryBrowseSeasonAll(browse.totalDescendantItems),
          ),
          if (browse.directItemCount > 0)
            AppSegmentedItem<String>(
              value: _seasonDirectKey,
              label: l10n.libraryBrowseSeasonDirect(browse.directItemCount),
            ),
          for (final sub in browse.subfolders)
            AppSegmentedItem<String>(
              value: sub.path,
              label: '${sub.effectiveName} (${sub.itemCount})',
            ),
        ];
        final selectedSeason = state.subfolder ?? _seasonAllKey;
        final resolvedSelectedSeason =
            seasonItems.any((item) => item.value == selectedSeason)
            ? selectedSeason
            : _seasonAllKey;

        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (
                                var i = 0;
                                i < browse.breadcrumbs.length;
                                i++
                              ) ...[
                                if (i > 0)
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: spacing.xs,
                                    ),
                                    child: Icon(
                                      Icons.chevron_right_rounded,
                                      size:
                                          context.appComponentTokens.iconSizeSm,
                                      color: context.appTextPalette.muted,
                                    ),
                                  ),
                                AppInteractiveSurface(
                                  onTap: () =>
                                      _enterFolder(browse.breadcrumbs[i].path),
                                  focusRingRadius: context.appRadius.smBorder,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: spacing.xs,
                                      vertical: spacing.xs,
                                    ),
                                    child: Text(
                                      browse.breadcrumbs[i].name,
                                      style: i == browse.breadcrumbs.length - 1
                                          ? context.appText.bodyBold
                                          : context.appText.bodySoft,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (items.any(
                        (item) =>
                            item.kind == 'video' &&
                            item.videoItemId != null &&
                            item.playUrl != null &&
                            item.playUrl!.isNotEmpty,
                      ))
                        AppButton(
                          label: l10n.libraryBrowsePlayAll,
                          variant: AppButtonVariant.secondary,
                          size: AppButtonSize.small,
                          icon: const Icon(Icons.play_arrow_rounded),
                          isLoading: _launchingQueue,
                          onPressed: _launchingQueue
                              ? null
                              : () => _playFolderQueue(state),
                        ),
                    ],
                  ),
                  SizedBox(height: spacing.md),
                  if (showLeafSeasons) ...[
                    AppSegmentedControl<String>(
                      items: seasonItems,
                      selected: resolvedSelectedSeason,
                      onChanged: (value) => notifier.selectSeasonFilter(
                        includeDescendants: true,
                        subfolder: value == _seasonAllKey ? null : value,
                      ),
                    ),
                    SizedBox(height: spacing.lg),
                  ],
                ],
              ),
            ),
            if (!showLeafSeasons && browse.subfolders.isNotEmpty) ...[
              AppAdaptiveCardSliver<LibrarySubfolderCardDto>(
                items: browse.subfolders,
                childAspectRatio: 16 / 9,
                itemBuilder: (context, folder, index) => CollectionCard(
                  title: folder.effectiveName,
                  count: folder.itemCount,
                  countIcon: Icons.video_library_outlined,
                  coverUrl: folder.coverImageUrl,
                  onTap: () => _enterFolder(folder.path),
                  onContextMenu: (ctx, pos) =>
                      _openFolderMenu(ctx, folder, pos),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
            ],
            if (items.isEmpty && (showLeafSeasons || browse.subfolders.isEmpty))
              SliverToBoxAdapter(
                child: AppEmptyState(message: l10n.libraryBrowseFolderEmpty),
              )
            else if (items.isNotEmpty) ...[
              AppAdaptiveCardSliver<LibraryFolderMediaItemDto>(
                items: items,
                childAspectRatio: 16 / 9,
                itemBuilder: (context, item, index) => LibraryFolderMediaCard(
                  item: item,
                  canSetFolderCover: state.path.isNotEmpty,
                  onTap: () => _openMediaItem(item),
                  onSetFolderCover: () => _setAsFolderCover(state.path, item),
                ),
              ),
              PagedLoadMoreFooterSliver(
                watchFooter: (ref) => ref.watch(
                  libraryFolderBrowseProvider(
                    widget.libraryId,
                  ).select((s) => pagedLoadMoreFooterSnapshot(s.value?.paged)),
                ),
                onLoadMore: (ref) => ref
                    .read(
                      libraryFolderBrowseProvider(widget.libraryId).notifier,
                    )
                    .loadMore(),
              ),
            ],
          ],
        );
      },
    );
  }
}
