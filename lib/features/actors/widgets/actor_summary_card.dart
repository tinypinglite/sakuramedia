import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_bottom_shade.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';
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
    growable: false,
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
  const ActorAvatar({
    super.key,
    required this.imageUrl,
    required this.size,
    this.placeholderKey,
  });

  final String? imageUrl;
  final double size;
  final Key? placeholderKey;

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
      key: placeholderKey,
      decoration: BoxDecoration(color: context.appColors.surfaceMuted),
      child: Icon(
        Icons.person_outline_rounded,
        color: context.appTextPalette.muted,
      ),
    );
  }
}

/// 女优摘要卡：竖版海报 + 底部渐变姓名；桌面悬停渐显姓名、资料与订阅动作。
class ActorSummaryCard extends StatelessWidget {
  const ActorSummaryCard({
    super.key,
    required this.actor,
    this.onTap,
    this.onSubscriptionTap,
    this.isSubscriptionUpdating = false,
  });

  final ActorListItemDto actor;
  final VoidCallback? onTap;
  final VoidCallback? onSubscriptionTap;
  final bool isSubscriptionUpdating;

  @override
  Widget build(BuildContext context) {
    final componentTokens = context.appComponentTokens;
    final spacing = context.appSpacing;

    final card = AppCoverCard(
      key: Key('actor-summary-card-${actor.id}'),
      coverAspectRatio: componentTokens.movieCardAspectRatio,
      cover: _ActorPoster(actor: actor),
      collapsedOverlay: _buildCollapsedOverlay(context),
      infoBuilder: _buildHoverInfo,
    );

    return Stack(
      children: [
        AppInteractiveSurface(onTap: onTap, child: card),
        Positioned(
          top: spacing.xs,
          left: spacing.xs,
          child: SubscriptionHeartBadge(
            key: Key('actor-summary-card-subscription-${actor.id}'),
            loadingKey: Key(
              'actor-summary-card-subscription-loading-${actor.id}',
            ),
            isSubscribed: actor.isSubscribed,
            isUpdating: isSubscriptionUpdating,
            onTap: onSubscriptionTap,
          ),
        ),
      ],
    );
  }

  Widget _buildCollapsedOverlay(BuildContext context) {
    final spacing = context.appSpacing;
    return Stack(
      fit: StackFit.expand,
      children: [
        const AppCoverBottomShade(stops: [0.42, 0.7, 1]),
        Positioned(
          left: spacing.md,
          right: spacing.md,
          bottom: spacing.md,
          child: Tooltip(
            message: actor.displayName,
            waitDuration: const Duration(milliseconds: 300),
            child: Text(
              actor.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: resolveCoverOverlayTextStyle(
                context,
                base: context.appText.caption,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHoverInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCoverHoverPanel(
      info: AppCoverHoverInfoRow(label: actor.displayName),
      details: _buildHoverStats(context),
      actions: [
        if (onSubscriptionTap != null)
          AppCoverHoverActionButton(
            key: Key('actor-summary-card-subscription-action-${actor.id}'),
            icon: actor.isSubscribed
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            tooltip: actor.isSubscribed
                ? l10n.widgetActorUnsubscribe
                : l10n.widgetActorSubscribe,
            onTap: isSubscriptionUpdating ? null : onSubscriptionTap,
          ),
      ],
    );
  }

  Widget _buildHoverStats(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final valueStyle = resolveCoverOverlayTextStyle(
      context,
      base: context.appText.micro,
    );
    final labelStyle = resolveCoverOverlayTextStyle(
      context,
      base: context.appText.micro,
      opacity: 0.6,
    );
    final birthday = actor.birthday;
    final stats = <(String, String)>[
      (l10n.widgetActorMovieCountLabel, formatAppCount(actor.movieCount)),
      if (actor.age != null)
        (l10n.widgetActorAgeLabel, l10n.widgetActorAgeValue(actor.age!)),
      if (birthday != null)
        (
          l10n.widgetActorBirthdayLabel,
          l10n.widgetActorBirthdayValue(birthday.year, birthday.month),
        ),
      if (actor.heightCm != null)
        (l10n.widgetActorHeightLabel, '${actor.heightCm} cm'),
      if (actor.bustCm != null)
        (l10n.widgetActorBustLabel, '${actor.bustCm} cm'),
      if (actor.waistCm != null)
        (l10n.widgetActorWaistLabel, '${actor.waistCm} cm'),
      if (actor.hipsCm != null)
        (l10n.widgetActorHipsLabel, '${actor.hipsCm} cm'),
      if (actor.cup != null) (l10n.widgetActorCupLabel, actor.cup!),
    ];
    return Wrap(
      spacing: spacing.lg,
      runSpacing: spacing.xs,
      children: [
        for (final (label, value) in stats)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '$label ', style: labelStyle),
                TextSpan(text: value),
              ],
            ),
            style: valueStyle,
          ),
      ],
    );
  }
}

class _ActorPoster extends StatelessWidget {
  const _ActorPoster({required this.actor});

  final ActorListItemDto actor;

  @override
  Widget build(BuildContext context) {
    final imageUrl = actor.profileImage?.origin;
    if (imageUrl == null || imageUrl.isEmpty) {
      return ColoredBox(
        key: Key('actor-summary-card-placeholder-${actor.id}'),
        color: context.appColors.surfaceMuted,
      );
    }
    return MaskedImage(url: imageUrl, fit: BoxFit.cover);
  }
}

/// 累计分页女优列表使用的 Sliver 网格版本。
class ActorSummarySliver extends StatelessWidget {
  const ActorSummarySliver({
    super.key,
    required this.items,
    this.errorMessage,
    this.onErrorRetry,
    this.onActorTap,
    this.onActorSubscriptionTap,
    this.isActorSubscriptionUpdating,
    this.emptyMessage,
  });

  final List<ActorListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;
  final ValueChanged<ActorListItemDto>? onActorTap;
  final ValueChanged<ActorListItemDto>? onActorSubscriptionTap;
  final bool Function(ActorListItemDto actor)? isActorSubscriptionUpdating;
  final String? emptyMessage;

  @override
  Widget build(BuildContext context) {
    return AppAdaptiveCardSliver<ActorListItemDto>(
      gridKey: const Key('actor-summary-grid'),
      items: items,
      errorMessage: errorMessage,
      onErrorRetry: onErrorRetry,
      emptyMessage:
          emptyMessage ?? AppLocalizations.of(context).widgetActorEmptyList,
      itemBuilder: (context, actor, index) => ActorSummaryCard(
        actor: actor,
        onTap: onActorTap == null ? null : () => onActorTap!(actor),
        onSubscriptionTap: onActorSubscriptionTap == null
            ? null
            : () => onActorSubscriptionTap!(actor),
        isSubscriptionUpdating:
            isActorSubscriptionUpdating?.call(actor) ?? false,
      ),
    );
  }
}
