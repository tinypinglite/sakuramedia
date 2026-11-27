import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';

class ActorDetailHeader extends StatelessWidget {
  const ActorDetailHeader({
    super.key,
    required this.mobile,
    required this.actor,
    required this.isSubscribed,
    required this.isSubscriptionUpdating,
    required this.onSubscriptionTap,
    required this.onEditTap,
    required this.onMergeTap,
  });

  final bool mobile;
  final ActorDetailDto actor;
  final bool isSubscribed;
  final bool isSubscriptionUpdating;
  final VoidCallback? onSubscriptionTap;
  final VoidCallback onEditTap;
  final VoidCallback onMergeTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final prefix = mobile ? 'mobile-actor-detail' : 'actor-detail';
    final iconSize = mobile
        ? AppIconButtonSize.mini
        : AppIconButtonSize.compact;

    final headerRow = Row(
      key: Key('$prefix-header'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ActorAvatar(
          imageUrl: actor.summary.profileImage?.origin,
          size: context.appComponentTokens.movieDetailActorAvatarSize,
          placeholderKey: Key('$prefix-avatar-placeholder'),
        ),
        SizedBox(width: spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectionArea(
                child: Text(
                  actor.summary.displayName,
                  key: Key('$prefix-name'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: mobile ? context.appText.body : context.appText.title,
                ),
              ),
              if (!mobile) ActorProfileDetails(actor: actor, compact: false),
              Padding(
                padding: EdgeInsets.only(top: spacing.xs),
                child: Text(
                  l10n.actorLocalSubscriptionHint,
                  key: Key('$prefix-local-subscription-hint'),
                  style: context.appText.micro,
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: mobile ? spacing.md : spacing.lg),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconButton(
              key: Key('$prefix-merge-button'),
              icon: const Icon(Icons.call_merge_outlined),
              size: iconSize,
              tooltip: l10n.actorMergeTooltip,
              semanticLabel: l10n.actorMergeTooltip,
              onPressed: onMergeTap,
            ),
            SizedBox(width: spacing.sm),
            AppIconButton(
              key: Key('$prefix-edit-button'),
              icon: const Icon(Icons.edit_outlined),
              size: iconSize,
              tooltip: l10n.actorEditProfileTooltip,
              semanticLabel: l10n.actorEditProfileTooltip,
              onPressed: onEditTap,
            ),
            SizedBox(width: spacing.sm),
            SubscriptionHeartBadge(
              key: Key('$prefix-subscription-${actor.summary.id}'),
              loadingKey: Key(
                '$prefix-subscription-loading-${actor.summary.id}',
              ),
              isSubscribed: isSubscribed,
              isUpdating: isSubscriptionUpdating,
              onTap: onSubscriptionTap,
            ),
          ],
        ),
      ],
    );

    if (!mobile) return headerRow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        headerRow,
        ActorProfileDetails(actor: actor, compact: true),
      ],
    );
  }
}

class ActorProfileDetails extends StatefulWidget {
  const ActorProfileDetails({
    super.key,
    required this.actor,
    required this.compact,
  });

  final ActorDetailDto actor;
  final bool compact;

  @override
  State<ActorProfileDetails> createState() => _ActorProfileDetailsState();
}

