import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_resource_dialogs.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_check_badge.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/selection_controller.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_left_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 资源库单行卡片：展示影片识别、协议/索引器标签、链接预览以及复制/重新下载操作。
class DownloadResourceCard extends ConsumerWidget {
  const DownloadResourceCard({
    super.key,
    required this.resource,
    required this.selection,
    required this.clients,
    this.isPending = false,
  });

  final DownloadResourceItemDto resource;
  final SelectionController<int> selection;
  final List<DownloadResourceClientTarget> clients;
  final bool isPending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final selectionMode = selection.active;
    final isSelected = selection.isSelected(resource.recordId);
    final movieNumber = resource.movieNumber;
    final hasMovieNumber = resource.isJav;
    final thinCoverUrl = resource.movieThinCover?.origin.trim() ?? '';
    final wideCoverUrl = resource.movieCover?.origin.trim() ?? '';
    final coverUrl = isMobile && thinCoverUrl.isNotEmpty
        ? thinCoverUrl
        : wideCoverUrl;
    final submittedAtLabel = formatUpdatedAtLabel(resource.lastSubmittedAt);
    final footnoteStyle = context.appText.micro.copyWith(
      color: context.appTextPalette.tertiary,
    );
    final protocolHint = _protocolHint(resource.protocol, l10n);

    final numberBadge = AppBadge(
      label: hasMovieNumber ? movieNumber! : l10n.downloadResourceVideoBadge,
      tone: AppBadgeTone.neutral,
      size: AppBadgeSize.compact,
    );

