import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';

@immutable
class OverviewSurfaceStyle {
  const OverviewSurfaceStyle({
    required this.gradient,
    required this.borderColor,
    required this.glowColor,
  });

  final List<Color> gradient;
  final Color borderColor;
  final Color glowColor;

  static OverviewSurfaceStyle resolve(
    BuildContext context, {
    OverviewSurfaceTone tone = OverviewSurfaceTone.primary,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final base = context.appColors.surfaceCard;
    final isPrimary = tone == OverviewSurfaceTone.primary;
    final start = Color.alphaBlend(
      scheme.primary.withValues(alpha: isPrimary ? 0.075 : 0.045),
      base,
    );
    final end = Color.alphaBlend(
      scheme.secondary.withValues(alpha: isPrimary ? 0.115 : 0.075),
      base,
    );
    return OverviewSurfaceStyle(
      gradient: <Color>[start, Color.lerp(start, end, 0.58)!, end],
      borderColor: scheme.primary.withValues(alpha: 0.16),
      glowColor: scheme.primary.withValues(alpha: isPrimary ? 0.10 : 0.06),
    );
  }
}

/// 概览页两级主题面：主行品牌 tint 略高，下方洞察行略低一档。
enum OverviewSurfaceTone { primary, insight }

/// 主题色推导的概览视觉面：连续曲率圆角，不引入固定卡片色。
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
    final style = OverviewSurfaceStyle.resolve(context, tone: tone);
    final spacing = context.appSpacing;
    final radius = context.appRadius.lgBorder;
    final glowSize = spacing.xxxl * 9;
    final highlight = context.appColors.overviewSurfaceHighlight;

    return Container(
      width: double.infinity,
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: style.gradient,
          ),
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(color: style.borderColor),
          ),
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: Stack(
            children: <Widget>[
              Positioned(
                top: -glowSize * 0.44,
                right: -glowSize * 0.20,
                child: IgnorePointer(
                  child: SizedBox(
                    width: glowSize,
                    height: glowSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: <Color>[
                            style.glowColor,
                            style.glowColor.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: spacing.xxl * 2,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          highlight,
                          highlight.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: padding ?? EdgeInsets.all(spacing.xl),
                child: child,
              ),
            ],
          ),
        ),
      ),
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

/// 概览卡片的统一错误行：复用共享内联错误条。
class OverviewCardErrorRow extends StatelessWidget {
  const OverviewCardErrorRow({
    super.key,
    required this.message,
    this.onRetry,
    this.retryKey,
  });

  final String message;
  final VoidCallback? onRetry;
  final Key? retryKey;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    return AppInlineErrorBanner(
      message: message,
      onRetry: retry == null ? null : () async => retry(),
      retryKey: retryKey,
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
            key: const Key('overview-connection-status'),
            label: l10n.overviewConnected,
            palette: AppStatusChipPalette.success(),
            dense: true,
          ),
          SizedBox(width: spacing.md),
        ],
        AppButton(
          key: const Key('overview-import-media'),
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
