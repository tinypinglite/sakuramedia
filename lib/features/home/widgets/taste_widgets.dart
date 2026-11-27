import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';

/// 口味画像的渐变外壳：品牌色光晕 + 斜向底色 + 头部。
class TastePanel extends StatelessWidget {
  const TastePanel({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.sampleMovieCount,
    this.compact = false,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final int? sampleMovieCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final spacing = context.appSpacing;
    final radius = context.appRadius.lgBorder;

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: colors.primary.withValues(alpha: 0.16)),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                appColors.surfaceCard,
                Color.alphaBlend(
                  colors.primary.withValues(alpha: 0.10),
                  appColors.surfaceCard,
                ),
                Color.alphaBlend(
                  colors.secondary.withValues(alpha: 0.16),
                  appColors.surfaceCard,
                ),
              ],
            ),
          ),
          child: Stack(
            children: <Widget>[
              Positioned(
                top: spacing.sm,
                right: spacing.lg,
                child: Icon(
                  icon,
                  size: compact ? spacing.xxxl * 2 : spacing.xxxl * 3,
                  color: colors.primary.withValues(alpha: 0.06),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(compact ? spacing.md : spacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _TastePanelHeader(
                      title: title,
                      icon: icon,
                      sampleMovieCount: sampleMovieCount,
                    ),
                    SizedBox(height: compact ? spacing.md : spacing.lg),
                    DefaultTextStyle.merge(
                      style: context.appText.body,
                      child: child,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TastePanelHeader extends StatelessWidget {
  const _TastePanelHeader({
    required this.title,
    required this.icon,
    this.sampleMovieCount,
  });

  final String title;
  final IconData icon;
  final int? sampleMovieCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final count = sampleMovieCount ?? 0;
    final sampleLabel = count > 0
        ? l10n.widgetTasteBasedOnMovies(count)
        : l10n.widgetTasteSourceHint;
    final countText = '$count';
    final countIndex = count > 0 ? sampleLabel.indexOf(countText) : -1;
    final prefix = countIndex >= 0
        ? sampleLabel.substring(0, countIndex)
        : sampleLabel;
    final suffix = countIndex >= 0
        ? sampleLabel.substring(countIndex + countText.length)
        : '';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          width: spacing.xxxl,
          height: spacing.xxxl,
          decoration: BoxDecoration(
            borderRadius: context.appRadius.mdBorder,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[colors.primary, colors.secondary],
            ),
          ),
          child: Icon(
            icon,
            size: context.appComponentTokens.iconSizeMd,
            color: colors.onPrimary,
          ),
        ),
        SizedBox(width: spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.subtitle,
              ),
              SizedBox(height: spacing.xs / 2),
              Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    if (count > 0) ...<InlineSpan>[
                      TextSpan(text: prefix, style: context.appText.caption),
                      TextSpan(
                        text: countText,
                        style: context.appText.subtitle.copyWith(
                          color: colors.primary,
                        ),
                      ),
                      TextSpan(text: suffix, style: context.appText.caption),
                    ] else
                      TextSpan(
                        text: sampleLabel,
                        style: context.appText.caption,
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 口味区块的小标题：品牌渐变圆点 + 文案。
class TasteSectionLabel extends StatelessWidget {
  const TasteSectionLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: context.appSpacing.xs,
          height: context.appSpacing.xs,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: <Color>[colors.primary, colors.secondary],
            ),
          ),
        ),
        SizedBox(width: context.appSpacing.sm),
        Text(label, style: context.appText.captionStrong),
      ],
    );
  }
}

/// 口味区块首次出现时的淡入上移动效；减少动态效果时原样渲染。
class TasteEntrance extends StatelessWidget {
  const TasteEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, context.appSpacing.sm * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// 口味面板的双栏布局：宽度达到 640 时左右并排，否则上下堆叠。
class TasteSplitLayout extends StatelessWidget {
  const TasteSplitLayout({
    super.key,
    required this.primary,
    required this.secondary,
    this.primaryFlex = 1,
    this.secondaryFlex = 1,
  });

  static const double _twoColumnMinWidth = 640;

  final Widget primary;
  final Widget secondary;
  final int primaryFlex;
  final int secondaryFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _twoColumnMinWidth) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: primaryFlex, child: primary),
                VerticalDivider(
                  width: context.appSpacing.lg,
                  thickness: 1,
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.12),
                ),
                Expanded(flex: secondaryFlex, child: secondary),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            primary,
            SizedBox(height: context.appSpacing.lg),
            secondary,
          ],
        );
      },
    );
  }
}