    return AppSkeletonUnite(
      borderRadius: context.appRadius.mdBorder,
      child: AppLeftCoverCard(
        key: Key('download-resource-${resource.recordId}'),
        coverWidth: tokens.downloadTaskCoverWidth,
        bodyMinHeight: tokens.downloadTaskCardMinHeight,
        selected: selectionMode && isSelected,
        onTap: selectionMode
            ? () => selection.handleSelectionTap(resource.recordId)
            : null,
        cover: _buildCover(
          context,
          coverUrl: coverUrl,
          movieNumber: hasMovieNumber ? movieNumber : null,
          selectionMode: selectionMode,
          isSelected: isSelected,
          onTap: selectionMode || !hasMovieNumber
              ? null
              : selection.tapHandler(
                  resource.recordId,
                  () => context.push(
                    AppPaths.movieDetail(movieNumber!, mobile: isMobile),
                    extra: isMobile ? null : desktopDownloadTasksPath,
                  ),
                ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (hasMovieNumber && !selectionMode)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(child: numberBadge),
                      SizedBox(width: spacing.xs),
                      MovieNumberCopyButton(movieNumber: movieNumber!),
                    ],
                  )
                else
                  numberBadge,
                AppStatusChip(
                  label: _availabilityLabel(resource, l10n),
                  palette: _availabilityPalette(resource.availability),
                  dense: true,
                ),
                if (resource.isBlacklisted)
                  AppBadge(
                    label: l10n.downloadResourceBlacklistedBadge,
                    tone: AppBadgeTone.error,
                    size: AppBadgeSize.compact,
                  ),
                if (resource.latestState != 'submitted')
                  AppBadge(
                    label: l10n.downloadResourceFailedOnlyBadge,
                    tone: AppBadgeTone.warning,
                    size: AppBadgeSize.compact,
                  ),
              ],
            ),
            SizedBox(height: spacing.xs),
            Text(
              resource.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.appText.bodyMid,
            ),
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppBadge(
                  label: resource.protocol.label(l10n),
                  tone: _protocolTone(resource.protocol),
                  size: AppBadgeSize.compact,
                ),
                for (final indexer in resource.indexerNames)
                  AppBadge(
                    label: downloadResourceIndexerLabel(indexer, l10n),
                    tone: indexer == 'manual'
                        ? AppBadgeTone.neutral
                        : AppBadgeTone.info,
                    size: AppBadgeSize.compact,
                  ),
              ],
            ),
            SizedBox(height: spacing.sm),
            AppInteractiveSurface(
              onTap: selectionMode
                  ? null
                  : () => showDownloadResourceLinkDialog(
                      context,
                      resource: resource,
                    ),
              focusRingRadius: context.appRadius.xsBorder,
              child: Text(
                resource.redownloadUri,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.captionMuted,
              ),
            ),
            if (protocolHint != null) ...[
              SizedBox(height: spacing.xs),
              Text(
                protocolHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: footnoteStyle,
              ),
            ],
            SizedBox(height: spacing.sm),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _clientFootnote(resource, l10n),
                        style: footnoteStyle,
                      ),
                      if (submittedAtLabel != null)
                        Text(
                          l10n.downloadResourceLastSubmittedAt(
                            submittedAtLabel,
                          ),
                          style: footnoteStyle,
                        ),
                    ],
                  ),
                ),
                if (!selectionMode) ...[
                  AppIconButton(
                    icon: const Icon(Icons.copy_rounded),
                    size: AppIconButtonSize.compact,
                    tooltip: l10n.downloadResourceCopyLink,
                    onPressed: () => copyDownloadResourceLink(
                      context,
                      resource.redownloadUri,
                    ),
                  ),
                  SizedBox(width: spacing.xs),
                  AppIconButton(
                    icon: const Icon(Icons.download_rounded),
                    size: AppIconButtonSize.compact,
                    tooltip: resource.isBlacklisted
                        ? l10n.downloadResourceBlacklistedTooltip
                        : l10n.downloadResourceRedownloadAction,
                    onPressed: isPending || resource.isBlacklisted
                        ? null
                        : () => _redownload(context),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _redownload(BuildContext context) async {
    final result = await showRedownloadResourceDialog(
      context,
      resource: resource,
      clients: clients,
    );
    if (result == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    showToast(
      result.response.created
          ? l10n.downloadSubmittedToClient(result.clientName)
          : l10n.downloadTaskAlreadyExists,
      tone: result.response.created ? AppToastTone.success : AppToastTone.info,
    );
  }

  Widget _buildCover(
    BuildContext context, {
    required String coverUrl,
    required String? movieNumber,
    required VoidCallback? onTap,
    required bool selectionMode,
    required bool isSelected,
  }) {
    final image = MaskedImage(
      url: coverUrl,
      fit: BoxFit.cover,
      alignment: Alignment.center,
    );
    final Widget content = onTap == null
        ? image
        : Semantics(
            button: true,
            label: AppLocalizations.of(
              context,
            ).downloadViewMovieDetails(movieNumber ?? ''),
            child: Material(
              color: Colors.transparent,
              child: AppInteractiveSurface(onTap: onTap, child: image),
            ),
          );
    if (!selectionMode) return content;
    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        Positioned(
          top: context.appSpacing.xs,
          left: context.appSpacing.xs,
          child: SelectionCheckBadge(isSelected: isSelected),
        ),
      ],
    );
  }

  String _availabilityLabel(
    DownloadResourceItemDto item,
    AppLocalizations l10n,
  ) {
    if (item.availability == DownloadResourceAvailability.available &&
        item.availableLibraryNames.isNotEmpty) {
      return l10n.downloadResourceAvailableInLibraries(
        item.availableLibraryNames.join(' / '),
      );
    }
    return item.availability.label(l10n);
  }

  AppStatusChipPalette _availabilityPalette(
    DownloadResourceAvailability availability,
  ) => switch (availability) {
    DownloadResourceAvailability.missing => AppStatusChipPalette.warning(
      icon: Icons.cloud_off_rounded,
    ),
    DownloadResourceAvailability.available => AppStatusChipPalette.success(
      icon: Icons.check_circle_outline_rounded,
    ),
    DownloadResourceAvailability.downloading => AppStatusChipPalette.info(
      icon: Icons.downloading_rounded,
    ),
  };

  AppBadgeTone _protocolTone(DownloadResourceProtocol protocol) =>
      switch (protocol) {
        DownloadResourceProtocol.ed2k => AppBadgeTone.primary,
        DownloadResourceProtocol.magnet => AppBadgeTone.success,
        DownloadResourceProtocol.torrentMagnet => AppBadgeTone.warning,
        DownloadResourceProtocol.http => AppBadgeTone.neutral,
      };

  String? _protocolHint(
    DownloadResourceProtocol protocol,
    AppLocalizations l10n,
  ) => switch (protocol) {
    DownloadResourceProtocol.torrentMagnet =>
      l10n.downloadResourceTorrentMagnetHint,
    DownloadResourceProtocol.http => l10n.downloadResourceHttpHint,
    DownloadResourceProtocol.ed2k || DownloadResourceProtocol.magnet => null,
  };

  String _clientFootnote(DownloadResourceItemDto item, AppLocalizations l10n) {
    final name = item.latestClientName;
    if (name == null || name.isEmpty) {
      return l10n.downloadResourceDeletedClientName(item.latestClientId);
    }
    final lib = item.latestLibraryName ?? '';
    if (lib.isEmpty) return name;
    return l10n.downloadResourceClientWithLibrary(name, lib);
  }
}
