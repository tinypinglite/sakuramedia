import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';

/// PornBox 首页的合集横滑区。
class VideoOverviewCollectionsSection extends ConsumerWidget {
  const VideoOverviewCollectionsSection({
    super.key,
    required this.mobile,
    required this.onViewAll,
    required this.onCollectionTap,
    this.onCreate,
  });

  final bool mobile;
  final VoidCallback onViewAll;
  final ValueChanged<VideoCollectionDto> onCollectionTap;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(videoCollectionsOverviewProvider);
    final collections = async.value ?? const <VideoCollectionDto>[];
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final create = onCreate;

    final header = Row(
      children: [
        Text(
          l10n.videoCollectionsTitle,
          style: mobile ? context.appText.title : context.appText.bodyBold,
        ),
        const Spacer(),
        if (collections.isNotEmpty)
          mobile
              ? AppGlassIconButton(
                  key: const Key('mobile-pornbox-view-all-collections-button'),
                  tooltip: l10n.videoViewAll,
                  icon: Icons.chevron_right_rounded,
                  onPressed: onViewAll,
                )
              : AppTextButton(
                  key: const Key('videos-view-all-collections-button'),
                  label: l10n.videoViewAll,
                  size: AppTextButtonSize.small,
                  trailingIcon: const Icon(Icons.chevron_right_rounded),
                  emphasis: AppTextButtonEmphasis.secondary,
                  onPressed: onViewAll,
                ),
        if (!mobile && create != null) ...[
          SizedBox(width: spacing.sm),
          AppGlassHeaderGroup(
            children: <Widget>[
              AppGlassHeaderButton(
                key: const Key('videos-create-collection-button'),
                icon: Icons.add_rounded,
                label: l10n.videoNewCollection,
                onTap: create,
              ),
            ],
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (mobile) SizedBox(height: spacing.sm),
        header,
        SizedBox(height: mobile ? spacing.md : spacing.sm),
        _buildRow(context, ref, async, collections),
        if (mobile) SizedBox(height: spacing.sm),
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<VideoCollectionDto>> async,
    List<VideoCollectionDto> collections,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    if (async.hasError && collections.isEmpty) {
      return CollectionHintBox.error(
        message: apiErrorMessage(
          async.error!,
          fallback: l10n.videoCollectionsLoadFailed,
          l10n: l10n,
        ),
        onRetry: ref.read(videoCollectionsOverviewProvider.notifier).refresh,
      );
    }
    final isLoading = async.isLoading && collections.isEmpty;
    final display = isLoading
        ? videoCollectionPlaceholders(count: 4)
        : collections;
    if (display.isEmpty) {
      return CollectionHintBox(message: l10n.videoCollectionsEmptyHint);
    }

    final cardWidth = mobile ? 156.0 : 210.0;
    final cardHeight = mobile ? 88.0 : cardWidth * 9 / 16;
    return AppSkeletonizer(
      enabled: isLoading,
      child: SizedBox(
        height: cardHeight,
        child: ListView.separated(
          key: Key(
            mobile
                ? 'mobile-pornbox-collections-row'
                : 'videos-collections-row',
          ),
          scrollDirection: Axis.horizontal,
          itemCount: display.length,
          separatorBuilder: (_, _) =>
              SizedBox(width: mobile ? spacing.sm : spacing.md),
          itemBuilder: (context, index) {
            final collection = display[index];
            final card = CollectionCard(
              key: mobile
                  ? Key('mobile-video-collection-card-${collection.id}')
                  : null,
              tapKey: Key('video-collection-card-tap-${collection.id}'),
              menuKey: Key('video-collection-more-${collection.id}'),
              title: collection.name,
              count: collection.itemCount,
              countIcon: Icons.video_collection_rounded,
              coverUrl: collection.coverImage?.origin,
              coverFit: BoxFit.contain,
              placeholderIcon: Icons.video_collection_outlined,
              coverBackdrop: mobile,
              onTap: () => onCollectionTap(collection),
            );
            return SizedBox(
              width: cardWidth,
              child: mobile
                  ? card
                  : Align(alignment: Alignment.topCenter, child: card),
            );
          },
        ),
      ),
    );
  }
}
