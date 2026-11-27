import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/format/media_technical.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/features/configuration/data/dto/media_library_dto.dart';
import 'package:sakuramedia/features/media/data/media_list_item_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_left_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 媒体行卡 / 组卡共用的单行元数据文案：`媒体库 · 大小 · 时长 · 分辨率`。
String buildMediaListItemMetaLabel(
  MediaListItemDto item, {
  required AppLocalizations l10n,
  MediaLibraryDto? library,
}) {
  final libraryName = library?.name.trim();
  final libraryLabel = libraryName != null && libraryName.isNotEmpty
      ? library!.name
      : item.libraryName?.trim().isNotEmpty == true
      ? item.libraryName!
      : item.libraryId == null
      ? l10n.mediaLibraryDeleted
      : l10n.mediaLibraryFallback(item.libraryId!);
  final resolution = item.resolution?.trim();
  return <String>[
    libraryLabel,
    formatFileSize(item.fileSizeBytes),
    if (item.durationSeconds > 0)
      formatMediaDurationLabel(item.durationSeconds, l10n: l10n),
    if (resolution != null && resolution.isNotEmpty) resolution,
  ].join(' · ');
}

/// 媒体行卡第二行技术摘要：`编码 · 码率 · 帧率`。
String? buildMediaListItemTechnicalLabel(
  MediaListItemDto item, {
  required AppLocalizations l10n,
}) {
  final info = item.technicalInfo;
  final parts = <String>[
    ?formatVideoCodecName(info?.codecName),
    ?formatVideoBitRate(info?.videoBitRate, info?.containerBitRate),
    ?formatVideoFrameRate(info?.frameRate),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// media 域通用封面缩略图：固定尺寸 + 占位/MaskedImage（不自带圆角，由外层卡片裁剪）。
class MediaCoverThumbnail extends StatelessWidget {
  const MediaCoverThumbnail({
    super.key,
    required this.url,
    required this.width,
    required this.height,
    this.fit = BoxFit.cover,
    this.placeholderKey,
    this.imageKey,
    this.placeholderBackground,
  });

  final String? url;
  final double width;
  final double height;
  final BoxFit fit;
  final Key? placeholderKey;
  final Key? imageKey;
  final Color? placeholderBackground;

  @override
  Widget build(BuildContext context) {
    final background = placeholderBackground ?? context.appColors.surfaceCard;
    final hasUrl = url != null && url!.isNotEmpty;
    return ColoredBox(
      color: background,
      child: SizedBox(
        width: width,
        height: height,
        child: hasUrl
            ? MaskedImage(key: imageKey, url: url!, fit: fit)
            : DecoratedBox(
                key: placeholderKey,
                decoration: BoxDecoration(color: background),
                child: Icon(
                  Icons.movie_creation_outlined,
                  size: context.appComponentTokens.iconSize2xl,
                  color: context.appTextPalette.muted,
                ),
              ),
      ),
    );
  }
}

/// 媒体文件的单行标签展示；[maxTags] 为 null 时展示全部，超出时追加溢出徽标。
class MediaTagsLine extends StatelessWidget {
  const MediaTagsLine({
    super.key,
    required this.item,
    this.keyPrefix,
    this.maxTags,
  });

  final MediaListItemDto item;
  final String? keyPrefix;
  final int? maxTags;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visibleTags = maxTags == null
        ? item.tags
        : item.tags.take(maxTags!).toList(growable: false);
    final overflow = item.tags.length - visibleTags.length;
    final tagsKey = keyPrefix == null
        ? '${item.id}-media-tags'
        : '$keyPrefix-media-tags-${item.id}';
    return SingleChildScrollView(
      key: Key(tagsKey),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (item.isMediaTagsManuallyManaged)
            Padding(
              padding: EdgeInsetsDirectional.only(end: context.appSpacing.xs),
              child: AppBadge(
                label: l10n.mediaListTagsManualBadge,
                tone: AppBadgeTone.primary,
                size: AppBadgeSize.compact,
              ),
            ),
          for (final tag in visibleTags)
            Padding(
              padding: EdgeInsetsDirectional.only(end: context.appSpacing.xs),
              child: AppBadge(
                label: tag.name,
                tone: AppBadgeTone.neutral,
                size: AppBadgeSize.compact,
              ),
            ),
          if (overflow > 0)
            AppBadge(
              label: l10n.mediaListTagsOverflow(overflow),
              tone: AppBadgeTone.neutral,
              size: AppBadgeSize.compact,
            ),
        ],
      ),
    );
  }
}

