import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

const double _kGuideMaxWidth = 560;

/// 用于独特功能空态与首次上手说明的轻量引导卡。
class FeatureEmptyGuide extends StatelessWidget {
  const FeatureEmptyGuide({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.highlights = const <String>[],
    this.footnote,
    this.actions = const <Widget>[],
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final List<String> highlights;
  final String? footnote;
  final List<Widget> actions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final tokens = context.appComponentTokens;
    final primary = Theme.of(context).colorScheme.primary;

    final card = AppContentCard(
      backgroundColor: colors.noticeSurface,
      borderColor: colors.borderSubtle,
      borderRadius: context.appRadius.lgBorder,
      padding: EdgeInsets.all(compact ? spacing.md : spacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.selectionSurface,
                  borderRadius: context.appRadius.mdBorder,
                ),
                child: Padding(
                  padding: EdgeInsets.all(spacing.sm),
                  child: Icon(icon, size: tokens.iconSizeLg, color: primary),
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(title, style: context.appText.subtitle),
                    SizedBox(height: spacing.xs),
                    Text(description, style: context.appText.bodySoft),
                  ],
                ),
              ),
            ],
          ),
          if (highlights.isNotEmpty) ...<Widget>[
            SizedBox(height: spacing.md),
            for (var index = 0; index < highlights.length; index++) ...<Widget>[
              if (index > 0) SizedBox(height: spacing.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: EdgeInsets.only(top: spacing.xs / 2),
                    child: Icon(
                      Icons.check_circle_outline_rounded,
                      size: tokens.iconSize2xs,
                      color: primary,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      highlights[index],
                      style: context.appText.caption.copyWith(
                        color: context.appTextPalette.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
          if (footnote != null) ...<Widget>[
            SizedBox(height: spacing.md),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceCard,
                borderRadius: context.appRadius.smBorder,
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: tokens.iconSize2xs,
                      color: context.appTextPalette.muted,
                    ),
                    SizedBox(width: spacing.xs),
                    Expanded(
                      child: Text(
                        footnote!,
                        style: context.appText.captionMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (actions.isNotEmpty) ...<Widget>[
            SizedBox(height: compact ? spacing.md : spacing.lg),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
          ],
        ],
      ),
    );

    if (compact) {
      return card;
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kGuideMaxWidth),
          child: card,
        ),
      ),
    );
  }
}