/// 统一的横向女优卡：已订阅和未订阅共用同一套壳，只有心的状态不同。
class TasteActressCard extends StatelessWidget {
  const TasteActressCard({
    super.key,
    required this.entry,
    required this.isFollowUpdating,
    this.onTap,
    this.onFollowTap,
  });

  final TasteProfileActressDto entry;
  final bool isFollowUpdating;
  final VoidCallback? onTap;
  final VoidCallback? onFollowTap;

  @override
  Widget build(BuildContext context) {
    final actor = entry.actor;
    final colors = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final ringGap = spacing.xs / 2;

    final avatar = Container(
      padding: EdgeInsets.all(ringGap),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[colors.primary, colors.secondary],
        ),
      ),
      child: Container(
        padding: EdgeInsets.all(ringGap),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: appColors.surfaceCard,
        ),
        child: ActorAvatar(
          imageUrl: actor.profileImage?.origin,
          size: tokens.iconSize4xl,
          placeholderKey: Key('taste-actress-avatar-placeholder-${actor.id}'),
        ),
      ),
    );

    final card = Container(
      key: Key('taste-actress-${actor.id}'),
      width: spacing.xxxl * 4 + spacing.xxl,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: appColors.surfaceCard,
        borderRadius: context.appRadius.lgBorder,
        border: Border.all(color: appColors.borderSubtle),
      ),
      child: Row(
        children: <Widget>[
          avatar,
          SizedBox(width: spacing.sm),
          Expanded(
            child: Tooltip(
              message: actor.displayName,
              waitDuration: const Duration(milliseconds: 300),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    actor.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.appTextPalette.primary,
                    ),
                  ),
                  SizedBox(height: spacing.xs / 2),
                  Text(
                    AppLocalizations.of(
                      context,
                    ).widgetTasteMatchedMovies(entry.matchedMovieCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.micro,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: spacing.xs),
          SubscriptionHeartBadge(
            key: Key('taste-follow-${actor.id}'),
            loadingKey: Key('taste-follow-loading-${actor.id}'),
            isSubscribed: actor.isSubscribed,
            isUpdating: isFollowUpdating,
            onTap: onFollowTap,
          ),
        ],
      ),
    );

    return AppInteractiveSurface(
      onTap: onTap,
      semanticLabel: AppLocalizations.of(
        context,
      ).widgetTasteOpenActor(actor.displayName),
      child: card,
    );
  }
}

/// 口味女优横向 rail。
class TasteActressRail extends StatelessWidget {
  const TasteActressRail({
    super.key,
    required this.entries,
    this.onActorTap,
    this.onFollowTap,
    this.isFollowUpdating,
  });

  final List<TasteProfileActressDto> entries;
  final ValueChanged<TasteProfileActressDto>? onActorTap;
  final ValueChanged<TasteProfileActressDto>? onFollowTap;
  final bool Function(TasteProfileActressDto entry)? isFollowUpdating;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final spacing = context.appSpacing;
    return SingleChildScrollView(
      key: const Key('taste-actress-rail'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (var index = 0; index < entries.length; index++) ...<Widget>[
            if (index > 0) SizedBox(width: spacing.sm),
            TasteActressCard(
              entry: entries[index],
              isFollowUpdating: isFollowUpdating?.call(entries[index]) ?? false,
              onTap: onActorTap == null
                  ? null
                  : () => onActorTap!(entries[index]),
              onFollowTap: onFollowTap == null
                  ? null
                  : () => onFollowTap!(entries[index]),
            ),
          ],
        ],
      ),
    );
  }
}

/// 「小标题 + 女优 rail」的统一区块，已订阅和推荐共用。
class TasteActressSection extends StatelessWidget {
  const TasteActressSection({
    super.key,
    required this.title,
    required this.entries,
    this.onActorTap,
    this.onFollowTap,
    this.isFollowUpdating,
  });

  final String title;
  final List<TasteProfileActressDto> entries;
  final ValueChanged<TasteProfileActressDto>? onActorTap;
  final ValueChanged<TasteProfileActressDto>? onFollowTap;
  final bool Function(TasteProfileActressDto entry)? isFollowUpdating;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TasteSectionLabel(label: title),
        SizedBox(height: context.appSpacing.sm),
        TasteActressRail(
          entries: entries,
          onActorTap: onActorTap,
          onFollowTap: onFollowTap,
          isFollowUpdating: isFollowUpdating,
        ),
      ],
    );
  }
}
