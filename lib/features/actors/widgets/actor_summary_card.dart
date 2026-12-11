import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_bottom_shade.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 女优相关加载态占位数据：供 `AppSkeletonizer` 渲染与真实卡片同形的骨架。
List<ActorListItemDto> actorListItemPlaceholders({int count = 8}) {
  return List<ActorListItemDto>.generate(
    count,
    (index) => ActorListItemDto(
      id: -1 - index,
      name: BoneMock.words(2),
      aliasName: '',
      profileImage: null,
      isSubscribed: false,
    ),
  );
}

ActorDetailDto actorDetailPlaceholder() {
  return ActorDetailDto(summary: actorListItemPlaceholders(count: 1).single);
}

ActorFilterOptionsDto actorFilterOptionsPlaceholder() {
  return const ActorFilterOptionsDto(
    age: ActorFilterRangeDto(min: 20, max: 40, populatedCount: 6),
    heightCm: ActorFilterRangeDto(min: 150, max: 175, populatedCount: 6),
    cups: <ActorCupFilterOptionDto>[
      ActorCupFilterOptionDto(value: 'A', count: 12),
      ActorCupFilterOptionDto(value: 'B', count: 12),
      ActorCupFilterOptionDto(value: 'C', count: 12),
      ActorCupFilterOptionDto(value: 'D', count: 12),
      ActorCupFilterOptionDto(value: 'E', count: 12),
      ActorCupFilterOptionDto(value: 'F', count: 12),
    ],
  );
}

class ActorAvatar extends StatelessWidget {
  const ActorAvatar({super.key, required this.imageUrl, required this.size});

  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;

    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: hasImage
            ? MaskedImage(
                url: imageUrl!,
                fit: BoxFit.cover,
                placeholderBuilder: _buildPlaceholder,
                errorBuilder: (context, error, stackTrace) =>
                    _buildPlaceholder(context),
              )
            : _buildPlaceholder(context),
      ),
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: context.appColors.surfaceMuted),
      child: Icon(
        Icons.person_outline_rounded,
        color: context.appTextPalette.muted,
      ),
    );
  }
}

/// 女优摘要卡：整卡即封面，右上影片数胶囊、左下姓名与身材资料、右下常驻订阅按钮；无悬停面板。
class ActorSummaryCard extends StatelessWidget {
  const ActorSummaryCard({
    super.key,
    required this.actor,
    this.onTap,
    this.onLongPress,
    this.onSubscriptionTap,
    this.isSubscriptionUpdating = false,
    this.selection,
  });

  final ActorListItemDto actor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSubscriptionTap;
  final bool isSubscriptionUpdating;
  final ({bool selected, VoidCallback? onToggle})? selection;

  @override
  Widget build(BuildContext context) {
    final componentTokens = context.appComponentTokens;
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final selection = this.selection;
    final selectionMode = selection != null;
    final isSelected = selection?.selected ?? false;
    final showSubscribeButton =
        !selectionMode && (onSubscriptionTap != null || actor.isSubscribed);
    final topInset = spacing.xs + spacing.xs / 2;

    final imageUrl = actor.profileImage?.origin;
    final cover = imageUrl == null || imageUrl.isEmpty
        ? ColoredBox(color: context.appColors.surfaceMuted)
        : MaskedImage(url: imageUrl, fit: BoxFit.cover);
    final card = AppCoverCard(
      coverAspectRatio: componentTokens.movieCardAspectRatio,
      hoverEnabled: !selectionMode,
      selectionMode: selectionMode,
      isSelected: isSelected,
      cover: cover,
      overlays: <Widget>[
        const Positioned.fill(
          child: AppCoverBottomShade(stops: [0.36, 0.64, 1]),
        ),
        Positioned(
          top: topInset,
          right: topInset,
          child: IgnorePointer(
            child: AppMediaBadge(
              label: formatAppCompactCount(actor.movieCount),
              leading: const Icon(Icons.movie_outlined),
              height: componentTokens.movieCardOverlayPillHeight,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.xs + spacing.xs / 2,
              ),
            ),
          ),
        ),
        Positioned(
          left: spacing.md,
          right: showSubscribeButton
              ? componentTokens.subscriptionHeartHitSize
              : spacing.md,
          bottom: spacing.sm,
          child: _buildBottomInfo(context),
        ),
        if (showSubscribeButton)
          Positioned(
            right: 0,
            bottom: 0,
            child: MovieCardSubscribeButton(
              isSubscribed: actor.isSubscribed,
              isUpdating: isSubscriptionUpdating,
              tooltip: actor.isSubscribed
                  ? l10n.widgetActorUnsubscribe
                  : l10n.widgetActorSubscribe,
              onTap: onSubscriptionTap,
            ),
          ),
      ],
    );

