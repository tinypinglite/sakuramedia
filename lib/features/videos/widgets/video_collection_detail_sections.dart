import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collection_detail_provider.dart';
import 'package:sakuramedia/features/videos/providers/video_summary_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';

/// 移动端视频合集详情顶部的 16:9 封面横幅（标题、简介与全集连播入口）。
class VideoCollectionMobileHero extends StatelessWidget {
  const VideoCollectionMobileHero({
    super.key,
    required this.collection,
    required this.canPlay,
    required this.onPlayAll,
  });

  final VideoCollectionDto collection;
  final bool canPlay;
  final VoidCallback onPlayAll;

  @override
  Widget build(BuildContext context) {
    final description = collection.description.trim();
    final coverUrl = collection.coverImage?.origin;
    final spacing = context.appSpacing;
    final overlay = context.appColors.mediaOverlayStrong;

    return ClipRRect(
      borderRadius: context.appRadius.lgBorder,
      child: AspectRatio(
        aspectRatio: kVideoFallbackCoverAspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: context.appColors.surfaceMuted),
            if (coverUrl != null && coverUrl.isNotEmpty)
              MaskedImage(url: coverUrl, fit: BoxFit.cover)
            else
              Center(
                child: Icon(
                  Icons.video_collection_outlined,
                  size: context.appComponentTokens.iconSizeXl,
                  color: context.appTextPalette.muted,
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    overlay.withValues(alpha: 0.08),
                    overlay.withValues(alpha: 0.18),
                    overlay.withValues(alpha: 0.9),
                  ],
                  stops: const <double>[0, 0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: spacing.lg,
              right: spacing.md,
              bottom: spacing.md,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          collection.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.display.copyWith(
                            color: context.appTextPalette.onMedia,
                            height: 1.08,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          SizedBox(height: spacing.xs),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.appText.caption.copyWith(
                              color: context.appTextPalette.onMedia.withValues(
                                alpha: 0.78,
                              ),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: spacing.md),
                  AppGlassIconButton(
                    tooltip: AppLocalizations.of(context).videoPlayAll,
                    icon: Icons.play_arrow_rounded,
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    size: 48,
                    iconSize: 26,
                    prominent: true,
                    onPressed: canPlay ? onPlayAll : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 视频合集详情页的双端列表顶栏：排序、计数、连播全部与进入多选。
class VideoCollectionListHeader extends StatelessWidget {
  const VideoCollectionListHeader({
    super.key,
    required this.mobile,
    required this.state,
    required this.onSortChanged,
    required this.onRetrySort,
    required this.onPlayAll,
    required this.onEnterSelection,
  });

  final bool mobile;
  final VideoCollectionDetailState state;
  final void Function(VideoSortField? field, SortDirection? direction)
  onSortChanged;
  final VoidCallback onRetrySort;
  final VoidCallback onPlayAll;
  final VoidCallback onEnterSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final itemCount = state.collection.itemCount == 0
        ? state.items.length
        : state.collection.itemCount;
    final countLabel = l10n.videoCollectionVideoCount(itemCount);
    final sortButton = AppSortMenuButton<VideoSortField>(
      fields: VideoSortField.values,
      selectedField: state.sort.field,
      fieldLabelBuilder: (value) => value.labelWith(l10n),
      selectedDirection: state.sort.direction,
      onSortChanged: (field, direction, fieldChanged) =>
          onSortChanged(field, fieldChanged ? null : direction),
      defaultOptionLabel: l10n.widgetVideoSortManual,
      directionVisibleWhen: (field) => field != null,
      useDrawer: mobile,
      glassGrouped: !mobile,
    );

    if (mobile) {
      return AppMobileListHeader(
        leading: AppMobileHeaderText(countLabel: countLabel),
        actions: <Widget>[
          sortButton,
          if (state.items.isNotEmpty)
            AppGlassIconButton(
              tooltip: l10n.videoPlayAll,
              icon: Icons.play_arrow_rounded,
              onPressed: onPlayAll,
            ),
          AppGlassIconButton(
            tooltip: l10n.videoSelect,
            icon: Icons.check_circle_outline,
            onPressed: onEnterSelection,
          ),
        ],
        filterUpdate: state.filterUpdate,
        hasPreviousFilterItems: state.items.isNotEmpty,
        onRetryFilter: onRetrySort,
      );
    }

    final collection = state.collection;
    return AppGlassListHeader(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Tooltip(
            message: collection.name,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.appLayoutTokens.filterFieldWidthXl,
              ),
              child: Text(
                collection.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.title,
              ),
            ),
          ),
          SizedBox(width: context.appSpacing.md),
          AppGlassHeaderGroup(
            children: <Widget>[
              sortButton,
              AppGlassHeaderText(label: countLabel),
            ],
          ),
        ],
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          AppGlassHeaderButton(
            icon: Icons.play_arrow_rounded,
            label: l10n.videoPlayAll,
            enabled: state.items.isNotEmpty,
            onTap: onPlayAll,
            foregroundColor: Theme.of(context).colorScheme.primary,
          ),
          AppGlassHeaderButton(
            icon: Icons.check_circle_outline,
            label: l10n.videoSelect,
            onTap: onEnterSelection,
          ),
        ],
      ),
      filterUpdate: state.filterUpdate,
      hasPreviousFilterItems: state.items.isNotEmpty,
      onRetryFilter: onRetrySort,
    );
  }
}
