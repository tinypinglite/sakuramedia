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
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';

/// 女优页顶部的常看女优面板：已订阅与推荐共用横向女优卡，只有心的状态不同。
class ActorTasteRecommendationRail extends ConsumerWidget {
  const ActorTasteRecommendationRail({super.key, required this.onActorTap});

  final ValueChanged<int> onActorTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(tasteProfileProvider);
    final profile = profileAsync.value;
    if (profileAsync.isLoading && profile == null) {
      return _buildSkeleton(context);
    }
    if (profile == null || profile.sampleMovieCount < 2) {
      return const SizedBox.shrink();
    }

    final subscribed = profile.subscribedActresses
        .take(8)
        .toList(growable: false);
    final recommended = profile.unsubscribedActresses
        .take(8)
        .toList(growable: false);
    if (subscribed.isEmpty && recommended.isEmpty) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final updatingActorIds = ref.watch(actorSubscriptionToggleProvider);
    Future<void> toggleFollow(TasteProfileActressDto entry) =>
        toggleActorSubscriptionWithFeedback(
          context,
          ref,
          actorId: entry.actor.id,
          isSubscribed: entry.actor.isSubscribed,
        );

    final subscribedSection = TasteActressSection(
      title: l10n.actorTasteSubscribedTitle,
      entries: subscribed,
      onActorTap: (entry) => onActorTap(entry.actor.id),
      onFollowTap: toggleFollow,
      isFollowUpdating: (entry) => updatingActorIds.contains(entry.actor.id),
    );
    final recommendedSection = TasteActressSection(
      title: l10n.actorTasteRecommendedTitle,
      entries: recommended,
      onActorTap: (entry) => onActorTap(entry.actor.id),
      onFollowTap: toggleFollow,
      isFollowUpdating: (entry) => updatingActorIds.contains(entry.actor.id),
    );

    final Widget body;
    if (subscribed.isEmpty) {
      body = recommendedSection;
    } else if (recommended.isEmpty) {
      body = subscribedSection;
    } else {
      body = TasteSplitLayout(
        primary: subscribedSection,
        secondary: recommendedSection,
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: context.appSpacing.lg),
      child: TasteEntrance(
        child: TastePanel(
          key: const Key('actor-taste-recommendation'),
          title: l10n.actorTastePanelTitle,
          icon: Icons.auto_awesome_rounded,
          sampleMovieCount: profile.sampleMovieCount,
          compact: true,
          child: body,
        ),
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final placeholders = actorListItemPlaceholders(count: 8);
    return Padding(
      padding: EdgeInsets.only(bottom: context.appSpacing.lg),
      child: AppSkeletonizer(
        enabled: true,
        child: TastePanel(
          sampleMovieCount: 0,
          title: l10n.actorTastePanelTitle,
          icon: Icons.auto_awesome_rounded,
          compact: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TasteActressSection(
                title: l10n.actorTasteSubscribedTitle,
                entries: placeholders
                    .take(3)
                    .map(
                      (actor) => TasteProfileActressDto(
                        actor: actor,
                        matchedMovieCount: 0,
                      ),
                    )
                    .toList(growable: false),
              ),
              SizedBox(height: context.appSpacing.lg),
              TasteActressSection(
                title: l10n.actorTasteRecommendedTitle,
                entries: placeholders
                    .skip(3)
                    .map(
                      (actor) => TasteProfileActressDto(
                        actor: actor,
                        matchedMovieCount: 0,
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
