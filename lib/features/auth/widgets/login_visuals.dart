import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/appearance_providers.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/settings/widgets/network_proxy_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/decor/app_ambient_backdrop.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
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
            if (!kIsWeb)
              _AnchoredChoiceMenu<AppSurfaceStyle>(
                options: [
                  (
                    AppSurfaceStyle.liquid,
                    l10n.appearanceSurfaceLiquid,
                    Icons.auto_awesome_rounded,
                  ),
                  (
                    AppSurfaceStyle.flat,
                    l10n.appearanceSurfaceFlat,
                    Icons.layers_outlined,
                  ),
                ],
                selected: currentSurface,
                width: 180,
                estimatedHeight: 88,
                maxHeight: 220,
                borderRadius: context.appRadius.mdBorder,
                onSelected: ref
                    .read(appearanceProvider.notifier)
                    .setSurfaceStyle,
                triggerBuilder: (_, toggle) => _TopBarPillButton(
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
                ),
                (AppLanguage.en, l10n.settingsLanguageEnglish, null),
              ],
              selected: currentLanguage,
              width: 180,
              estimatedHeight: 88,
              maxHeight: 220,
              borderRadius: context.appRadius.mdBorder,
              onSelected: onLanguageSelected,
              triggerBuilder: (_, toggle) => _TopBarPillButton(
                tooltip: l10n.settingsLanguageTitle,
                icon: Icons.language_rounded,
                label: currentLanguage == AppLanguage.en
                    ? l10n.settingsLanguageEnglish
                    : l10n.settingsLanguageSimplifiedChinese,
                enabled: enabled,
                onTap: toggle,
              ),
            ),
            if (!kIsWeb)
              _TopBarPillButton(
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
      options: [for (final item in _protocols) (item, '$item://', null)],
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

AppNoticeCard _firstRunNoticeCard(AppLocalizations l10n) => AppNoticeCard(
  leadingIcon: Icons.dns_outlined,
  title: l10n.loginFirstRunTitle,
  description: l10n.loginFirstRunDescription,
);

/// 宽屏登录页左侧品牌 Hero 与首次部署引导卡。
class LoginHeroSection extends StatelessWidget {
  const LoginHeroSection({
    super.key,
    required this.width,
    required this.showFirstRunNotice,
    required this.enabled,
    required this.onOpenDeployGuide,
    required this.onDismissFirstRun,
  });

  final double width;
  final bool showFirstRunNotice;
  final bool enabled;
  final VoidCallback onOpenDeployGuide;
  final VoidCallback onDismissFirstRun;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.loginHeroEyebrow,
              style: context.appText.micro.copyWith(
                fontWeight: FontWeight.w500,
                letterSpacing: 2.2,
              ),
            ),
            SizedBox(height: spacing.lg),
            Text(
              l10n.loginHeroTitle,
              style: context.appText.displayHuge.copyWith(
                height: 1.16,
                letterSpacing: -1,
              ),
            ),
            SizedBox(height: spacing.lg),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Text(
                l10n.loginHeroDescription,
                style: context.appText.bodySoft.copyWith(height: 1.7),
              ),
            ),
            if (showFirstRunNotice) ...[
              SizedBox(height: spacing.xl),
              _firstRunNoticeCard(l10n),
              SizedBox(height: spacing.sm),
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                children: [
                  AppTextButton(
                    label: l10n.loginViewDeployGuide,
                    icon: Icon(
                      Icons.open_in_new_rounded,
                      size: context.appComponentTokens.iconSizeSm,
                    ),
                    size: AppTextButtonSize.small,
                    onPressed: enabled ? onOpenDeployGuide : null,
                  ),
                  AppTextButton(
                    label: l10n.loginHaveServer,
                    size: AppTextButtonSize.small,
                    onPressed: enabled ? onDismissFirstRun : null,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 紧凑布局顶部的首次部署引导入口行，点击弹出详情弹窗/抽屉。
class LoginCompactFirstRunEntry extends StatelessWidget {
  const LoginCompactFirstRunEntry({
    super.key,
    required this.platform,
    required this.enabled,
    required this.onOpenDeployGuide,
    required this.onDismiss,
  });

  final AppPlatform platform;
  final bool enabled;
  final VoidCallback onOpenDeployGuide;
  final VoidCallback onDismiss;

  Future<void> _showDetails(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showAppAdaptiveModal<void>(
      context: context,
      desktopWidth: 440,
      mobileMaxHeightFactor: 0.8,
      variant: platform == AppPlatform.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      builder: (modalContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _firstRunNoticeCard(l10n),
          SizedBox(height: modalContext.appSpacing.lg),
          AppButton(
            label: l10n.loginViewDeployGuide,
            variant: AppButtonVariant.primary,
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: onOpenDeployGuide,
          ),
          SizedBox(height: modalContext.appSpacing.sm),
          AppTextButton(
            label: l10n.loginHaveServer,
            onPressed: () {
              Navigator.of(modalContext).pop();
              onDismiss();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final iconSize = context.appComponentTokens.iconSizeSm;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: AppTextButton(
              label: l10n.loginFirstRunTitle,
              icon: Icon(Icons.dns_outlined, size: iconSize),
              trailingIcon: Icon(Icons.chevron_right_rounded, size: iconSize),
              size: AppTextButtonSize.small,
              emphasis: AppTextButtonEmphasis.accent,
              onPressed: enabled ? () => _showDetails(context) : null,
            ),
          ),
        ),
        SizedBox(width: context.appSpacing.xs),
        AppIconButton(
          tooltip: l10n.commonClose,
          icon: Icon(Icons.close_rounded, size: iconSize),
          onPressed: enabled ? onDismiss : null,
        ),
      ],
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

  final List<(T value, String label, IconData? icon)> options;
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
          for (final (value, label, icon) in options)
            AppGlassMenuRow(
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
    required this.tooltip,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.showArrow = true,
    this.showLabel = true,
  });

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
