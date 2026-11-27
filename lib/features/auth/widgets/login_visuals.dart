import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/appearance_providers.dart';
import 'package:sakuramedia/features/settings/widgets/network_proxy_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/decor/app_ambient_backdrop.dart';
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
    final isFlat = currentSurface == AppSurfaceStyle.flat;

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
            _AnchoredChoiceMenu<AppSurfaceStyle>(
              options: [
                (
                  AppSurfaceStyle.liquid,
                  l10n.appearanceSurfaceLiquid,
                  Icons.auto_awesome_rounded,
                  null,
                ),
                (
                  AppSurfaceStyle.flat,
                  l10n.appearanceSurfaceFlat,
                  Icons.layers_outlined,
                  null,
                ),
              ],
              selected: currentSurface,
              width: 180,
              estimatedHeight: 88,
              maxHeight: 220,
              borderRadius: context.appRadius.mdBorder,
              onSelected: ref.read(appearanceProvider.notifier).setSurfaceStyle,
              triggerBuilder: (_, toggle) => _TopBarPillButton(
                buttonKey: const Key('login-surface-style-switcher'),
                tooltip: l10n.appearanceSurfaceStyle,
                icon: isFlat
                    ? Icons.layers_outlined
                    : Icons.auto_awesome_rounded,
                label: isFlat
                    ? l10n.appearanceSurfaceFlat
                    : l10n.appearanceSurfaceLiquid,
                enabled: enabled,
                onTap: toggle,
              ),
            ),
            _AnchoredChoiceMenu<AppLanguage>(
              options: [
                (
                  AppLanguage.zhCN,
                  l10n.settingsLanguageSimplifiedChinese,
                  null,
                  null,
                ),
                (AppLanguage.en, l10n.settingsLanguageEnglish, null, null),
              ],
              selected: currentLanguage,
              width: 180,
              estimatedHeight: 88,
              maxHeight: 220,
              borderRadius: context.appRadius.mdBorder,
              onSelected: onLanguageSelected,
              triggerBuilder: (_, toggle) => _TopBarPillButton(
                buttonKey: const Key('login-language-switcher'),
                tooltip: l10n.settingsLanguageTitle,
                icon: Icons.language_rounded,
                label: currentLanguage == AppLanguage.en
                    ? l10n.settingsLanguageEnglish
                    : l10n.settingsLanguageSimplifiedChinese,
                enabled: enabled,
                onTap: toggle,
              ),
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

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: spacing.xxxl,
          height: spacing.xxxl,
          padding: EdgeInsets.all(spacing.xs / 2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surfaceElevated.withValues(alpha: dark ? 0.18 : 0.74),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/brand/sakuramedia-logo.png',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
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
}

/// 复用统一环境光背景并叠加轻量品牌水印。
class LoginAtmosphere extends StatelessWidget {
  const LoginAtmosphere({super.key});

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final viewport = MediaQuery.sizeOf(context);
    final markSize = (viewport.width * 0.42).clamp(200.0, 480.0);

    return ExcludeSemantics(
      child: IgnorePointer(
        child: AppAmbientBackdrop(
          child: highContrast
              ? null
              : Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: EdgeInsets.only(top: context.appSpacing.xxxl),
                    child: Opacity(
                      opacity: dark ? 0.06 : 0.08,
                      child: Image.asset(
                        'assets/brand/sakuramedia-logo.png',
                        width: markSize,
                        height: markSize,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
        ),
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

    return _AnchoredChoiceMenu<String>(
      options: [
        for (final item in _protocols)
          (item, '$item://', null, Key('login-protocol-$item')),
      ],
      selected: protocol,
      minWidth: 132,
      maxWidth: 200,
      estimatedHeight: _protocols.length * formTokens.menuItemHeight,
      maxHeight: formTokens.menuMaxHeight,
      itemMinHeight: formTokens.menuItemHeight,
      itemPadding: EdgeInsets.symmetric(
        horizontal: formTokens.fieldHorizontalPadding,
      ),
      borderRadius: context.appRadius.smBorder,
      onSelected: onChanged,
      triggerBuilder: (isOpen, toggle) => AppInteractiveSurface(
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
    );
  }
}

class _AnchoredChoiceMenu<T> extends StatelessWidget {
  const _AnchoredChoiceMenu({
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.triggerBuilder,
    required this.estimatedHeight,
    required this.maxHeight,
    required this.borderRadius,
    this.width,
    this.minWidth = 160,
    this.maxWidth = 320,
    this.itemMinHeight = 44,
    this.itemPadding,
  });

  final List<(T value, String label, IconData? icon, Key? key)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget Function(bool isOpen, VoidCallback toggle) triggerBuilder;
  final double? width;
  final double minWidth;
  final double maxWidth;
  final double estimatedHeight;
  final double maxHeight;
  final BorderRadius borderRadius;
  final double itemMinHeight;
  final EdgeInsetsGeometry? itemPadding;

  @override
  Widget build(BuildContext context) {
    return AppGlassAnchoredMenu(
      width: width,
      minWidth: minWidth,
      maxWidth: maxWidth,
      estimatedHeight: estimatedHeight,
      maxHeight: maxHeight,
      borderRadius: borderRadius,
      triggerBuilder: (_, isOpen, toggle) => triggerBuilder(isOpen, toggle),
      contentBuilder: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, label, icon, key) in options)
            AppGlassMenuRow(
              key: key,
              leading: icon == null
                  ? null
                  : Icon(
                      icon,
                      size: context.appComponentTokens.iconSizeSm,
                      color: context.appTextPalette.secondary,
                    ),
              title: Text(label),
              selected: value == selected,
              showCheckmark: true,
              minHeight: itemMinHeight,
              padding: itemPadding,
              onTap: () {
                close();
                onSelected(value);
              },
            ),
        ],
      ),
    );
  }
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
