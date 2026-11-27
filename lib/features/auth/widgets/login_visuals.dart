import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/appearance_providers.dart';
import 'package:sakuramedia/features/settings/widgets/network_proxy_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';

class LoginTopBar extends ConsumerWidget {
  const LoginTopBar({
    super.key,
    required this.enabled,
    required this.onLanguageSelected,
  });

  final bool enabled;
  final ValueChanged<AppLanguage> onLanguageSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final currentSurface = ref.watch(appearanceProvider).surfaceStyle;
    final currentLanguage = ref.watch(appLanguageControllerProvider);
    final surfaceOptions = <(AppSurfaceStyle, IconData, String)>[
      (
        AppSurfaceStyle.liquid,
        Icons.auto_awesome_rounded,
        l10n.appearanceSurfaceLiquid,
      ),
      (AppSurfaceStyle.flat, Icons.layers_outlined, l10n.appearanceSurfaceFlat),
    ];
    final activeSurface = currentSurface == AppSurfaceStyle.flat
        ? surfaceOptions[1]
        : surfaceOptions[0];
    final languageOptions = <(AppLanguage, String)>[
      (AppLanguage.zhCN, l10n.settingsLanguageSimplifiedChinese),
      (AppLanguage.en, l10n.settingsLanguageEnglish),
    ];

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing.lg,
      runSpacing: spacing.sm,
      children: [
        _buildBrandLockup(context, l10n),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.xs,
          children: [
            _buildMenuPill(
              context,
              buttonKey: const Key('login-surface-style-switcher'),
              tooltip: l10n.appearanceSurfaceStyle,
              icon: activeSurface.$2,
              label: activeSurface.$3,
              itemsBuilder: (context, close) => [
                for (final (style, icon, title) in surfaceOptions)
                  AppGlassMenuRow(
                    leading: Icon(
                      icon,
                      size: context.appComponentTokens.iconSizeSm,
                      color: context.appTextPalette.secondary,
                    ),
                    title: Text(title),
                    selected: currentSurface == style,
                    showCheckmark: true,
                    minHeight: 44,
                    onTap: () {
                      close();
                      ref
                          .read(appearanceProvider.notifier)
                          .setSurfaceStyle(style);
                    },
                  ),
              ],
            ),
            _buildMenuPill(
              context,
              buttonKey: const Key('login-language-switcher'),
              tooltip: l10n.settingsLanguageTitle,
              icon: Icons.language_rounded,
              label: currentLanguage == AppLanguage.en
                  ? l10n.settingsLanguageEnglish
                  : l10n.settingsLanguageSimplifiedChinese,
              itemsBuilder: (_, close) => [
                for (final (lang, title) in languageOptions)
                  AppGlassMenuRow(
                    title: Text(title),
                    selected: currentLanguage == lang,
                    showCheckmark: true,
                    minHeight: 44,
                    onTap: () {
                      close();
                      onLanguageSelected(lang);
                    },
                  ),
              ],
            ),
            _TopBarPillButton(
              buttonKey: const Key('login-network-proxy-button'),
              tooltip: l10n.clientProxyTitle,
              icon: Icons.settings_ethernet_rounded,
              label: l10n.clientProxyTitle,
              enabled: enabled,
              showArrow: false,
              showLabel: false,
              onTap: () => showNetworkProxyDialog(context),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBrandLockup(BuildContext context, AppLocalizations l10n) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final markSize = spacing.xxxl;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: markSize,
          height: markSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surfaceElevated.withValues(alpha: dark ? 0.18 : 0.74),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: ClipOval(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: Icon(
                    Icons.local_florist_rounded,
                    size: context.appComponentTokens.iconSizeMd,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(spacing.xs / 2),
                  child: Image.asset(
                    'assets/brand/sakuramedia-logo.png',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: spacing.sm + spacing.xs),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'SakuraMedia',
              style: context.appText.bodyBold.copyWith(letterSpacing: 0.1),
            ),
            Text(
              l10n.loginBrandTagline,
              style: context.appText.micro.copyWith(
                fontWeight: FontWeight.w500,
                letterSpacing: 1.35,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMenuPill(
    BuildContext context, {
    required Key buttonKey,
    required String tooltip,
    required IconData icon,
    required String label,
    required List<Widget> Function(BuildContext context, VoidCallback close)
    itemsBuilder,
  }) {
    return AppGlassAnchoredMenu(
      width: 180,
      minWidth: 180,
      maxWidth: 180,
      estimatedHeight: 88,
      maxHeight: 220,
      borderRadius: context.appRadius.mdBorder,
      triggerBuilder: (context, _, toggle) => _TopBarPillButton(
        buttonKey: buttonKey,
        tooltip: tooltip,
        icon: icon,
        label: label,
        enabled: enabled,
        onTap: toggle,
      ),
      contentBuilder: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: itemsBuilder(context, close),
      ),
    );
  }
}

class LoginAtmosphere extends StatelessWidget {
  const LoginAtmosphere({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final colors = context.appColors;
        final scheme = Theme.of(context).colorScheme;
        final dark = Theme.of(context).brightness == Brightness.dark;
        if (MediaQuery.maybeHighContrastOf(context) ?? false) {
          return ColoredBox(color: colors.surfacePage);
        }

        final compact =
            constraints.maxWidth < context.appLayoutTokens.breakpointDesktop;
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        return ExcludeSemantics(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colors.surfacePage,
                        Color.lerp(
                          colors.surfacePage,
                          scheme.primaryContainer,
                          dark ? 0.4 : 0.5,
                        )!,
                        Color.lerp(
                          colors.surfacePage,
                          scheme.tertiaryContainer,
                          dark ? 0.14 : 0.28,
                        )!,
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: -width * 0.17,
                  top: -height * 0.26,
                  child: _loginGlow(
                    width * 0.68,
                    scheme.primary.withValues(alpha: dark ? 0.22 : 0.3),
                  ),
                ),
                Positioned(
                  right: -width * 0.16,
                  bottom: -height * 0.3,
                  child: _loginGlow(
                    width * 0.72,
                    scheme.tertiary.withValues(alpha: dark ? 0.14 : 0.2),
                  ),
                ),
                Positioned(
                  right: width * 0.03,
                  top: -height * 0.14,
                  child: Opacity(
                    opacity: dark ? 0.09 : 0.11,
                    child: CustomPaint(
                      size: Size.square(width * 0.54),
                      painter: _SakuraMarkPainter(scheme.primary),
                    ),
                  ),
                ),
                Positioned(
                  right: compact ? -width * 0.38 : width * 0.035,
                  top: compact ? height * 0.1 : height * 0.13,
                  child: _buildCoverFan(context, compact: compact),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        colors.surfacePage.withValues(alpha: 0.96),
                        colors.surfacePage.withValues(alpha: 0.84),
                        colors.surfacePage.withValues(alpha: 0.2),
                        colors.surfacePage.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.4, 0.78, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: width * 0.05,
                  bottom: -height * 0.24,
                  child: _loginGlow(
                    width * 0.85,
                    dark
                        ? scheme.primary.withValues(alpha: 0.1)
                        : colors.surfaceElevated.withValues(alpha: 0.68),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCoverFan(BuildContext context, {required bool compact}) {
    final spacing = context.appSpacing;
    final highlight = context.appTextPalette.onMedia;
    final cardWidth = compact
        ? spacing.xxxl * 3 + spacing.xxl
        : spacing.xxxl * 5 + spacing.sm;
    final cardHeight = cardWidth * 1.44;
    const specs = [
      (0.08, 0.21, -0.12, 1.0, 1.0),
      (0.82, 0.05, -0.01, 1.08, 1.08),
      (1.72, 0.25, 0.11, 0.9, 0.92),
    ];

    return SizedBox(
      width: cardWidth * 3.3,
      height: cardHeight * 1.45,
      child: Stack(
        children: [
          for (var i = 0; i < specs.length; i++)
            Positioned(
              left: cardWidth * specs[i].$1,
              top: cardHeight * specs[i].$2,
              child: Transform.rotate(
                angle: specs[i].$3,
                child: _buildCoverCard(
                  context,
                  palette: _loginCoverPalette(context, i),
                  highlight: highlight,
                  width: cardWidth * specs[i].$4,
                  height: cardHeight * specs[i].$5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCoverCard(
    BuildContext context, {
    required List<Color> palette,
    required Color highlight,
    required double width,
    required double height,
  }) {
    final spacing = context.appSpacing;
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: context.appRadius.mdBorder,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette,
        ),
        border: Border.all(color: highlight.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: palette.last.withValues(alpha: 0.16),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: width * 0.18,
            top: height * 0.14,
            child: _loginGlow(width * 0.36, highlight.withValues(alpha: 0.42)),
          ),
          Positioned(
            left: spacing.sm,
            top: spacing.sm,
            child: const AppMediaBadge(label: '4K'),
          ),
        ],
      ),
    );
  }
}

/// 地址输入框左侧内嵌的协议（http/https）选择器，点击弹出下拉切换。
class LoginProtocolPrefix extends StatelessWidget {
  const LoginProtocolPrefix({
    super.key,
    required this.protocol,
    required this.enabled,
    required this.onChanged,
  });

  static const _protocols = ['http', 'https'];

  final String protocol;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final formTokens = context.appFormTokens;

    return AppGlassAnchoredMenu(
      minWidth: 132,
      maxWidth: 200,
      estimatedHeight: _protocols.length * formTokens.menuItemHeight,
      maxHeight: formTokens.menuMaxHeight,
      borderRadius: context.appRadius.smBorder,
      triggerBuilder: (context, isOpen, toggle) => AppInteractiveSurface(
        key: const Key('login-protocol-selector'),
        enabled: enabled,
        onTap: enabled ? toggle : null,
        focusRingRadius: context.appRadius.smBorder,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$protocol://', style: context.appText.bodySoft),
            Icon(
              isOpen
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: context.appComponentTokens.iconSizeSm,
              color: context.appTextPalette.secondary,
            ),
            SizedBox(width: spacing.sm),
            Container(
              width: 1,
              height: 20,
              color: context.appColors.borderSubtle,
            ),
          ],
        ),
      ),
      contentBuilder: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in _protocols)
            AppGlassMenuRow(
              key: Key('login-protocol-$item'),
              title: Text('$item://'),
              selected: item == protocol,
              showCheckmark: true,
              minHeight: formTokens.menuItemHeight,
              padding: EdgeInsets.symmetric(
                horizontal: formTokens.fieldHorizontalPadding,
              ),
              onTap: () {
                onChanged(item);
                close();
              },
            ),
        ],
      ),
    );
  }
}

Widget _loginGlow(double size, Color color) => SizedBox(
  width: size,
  height: size,
  child: DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
    ),
  ),
);

List<Color> _loginCoverPalette(BuildContext context, int index) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final source = switch (index % 3) {
    0 => scheme.primaryContainer,
    1 => scheme.secondaryContainer,
    _ => scheme.tertiaryContainer,
  };
  final hsl = HSLColor.fromColor(source);
  final hue = (hsl.hue + (index - 1) * 27) % 360;
  final saturation = hsl.saturation.clamp(dark ? 0.3 : 0.42, 0.72).toDouble();
  final topLightness = (hsl.lightness + (dark ? 0.06 : 0.02))
      .clamp(dark ? 0.22 : 0.68, dark ? 0.38 : 0.82)
      .toDouble();
  final bottomLightness = (topLightness - 0.16)
      .clamp(dark ? 0.16 : 0.5, dark ? 0.34 : 0.7)
      .toDouble();
  return [
    HSLColor.fromAHSL(1, hue, saturation, topLightness).toColor(),
    HSLColor.fromAHSL(1, hue, saturation * 0.92, bottomLightness).toColor(),
  ];
}

class _SakuraMarkPainter extends CustomPainter {
  const _SakuraMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.34;
    final paint = Paint()..color = color;
    for (var index = 0; index < 5; index++) {
      final angle = -math.pi / 2 + index * math.pi * 2 / 5;
      final petalCenter =
          center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.56;
      canvas.save();
      canvas.translate(petalCenter.dx, petalCenter.dy);
      canvas.rotate(angle + math.pi / 2);
      final path = Path()
        ..moveTo(0, -radius * 0.56)
        ..cubicTo(
          radius * 0.42,
          -radius * 0.42,
          radius * 0.42,
          radius * 0.18,
          0,
          radius * 0.36,
        )
        ..cubicTo(
          -radius * 0.42,
          radius * 0.18,
          -radius * 0.42,
          -radius * 0.42,
          0,
          -radius * 0.56,
        );
      canvas.drawPath(path, paint);
      canvas.restore();
    }
    canvas.drawCircle(center, radius * 0.12, paint);
  }

  @override
  bool shouldRepaint(_SakuraMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _TopBarPillButton extends StatelessWidget {
  const _TopBarPillButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.showArrow = true,
    this.showLabel = true,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;
  final bool showArrow;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final muted = context.appTextPalette.muted;
    final iconSize = context.appComponentTokens.iconSizeSm;
    return Semantics(
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: AppInteractiveSurface(
          key: buttonKey,
          enabled: enabled,
          onTap: enabled ? onTap : null,
          focusRingRadius: context.appRadius.pillBorder,
          child: SizedBox(
            height: kMinInteractiveDimension,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: AppSurface(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm + spacing.xs,
                  vertical: spacing.xs + spacing.xs / 2,
                ),
                borderRadius: context.appRadius.pillBorder,
                role: AppSurfaceRole.control,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: iconSize, color: muted),
                    if (showLabel) ...[
                      SizedBox(width: spacing.xs),
                      Text(label, style: context.appText.caption),
                    ],
                    if (showArrow)
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        size: iconSize,
                        color: muted,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
