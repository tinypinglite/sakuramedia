import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/home/providers/taste_profile_provider.dart';
import 'package:sakuramedia/features/home/widgets/taste_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 发现页「观影偏好」区块：标签画像 + 可能想关注的女优。
class TasteProfileSection extends ConsumerWidget {
  const TasteProfileSection({
    super.key,
    required this.onTagTap,
    required this.onActorTap,
  });

  final ValueChanged<int> onTagTap;
  final ValueChanged<int> onActorTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profileAsync = ref.watch(tasteProfileProvider);
    final profile = profileAsync.value;
    if (profileAsync.isLoading && profile == null) {
      return _buildSkeleton(context);
    }
    if (profile == null) {
      if (profileAsync.hasError) {
        return AppInlineErrorBanner(
          key: const Key('taste-profile-error'),
          message: l10n.errorTasteProfileLoadFailed,
          retryKey: const Key('taste-profile-retry'),
          onRetry: () async {
            await ref.read(tasteProfileProvider.notifier).refresh();
          },
        );
      }
      return const SizedBox.shrink();
    }
    if (profile.sampleMovieCount < 2 || !profile.hasContent) {
      return const SizedBox.shrink();
    }

    final unsubscribed = profile.unsubscribedActresses;
    final hasRecommendations = unsubscribed.isNotEmpty;
    final actresses = hasRecommendations
        ? unsubscribed
        : profile.subscribedActresses;
    final updatingActorIds = ref.watch(actorSubscriptionToggleProvider);
    return TasteEntrance(
      child: _TastePanelContent(
        key: const Key('taste-profile-panel'),
        sampleMovieCount: profile.sampleMovieCount,
        tags: profile.tags.take(8).toList(growable: false),
        actresses: actresses.take(6).toList(growable: false),
        actressTitle: hasRecommendations
            ? l10n.discoveryTasteSuggestedActors
            : l10n.discoveryTasteFrequentActors,
        onTagTap: onTagTap,
        onActorTap: onActorTap,
        onFollowTap: (entry) => toggleActorSubscriptionWithFeedback(
          context,
          ref,
          actorId: entry.actor.id,
          isSubscribed: entry.actor.isSubscribed,
        ),
        isFollowUpdating: (entry) => updatingActorIds.contains(entry.actor.id),
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final placeholderActors = actorListItemPlaceholders(count: 5);
    return AppSkeletonizer(
      enabled: true,
      child: _TastePanelContent(
        key: const Key('taste-profile-panel-skeleton'),
        sampleMovieCount: 0,
        tags: List<TasteProfileTagDto>.generate(
          6,
          (index) => TasteProfileTagDto(
            tagId: -1 - index,
            name: BoneMock.words(2),
            matchedMovieCount: 0,
          ),
          growable: false,
        ),
        actresses: placeholderActors
            .map(
              (actor) =>
                  TasteProfileActressDto(actor: actor, matchedMovieCount: 0),
            )
            .toList(growable: false),
        actressTitle: AppLocalizations.of(
          context,
        ).discoveryTasteSuggestedActors,
        onTagTap: null,
        onActorTap: null,
        onFollowTap: null,
        isFollowUpdating: (_) => false,
      ),
    );
  }
}

class _TastePanelContent extends StatelessWidget {
  const _TastePanelContent({
    super.key,
    required this.sampleMovieCount,
    required this.tags,
    required this.actresses,
    required this.actressTitle,
    required this.onTagTap,
    required this.onActorTap,
    required this.onFollowTap,
    required this.isFollowUpdating,
  });

  final int sampleMovieCount;
  final List<TasteProfileTagDto> tags;
  final List<TasteProfileActressDto> actresses;
  final String actressTitle;
  final ValueChanged<int>? onTagTap;
  final ValueChanged<int>? onActorTap;
  final ValueChanged<TasteProfileActressDto>? onFollowTap;
  final bool Function(TasteProfileActressDto entry) isFollowUpdating;