/// [MediaListItemCard] 行尾动作配置（桌面平铺图标 / 移动收进「更多」操作表）。
class MediaListItemActions {
  const MediaListItemActions({
    this.onDelete,
    this.isDeleting = false,
    this.canDelete = true,
    this.onTransfer,
    this.isTransferring = false,
    this.canTransfer = true,
    this.onRetryThumbnails,
    this.isRetryingThumbnails = false,
    this.canRetryThumbnails = true,
    this.retryThumbnailsLabel,
    this.onOpenActions,
    this.onEditTags,
  });

  final VoidCallback? onDelete;
  final bool isDeleting;
  final bool canDelete;
  final VoidCallback? onTransfer;
  final bool isTransferring;
  final bool canTransfer;
  final VoidCallback? onRetryThumbnails;
  final bool isRetryingThumbnails;
  final bool canRetryThumbnails;
  final String? retryThumbnailsLabel;
  final VoidCallback? onOpenActions;
  final VoidCallback? onEditTags;
}

/// 单条媒体的统一展示卡，供媒体列表和失效媒体列表复用。
///
/// 封面贴左整高（桌面 16:9 宽图 / 移动窄竖图）；单项动作在桌面端平铺图标，
/// 移动端传入 [MediaListItemActions.onOpenActions] 时收进右下角「更多」按钮。
class MediaListItemCard extends StatelessWidget {
  const MediaListItemCard({
    super.key,
    required this.keyPrefix,
    required this.item,
    required this.mobile,
    this.library,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.actions = const MediaListItemActions(),
    this.showUpdatedAt = false,
    this.statusMessage,
  });

  final String keyPrefix;
  final MediaListItemDto item;
  final bool mobile;
  final MediaLibraryDto? library;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final MediaListItemActions actions;
  final bool showUpdatedAt;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final width = tokens.listRowCoverWidth;
    final height = tokens.listRowCoverHeight;
    final coverFit = mobile
        ? (item.usesThinCover ? BoxFit.cover : BoxFit.contain)
        : (item.hasWideCover ? BoxFit.cover : BoxFit.contain);