    final effectiveTap = selection != null ? selection.onToggle : onTap;
    if (effectiveTap == null && onLongPress == null) {
      return card;
    }
    return AppInteractiveSurface(
      onTap: effectiveTap,
      onLongPress: onLongPress,
      child: card,
    );
  }

  Widget _buildBottomInfo(BuildContext context) {
    final spacing = context.appSpacing;
    final componentTokens = context.appComponentTokens;
    final l10n = AppLocalizations.of(context);
    final profileLine = _formatActorProfileLine(actor, l10n);
    final measurementsLine = _formatActorMeasurementsLine(actor);

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: componentTokens.movieCardSubscribeButtonSize,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Tooltip(
            message: actor.displayName,
            waitDuration: const Duration(milliseconds: 300),
            child: Text(
              actor.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: resolveCoverOverlayTextStyle(
                context,
                base: context.appText.captionStrong,
              ),
            ),
          ),
          if (profileLine != null) ...<Widget>[
            SizedBox(height: spacing.xs / 2),
            Text(
              profileLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: resolveCoverOverlayTextStyle(
                context,
                base: context.appText.micro,
                opacity: 0.88,
              ),
            ),
          ],
          if (measurementsLine != null) ...<Widget>[
            SizedBox(height: spacing.xs / 2),
            Text(
              measurementsLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: resolveCoverOverlayTextStyle(
                context,
                base: context.appText.micro,
                opacity: 0.72,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String? _formatActorProfileLine(ActorListItemDto actor, AppLocalizations l10n) {
  final parts = <String>[
    if (actor.age case final age?) l10n.widgetActorAgeValue(age),
    if (actor.heightCm case final heightCm?) '${heightCm}cm',
    if (actor.cup case final cup? when cup.isNotEmpty)
      l10n.widgetActorCupValue(cup),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

String? _formatActorMeasurementsLine(ActorListItemDto actor) {
  final parts = <String>[
    if (actor.bustCm case final bust?) 'B$bust',
    if (actor.waistCm case final waist?) 'W$waist',
    if (actor.hipsCm case final hips?) 'H$hips',
  ];
  return parts.isEmpty ? null : parts.join(' ');
}

/// 累计分页女优列表使用的 Sliver 网格版本。
class ActorSummarySliver extends StatelessWidget {
  const ActorSummarySliver({
    super.key,
    required this.items,
    this.errorMessage,
    this.onErrorRetry,
    this.onActorTap,
    this.onActorLongPress,
    this.onActorSubscriptionTap,
    this.isActorSubscriptionUpdating,
    this.selectionMode = false,
    this.isActorSelected,
    this.onActorSelectToggle,
    this.emptyMessage,
  });

  final List<ActorListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final ValueChanged<ActorListItemDto>? onActorTap;
  final ValueChanged<ActorListItemDto>? onActorLongPress;
  final ValueChanged<ActorListItemDto>? onActorSubscriptionTap;
  final bool Function(ActorListItemDto actor)? isActorSubscriptionUpdating;
  final bool selectionMode;
  final bool Function(ActorListItemDto actor)? isActorSelected;
  final ValueChanged<ActorListItemDto>? onActorSelectToggle;
  final String? emptyMessage;

  @override
  Widget build(BuildContext context) {
    return AppAdaptiveCardSliver<ActorListItemDto>(
      items: items,
      errorMessage: errorMessage,
      onErrorRetry: onErrorRetry,
      emptyMessage:
          emptyMessage ?? AppLocalizations.of(context).widgetActorEmptyList,
      itemBuilder: (context, actor, index) => ActorSummaryCard(
        key: ValueKey<int>(actor.id),
        actor: actor,
        onTap: onActorTap == null ? null : () => onActorTap!(actor),
        onLongPress: onActorLongPress == null
            ? null
            : () => onActorLongPress!(actor),
        onSubscriptionTap: onActorSubscriptionTap == null
            ? null
            : () => onActorSubscriptionTap!(actor),
        isSubscriptionUpdating:
            isActorSubscriptionUpdating?.call(actor) ?? false,
        selection: selectionMode
            ? (
                selected: isActorSelected?.call(actor) ?? false,
                onToggle: onActorSelectToggle == null
                    ? null
                    : () => onActorSelectToggle!(actor),
              )
            : null,
      ),
    );
  }
}