  @override
  Widget build(BuildContext context) {
    final tagsBlock = _TasteTagsBlock(tags: tags, onTagTap: onTagTap);
    final actressesBlock = TasteActressSection(
      title: actressTitle,
      entries: actresses,
      onActorTap: onActorTap == null
          ? null
          : (entry) => onActorTap!(entry.actor.id),
      onFollowTap: onFollowTap,
      isFollowUpdating: isFollowUpdating,
    );

    final Widget body;
    if (tags.isEmpty) {
      body = actressesBlock;
    } else if (actresses.isEmpty) {
      body = tagsBlock;
    } else {
      body = TasteSplitLayout(
        primaryFlex: 3,
        primary: tagsBlock,
        secondaryFlex: 2,
        secondary: actressesBlock,
      );
    }

    return TastePanel(
      title: AppLocalizations.of(context).discoveryTasteTitle,
      icon: Icons.auto_awesome_rounded,
      sampleMovieCount: sampleMovieCount,
      child: body,
    );
  }
}

class _TasteTagsBlock extends StatelessWidget {
  const _TasteTagsBlock({required this.tags, required this.onTagTap});

  final List<TasteProfileTagDto> tags;
  final ValueChanged<int>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appComponentTokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TasteSectionLabel(
          label: AppLocalizations.of(context).discoveryTasteFrequentTags,
        ),
        SizedBox(height: context.appSpacing.sm),
        Wrap(
          spacing: tokens.movieDetailPillGap,
          runSpacing: tokens.movieDetailPillGap,
          children: <Widget>[
            for (var index = 0; index < tags.length; index++)
              TasteTagPill(
                key: Key('taste-tag-${tags[index].tagId}'),
                name: tags[index].name,
                matchedMovieCount: tags[index].matchedMovieCount,
                rank: index,
                onTap: onTagTap == null
                    ? null
                    : () => onTagTap!(tags[index].tagId),
              ),
          ],
        ),
      ],
    );
  }
}

/// 口味画像里的标签胶囊：前三名有品牌色层次，其余走中性色。
class TasteTagPill extends StatelessWidget {
  const TasteTagPill({
    super.key,
    required this.name,
    required this.matchedMovieCount,
    required this.rank,
    this.onTap,
  });

  final String name;
  final int matchedMovieCount;
  final int rank;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final tokens = context.appComponentTokens;
    final spacing = context.appSpacing;

    final isTop = rank == 0;
    final isRunnerUp = rank == 1 || rank == 2;
    final background = isTop
        ? null
        : isRunnerUp
        ? colors.primary.withValues(alpha: 0.12)
        : appColors.surfaceMuted;
    final borderColor = isTop
        ? null
        : isRunnerUp
        ? colors.primary.withValues(alpha: 0.24)
        : appColors.borderSubtle;
    final foreground = isTop
        ? colors.onPrimary
        : isRunnerUp
        ? colors.primary
        : context.appTextPalette.secondary;

    final pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.movieDetailPillHorizontalPadding,
        vertical: tokens.movieDetailPillVerticalPadding,
      ),
      decoration: BoxDecoration(
        color: background,
        gradient: isTop
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[colors.primary, colors.secondary],
              )
            : null,
        borderRadius: context.appRadius.pillBorder,
        border: borderColor == null ? null : Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (isTop) ...<Widget>[
            Icon(
              Icons.local_fire_department_rounded,
              size: tokens.iconSize2xs,
              color: foreground,
            ),
            SizedBox(width: spacing.xs),
          ],
          Text(
            name,
            style:
                (isTop
                        ? context.appText.captionStrong
                        : context.appText.captionMid)
                    .copyWith(color: foreground),
          ),
          SizedBox(width: spacing.xs),
          Text(
            '$matchedMovieCount',
            style: context.appText.micro.copyWith(
              fontWeight: FontWeight.w500,
              color: foreground.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );

    return AppInteractiveSurface(
      onTap: onTap,
      semanticLabel: AppLocalizations.of(
        context,
      ).discoveryTagSemanticLabel(name),
      child: pill,
    );
  }
}