    return AppLeftCoverCard(
      key: Key('$keyPrefix-row-${item.id}'),
      coverWidth: width,
      bodyMinHeight: height,
      bodyPadding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      selected: selected,
      onTap: onTap,
      onLongPress: mobile ? onLongPress : null,
      cover: MediaCoverThumbnail(
        url: mobile ? item.preferredCoverUrl : item.wideCoverUrl,
        width: width,
        height: height,
        fit: coverFit,
        placeholderKey: Key('$keyPrefix-cover-placeholder-${item.id}'),
        imageKey: Key('$keyPrefix-cover-${item.id}'),
        placeholderBackground: context.appColors.surfaceMuted,
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final subtitle = item.displaySubtitle;
    final technicalLabel = buildMediaListItemTechnicalLabel(item, l10n: l10n);
    final rowActions = mobile && actions.onOpenActions != null
        ? _buildMobileActions(l10n)
        : _buildInlineActions(context, l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHeading(context, l10n),
        if (subtitle != null) ...[
          SizedBox(height: spacing.xs),
          Text(
            subtitle,
            maxLines: mobile ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: context.appText.caption,
          ),
        ],
        SizedBox(height: spacing.sm),
        Text(
          buildMediaListItemMetaLabel(item, l10n: l10n, library: library),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.appText.captionMuted,
        ),
        if (technicalLabel != null) ...[
          SizedBox(height: spacing.xs),
          Text(
            technicalLabel,
            key: Key('$keyPrefix-row-tech-${item.id}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionMuted,
          ),
        ],
        if (statusMessage != null) ...[
          SizedBox(height: spacing.xs),
          Text(
            statusMessage!,
            key: Key('$keyPrefix-reason-${item.id}'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionError,
          ),
        ],
        if (item.isJav &&
            (item.tags.isNotEmpty || item.isMediaTagsManuallyManaged)) ...[
          SizedBox(height: spacing.xs),
          MediaTagsLine(item: item, maxTags: 3),
        ],
        SizedBox(height: spacing.xs),
        _buildPathLine(context, l10n, trailing: mobile ? null : rowActions),
        if (mobile && rowActions != null) ...[
          SizedBox(height: spacing.sm),
          Align(alignment: AlignmentDirectional.centerEnd, child: rowActions),
        ],
      ],
    );
  }

  Widget _buildHeading(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return Row(
      children: [
        Flexible(
          child: Text(
            item.displayHeading(l10n),
            key: Key('$keyPrefix-row-heading-${item.id}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.subtitle,
          ),
        ),
        if (item.kind == MediaListItemKind.video) ...[
          SizedBox(width: spacing.sm),
          AppBadge(
            label: item.kind.labelWith(l10n: l10n),
            tone: AppBadgeTone.neutral,
            size: AppBadgeSize.compact,
          ),
        ],
        if (!item.valid) ...[
          SizedBox(width: spacing.sm),
          AppStatusChip(
            label: l10n.mediaListInvalidBadge,
            palette: AppStatusChipPalette.error(
              icon: Icons.broken_image_outlined,
            ),
            dense: true,
          ),
        ],
      ],
    );
  }

  Widget _buildPathLine(
    BuildContext context,
    AppLocalizations l10n, {
    Widget? trailing,
  }) {
    final spacing = context.appSpacing;
    final mutedStyle = context.appText.captionMuted;
    final updatedLabel = showUpdatedAt && item.updatedAt != null
        ? formatUpdatedAtLabel(item.updatedAt)
        : null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.folder_open_outlined,
          size: context.appComponentTokens.iconSize3xs,
          color: context.appTextPalette.muted,
        ),
        SizedBox(width: spacing.xs),
        Expanded(
          child: Text(
            item.fileName,
            key: Key('$keyPrefix-row-path-${item.id}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: mutedStyle,
          ),
        ),
        if (updatedLabel != null) ...[
          SizedBox(width: spacing.md),
          Text(
            l10n.mediaListUpdatedAt(updatedLabel),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: mutedStyle,
          ),
        ],
        if (trailing != null) ...[SizedBox(width: spacing.sm), trailing],
      ],
    );
  }

  Widget? _buildInlineActions(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final retryLabel =
        actions.retryThumbnailsLabel ?? l10n.mediaListActionRetryThumbnails;
    final widgets = <Widget>[
      if (actions.onEditTags != null)
        AppIconButton(
          key: Key('$keyPrefix-edit-tags-${item.id}'),
          icon: const Icon(Icons.sell_outlined),
          size: AppIconButtonSize.compact,
          tooltip: l10n.mediaListTagsEdit,
          semanticLabel: l10n.mediaListTagsEdit,
          onPressed: actions.onEditTags,
        ),
      if (actions.onRetryThumbnails != null)
        actions.isRetryingThumbnails
            ? const AppInlineSpinner()
            : AppIconButton(
                key: Key('$keyPrefix-retry-thumbnails-${item.id}'),
                icon: const Icon(Icons.refresh_rounded),
                tooltip: retryLabel,
                semanticLabel: retryLabel,
                onPressed: actions.canRetryThumbnails
                    ? actions.onRetryThumbnails
                    : null,
              ),
      if (actions.onTransfer != null)
        actions.isTransferring
            ? const AppInlineSpinner()
            : AppIconButton(
                key: Key('$keyPrefix-transfer-${item.id}'),
                icon: const Icon(Icons.drive_file_move_outline),
                size: AppIconButtonSize.compact,
                tooltip: l10n.mediaListActionTransfer,
                semanticLabel: l10n.mediaListActionTransferToLibrary,
                onPressed: actions.canTransfer ? actions.onTransfer : null,
              ),
      if (actions.onDelete != null)
        actions.isDeleting
            ? const AppInlineSpinner()
            : AppIconButton(
                key: Key('$keyPrefix-delete-${item.id}'),
                icon: const Icon(Icons.delete_outline_rounded),
                size: AppIconButtonSize.compact,
                iconColor: context.appTextPalette.error,
                tooltip: l10n.commonDelete,
                semanticLabel: l10n.commonDelete,
                onPressed: actions.canDelete ? actions.onDelete : null,
              ),
    ];
    if (widgets.isEmpty) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < widgets.length; index += 1) ...[
          if (index > 0) SizedBox(width: spacing.xs),
          widgets[index],
        ],
      ],
    );
  }

  Widget _buildMobileActions(AppLocalizations l10n) {
    if (actions.isDeleting ||
        actions.isTransferring ||
        actions.isRetryingThumbnails) {
      return const AppInlineSpinner();
    }
    final hasAvailableAction =
        (actions.onRetryThumbnails != null && actions.canRetryThumbnails) ||
        actions.onEditTags != null ||
        actions.canDelete ||
        actions.canTransfer;
    return AppIconButton(
      key: Key('$keyPrefix-row-actions-${item.id}'),
      icon: const Icon(Icons.more_horiz_rounded),
      size: AppIconButtonSize.compact,
      tooltip: l10n.mediaListActionMore,
      semanticLabel: l10n.mediaListActionMore,
      onPressed: hasAvailableAction ? actions.onOpenActions : null,
    );
  }
}
