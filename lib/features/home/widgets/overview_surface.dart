import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_tinted_surface.dart';

/// 概览页两级主题面：主行品牌 tint 略高，下方洞察行略低一档。
enum OverviewSurfaceTone { primary, insight }

/// 概览页主题色视觉面：直接复用基础层 [AppTintedSurface]。
class OverviewSurface extends StatelessWidget {
  const OverviewSurface({
    super.key,
    required this.child,
    this.padding,
    this.tone = OverviewSurfaceTone.primary,
    this.minHeight,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final OverviewSurfaceTone tone;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    return AppTintedSurface(
      padding: padding,
      minHeight: minHeight,
      tone: tone == OverviewSurfaceTone.primary
          ? AppTintedSurfaceTone.primary
          : AppTintedSurfaceTone.subtle,
      child: child,
    );
  }
}

/// 概览主卡的标题图标：品牌色实心渐变块。
class OverviewHeroIcon extends StatelessWidget {
  const OverviewHeroIcon({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: context.appSpacing.xxxl,
      height: context.appSpacing.xxxl,
      decoration: BoxDecoration(
        borderRadius: context.appRadius.mdBorder,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            scheme.primary,
            Color.lerp(scheme.primary, scheme.secondary, 0.72)!,
          ],
        ),
        border: Border.all(color: scheme.onPrimary.withValues(alpha: 0.18)),
      ),
      child: Icon(
        icon,
        size: context.appComponentTokens.iconSizeMd,
        color: scheme.onPrimary,
      ),
    );
  }
}

/// 概览页次级卡片的标题图标：中性底 + 品牌色图标。
class OverviewCardIcon extends StatelessWidget {
  const OverviewCardIcon({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: context.appSpacing.xl,
      height: context.appSpacing.xl,
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.smBorder,
      ),
      child: Icon(
        icon,
        size: context.appComponentTokens.iconSizeSm,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

/// 概览页内容区页头；不涉及桌面壳顶栏。
class OverviewPageHeader extends StatelessWidget {
  const OverviewPageHeader({
    super.key,
    required this.isConnected,
    required this.onImportTap,
  });

  final bool isConnected;
  final VoidCallback onImportTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(l10n.overviewLibraryTitle, style: context.appText.headline),
        SizedBox(height: spacing.xs),
        Text(l10n.overviewLibrarySubtitle, style: context.appText.caption),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (isConnected) ...<Widget>[
          AppStatusChip(
            label: l10n.overviewConnected,
            palette: AppStatusChipPalette.success(),
            dense: true,
          ),
          SizedBox(width: spacing.md),
        ],
        AppButton(
          label: l10n.overviewImportMedia,
          icon: const Icon(Icons.add_rounded),
          variant: AppButtonVariant.primary,
          size: AppButtonSize.small,
          onPressed: onImportTap,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 640) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              title,
              SizedBox(height: spacing.md),
              actions,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(child: title),
            SizedBox(width: spacing.lg),
            actions,
          ],
        );
      },
    );
  }
}
