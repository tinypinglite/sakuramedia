import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

class MovieDetailSection extends StatelessWidget {
  const MovieDetailSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: context.appComponentTokens.movieDetailSectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: context.appText.body)),
              ?trailing,
            ],
          ),
          SizedBox(
            height: context.appComponentTokens.movieDetailSectionTitleGap,
          ),
          child,
        ],
      ),
    );
  }
}

/// 影片详情页局部区块的空态面板（剧情图、标记点等）。
class MovieDetailEmptyPanel extends StatelessWidget {
  const MovieDetailEmptyPanel({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.appSpacing.lg),
      decoration: BoxDecoration(
        color: context.appColors.movieDetailEmptyBackground,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Text(message, style: context.appText.bodySoft),
    );
  }
}

/// 影片详情页横向卡片条的滚动容器。
class MovieDetailStripScroller extends StatelessWidget {
  const MovieDetailStripScroller({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing.sm;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: crossAxisAlignment,
        children: List<Widget>.generate(children.length, (index) {
          return Padding(
            padding: EdgeInsets.only(
              right: index == children.length - 1 ? 0 : spacing,
            ),
            child: children[index],
          );
        }),
      ),
    );
  }
}

/// 影片详情页横向卡片条的空态 / 错误反馈。
class MovieDetailStripFeedback extends StatelessWidget {
  const MovieDetailStripFeedback({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.appSpacing.md,
        vertical: context.appSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: context.appColors.movieDetailEmptyBackground,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Row(
        children: [
          Expanded(child: Text(message, style: context.appText.caption)),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(width: context.appSpacing.sm),
            AppTextButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

class MovieDetailPillItem {
  const MovieDetailPillItem({
    this.key,
    required this.label,
    this.isSelected = false,
    this.onTap,
    this.trailing,
  });

  final Key? key;
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final Widget? trailing;
}

class MovieDetailPillWrap extends StatelessWidget {
  const MovieDetailPillWrap({
    super.key,
    required this.items,
    this.emptyMessage,
  });

  final List<MovieDetailPillItem> items;
  final String? emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return emptyMessage == null
          ? const SizedBox.shrink()
          : Text(emptyMessage!, style: context.appText.bodySoft);
    }

    final tokens = context.appComponentTokens;
    return Wrap(
      spacing: tokens.movieDetailPillGap,
      runSpacing: tokens.movieDetailPillGap,
      children: items
          .map((item) => _MovieDetailPill(key: item.key, item: item))
          .toList(),
    );
  }
}

class _MovieDetailPill extends StatelessWidget {
  const _MovieDetailPill({super.key, required this.item});

  final MovieDetailPillItem item;

  @override
  Widget build(BuildContext context) {
    final isInteractive = item.onTap != null;
    final primary = Theme.of(context).colorScheme.primary;
    final backgroundColor = item.isSelected
        ? primary.withValues(alpha: 0.14)
        : context.appColors.surfaceCard.withValues(alpha: 0.2);
    final foregroundColor = item.isSelected
        ? primary
        : (isInteractive ? context.appTextPalette.primary : primary);
    final borderColor = item.isSelected
        ? primary
        : context.appTextPalette.primary.withValues(alpha: 0.26);
    final radius = context.appRadius.pillBorder;
    final tokens = context.appComponentTokens;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.normal;
    final textStyle =
        (item.isSelected
                ? context.appText.captionStrong
                : context.appText.captionMid)
            .copyWith(color: foregroundColor);
    final content = Padding(
      padding: EdgeInsets.only(
        left: tokens.movieDetailPillHorizontalPadding,
        right: item.trailing != null
            ? context.appSpacing.xs
            : tokens.movieDetailPillHorizontalPadding,
        top: tokens.movieDetailPillVerticalPadding,
        bottom: tokens.movieDetailPillVerticalPadding,
      ),
      child: AnimatedDefaultTextStyle(
        duration: duration,
        curve: context.appMotion.standard,
        style: textStyle,
        child: Text(item.label),
      ),
    );
    final body = isInteractive
        ? AppInteractiveSurface(onTap: item.onTap, child: content)
        : content;

    final decoration = BoxDecoration(
      color: backgroundColor,
      borderRadius: radius,
      border: Border.all(color: borderColor),
    );

    return AnimatedContainer(
      duration: duration,
      curve: context.appMotion.standard,
      decoration: decoration,
      child: item.trailing == null
          ? body
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [body, item.trailing!],
            ),
    );
  }
}

/// 影片详情「榜单」区块：每条上榜记录一枚紧凑荣誉徽章。
class MovieRankingList extends StatelessWidget {
  const MovieRankingList({super.key, required this.rankings});

  final List<MovieRankingDto> rankings;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: context.appComponentTokens.movieDetailPillGap,
      runSpacing: context.appComponentTokens.movieDetailPillGap,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final ranking in rankings) _MovieRankingChip(ranking: ranking),
      ],
    );
  }
}

class _MovieRankingChip extends StatelessWidget {
  const _MovieRankingChip({required this.ranking});

  final MovieRankingDto ranking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = [
      ranking.boardName.trim(),
      ranking.periodLabel(l10n),
    ].where((part) => part.isNotEmpty).join(' · ');

    return AppPill.custom(
      tone: AppPillTone.warning,
      size: AppPillSize.prominent,
      leading: Icon(
        Icons.emoji_events_rounded,
        color: context.appColors.movieDetailScoreIcon,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '#${ranking.rank}',
            style: context.appText.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: context.appTextPalette.warning,
            ),
          ),
          if (label.isNotEmpty) ...[
            SizedBox(width: context.appSpacing.xs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.captionWarning,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