class _ActorProfileDetailsState extends State<ActorProfileDetails> {
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant ActorProfileDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actor.summary.id != widget.actor.summary.id) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = widget.actor;
    final birthday = actor.birthday;
    final l10n = AppLocalizations.of(context);
    final age = actor.age == null ? null : l10n.actorAgeValue(actor.age!);
    final fields = <(String, String)>[
      if (birthday != null)
        (
          l10n.actorBirthdayLabel,
          '${l10n.actorBirthdayValue(birthday.year, birthday.month, birthday.day)}'
              '${age == null ? '' : ' · $age'}',
        )
      else if (age != null)
        (l10n.actorAgeLabel, age),
      if (actor.birthplace != null)
        (l10n.actorBirthplaceLabel, actor.birthplace!),
      if (actor.bloodType != null) (l10n.actorBloodTypeLabel, actor.bloodType!),
      if (actor.heightCm != null)
        (l10n.actorHeightLabel, '${actor.heightCm} cm'),
      if (actor.cup != null) (l10n.actorCupLabel, actor.cup!),
      if (actor.bustCm != null) (l10n.actorBustLabel, '${actor.bustCm} cm'),
      if (actor.waistCm != null) (l10n.actorWaistLabel, '${actor.waistCm} cm'),
      if (actor.hipsCm != null) (l10n.actorHipsLabel, '${actor.hipsCm} cm'),
    ];
    if (fields.isEmpty) return const SizedBox.shrink();

    final summary = <(String, String)>[
      if (age != null) (l10n.actorAgeLabel, age),
      if (actor.heightCm != null)
        (l10n.actorHeightLabel, '${actor.heightCm} cm'),
      if (actor.cup != null) (l10n.actorCupLabel, actor.cup!),
    ];
    if (summary.isEmpty) summary.addAll(fields.take(3));
    final hasMore = fields.any((field) => !summary.contains(field));
    final visible = widget.compact && !_expanded ? summary : fields;
    final spacing = context.appSpacing;
    final details = SelectionArea(
      child: Wrap(
        spacing: spacing.lg,
        runSpacing: spacing.xs,
        children: [
          for (final (label, value) in visible)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$label  ', style: context.appText.micro),
                  TextSpan(text: value),
                ],
              ),
              style: context.appText.microSoft,
            ),
        ],
      ),
    );
    final toggleTooltip = _expanded
        ? l10n.actorProfileCollapseTooltip
        : l10n.actorProfileExpandTooltip;
    return Padding(
      key: const Key('actor-profile-details'),
      padding: EdgeInsets.only(top: widget.compact ? spacing.sm : spacing.xs),
      child: widget.compact && hasMore
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: spacing.xs),
                    child: details,
                  ),
                ),
                SizedBox(width: spacing.sm),
                AppIconButton(
                  key: const Key('actor-profile-toggle'),
                  icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  size: AppIconButtonSize.mini,
                  tooltip: toggleTooltip,
                  semanticLabel: toggleTooltip,
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
              ],
            )
          : details,
    );
  }
}

class ActorDetailLoadingBody extends StatelessWidget {
  const ActorDetailLoadingBody({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonizer(
      enabled: true,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ActorDetailHeader(
              mobile: mobile,
              actor: actorDetailPlaceholder(),
              isSubscribed: false,
              isSubscriptionUpdating: false,
              onSubscriptionTap: () {},
              onEditTap: () {},
              onMergeTap: () {},
            ),
            SizedBox(
              height: mobile ? context.appSpacing.md : context.appSpacing.lg,
            ),
            AppAdaptiveCardGrid(
              gridKey: const Key('movie-summary-grid'),
              items: movieListItemPlaceholders(count: 12),
              itemBuilder: (context, movie, index) =>
                  MovieSummaryCard(movie: movie, onTap: () {}),
            ),
          ],
        ),
      ),
    );
  }
}

class ActorDetailErrorBody extends StatelessWidget {
  const ActorDetailErrorBody({
    super.key,
    required this.mobile,
    required this.message,
    required this.onRetry,
  });

  final bool mobile;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppErrorState(
      key: mobile ? const Key('mobile-actor-detail-error-state') : null,
      title: AppLocalizations.of(context).baseActionFailed,
      message: message,
      onRetry: onRetry,
    );
  }
}

class ActorDetailPageBody extends StatelessWidget {
  const ActorDetailPageBody({
    super.key,
    required this.mobile,
    required this.scrollController,
    required this.child,
    required this.onRefresh,
  });

  final bool mobile;
  final ScrollController scrollController;
  final Widget child;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    if (mobile) {
      return AppAdaptiveRefreshScrollView(
        onRefresh: onRefresh!,
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[child],
      );
    }
    return CustomScrollView(
      controller: scrollController,
      slivers: <Widget>[child],
    );
  }
}
