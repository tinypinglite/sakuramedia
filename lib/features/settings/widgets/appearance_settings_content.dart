import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/appearance_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

/// 外观设置的共用内容；移动与桌面使用同一份偏好读写逻辑。
class AppearanceSettingsContent extends ConsumerWidget {
  const AppearanceSettingsContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final appearance = ref.watch(appearanceProvider);
    final controller = ref.read(appearanceProvider.notifier);
    final themeMode = appearance.themeMode;
    final isMacOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.appearanceDescription, style: context.appText.caption),
        SizedBox(height: spacing.lg),
        Text(l10n.appearanceThemeMode, style: context.appText.bodyMid),
        SizedBox(height: spacing.sm),
        AppSettingsGroup(
          children: [
            AppSettingCell(
              key: const Key('appearance-mode-system'),
              icon: Icons.brightness_auto_outlined,
              title: l10n.appearanceSystem,
              trailing: themeMode == ThemeMode.system
                  ? const _SelectionCheckMark()
                  : null,
              onTap: () => unawaited(controller.setThemeMode(ThemeMode.system)),
            ),
            AppSettingCell(
              key: const Key('appearance-mode-light'),
              icon: Icons.light_mode_outlined,
              title: l10n.appearanceLight,
              trailing: themeMode == ThemeMode.light
                  ? const _SelectionCheckMark()
                  : null,
              onTap: () => unawaited(controller.setThemeMode(ThemeMode.light)),
            ),
            AppSettingCell(
              key: const Key('appearance-mode-dark'),
              icon: Icons.dark_mode_outlined,
              title: l10n.appearanceDark,
              trailing: themeMode == ThemeMode.dark
                  ? const _SelectionCheckMark()
                  : null,
              onTap: () => unawaited(controller.setThemeMode(ThemeMode.dark)),
            ),
          ],
        ),
        SizedBox(height: spacing.xl),
        Text(l10n.appearanceThemeColor, style: context.appText.bodyMid),
        SizedBox(height: spacing.sm),
        AppSettingsGroup(
          footer: l10n.appearanceThemeColorFooter,
          children: [
            for (final themeColor in AppThemeColor.values)
              AppSettingCell(
                key: Key('appearance-theme-color-${themeColor.id}'),
                title: themeColor.labelFor(l10n),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ThemeColorSwatch(
                      color: themeColor
                          .forBrightness(Theme.of(context).brightness)
                          .primary,
                    ),
                    if (appearance.themeColor.id == themeColor.id) ...[
                      SizedBox(width: spacing.sm),
                      const _SelectionCheckMark(),
                    ],
                  ],
                ),
                onTap: () => unawaited(controller.setThemeColor(themeColor)),
              ),
          ],
        ),
        SizedBox(height: spacing.xl),
        Text(l10n.appearanceSurfaceStyle, style: context.appText.bodyMid),
        SizedBox(height: spacing.sm),
        AppSettingsGroup(
          footer: l10n.appearanceSurfaceStyleDescription,
          children: [
            AppSettingCell(
              key: const Key('appearance-surface-liquid'),
              icon: Icons.auto_awesome_rounded,
              title: l10n.appearanceSurfaceLiquid,
              subtitle: l10n.appearanceSurfaceLiquidDescription,
              trailing: appearance.surfaceStyle == AppSurfaceStyle.liquid
                  ? const _SelectionCheckMark()
                  : null,
              onTap: () =>
                  unawaited(controller.setSurfaceStyle(AppSurfaceStyle.liquid)),
            ),
            AppSettingCell(
              key: const Key('appearance-surface-flat'),
              icon: Icons.layers_outlined,
              title: l10n.appearanceSurfaceFlat,
              subtitle: l10n.appearanceSurfaceFlatDescription,
              trailing: appearance.surfaceStyle == AppSurfaceStyle.flat
                  ? const _SelectionCheckMark()
                  : null,
              onTap: () =>
                  unawaited(controller.setSurfaceStyle(AppSurfaceStyle.flat)),
            ),
          ],
        ),
        if (isMacOS) ...[
          SizedBox(height: spacing.xl),
          Text(l10n.appearanceMacosWindow, style: context.appText.bodyMid),
          SizedBox(height: spacing.sm),
          AppSettingsGroup(
            footer: l10n.appearanceWindowVibrancyFooter,
            children: [
              AppSettingCell(
                key: const Key('appearance-window-vibrancy'),
                icon: Icons.blur_on_rounded,
                title: l10n.appearanceWindowVibrancy,
                subtitle: l10n.appearanceWindowVibrancyDescription,
                trailing: AppSwitch(
                  key: const Key('appearance-window-vibrancy-switch'),
                  value: appearance.windowVibrancy,
                  onChanged: (value) =>
                      unawaited(controller.setWindowVibrancy(value)),
                ),
                onTap: () => unawaited(
                  controller.setWindowVibrancy(!appearance.windowVibrancy),
                ),
              ),
            ],
          ),
        ],
        SizedBox(height: spacing.xl),
        const LanguageSettingsContent(),
      ],
    );
  }
}

/// 界面语言设置：保存到后端与本机，切换后立即使 UI 生效。
class LanguageSettingsContent extends ConsumerStatefulWidget {
  const LanguageSettingsContent({super.key});

  @override
  ConsumerState<LanguageSettingsContent> createState() =>
      _LanguageSettingsContentState();
}

class _LanguageSettingsContentState
    extends ConsumerState<LanguageSettingsContent> {
  bool _isSaving = false;

  Future<void> _select(AppLanguage language) async {
    if (_isSaving || ref.read(appLanguageControllerProvider) == language) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _isSaving = true);
    try {
      final account = await ref
          .read(accountApiProvider)
          .updateLanguage(language.apiTag);
      final savedLanguage = AppLanguage.tryFromTag(account.language);
      if (savedLanguage != language) {
        if (mounted) {
          showToast(
            l10n.settingsLanguageUpdateFailed,
            tone: AppToastTone.error,
          );
        }
        return;
      }
      await ref
          .read(appLanguageControllerProvider.notifier)
          .setLanguage(language);
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.settingsLanguageUpdateFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final current = ref.watch(appLanguageControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.settingsLanguageTitle, style: context.appText.bodyMid),
        SizedBox(height: spacing.sm),
        AppSettingsGroup(
          footer: l10n.settingsLanguageHint,
          children: [
            for (final language in AppLanguage.values)
              AppSettingCell(
                key: Key('settings-language-${language.apiTag}'),
                icon: Icons.translate_rounded,
                title: _label(l10n, language),
                trailing: current == language
                    ? const _SelectionCheckMark()
                    : null,
                onTap: _isSaving ? null : () => unawaited(_select(language)),
              ),
          ],
        ),
      ],
    );
  }

  String _label(AppLocalizations l10n, AppLanguage language) {
    return switch (language) {
      AppLanguage.zhCN => l10n.settingsLanguageSimplifiedChinese,
      AppLanguage.en => l10n.settingsLanguageEnglish,
    };
  }
}

class _ThemeColorSwatch extends StatelessWidget {
  const _ThemeColorSwatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = context.appComponentTokens.iconSizeLg;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: context.appColors.borderSubtle),
      ),
    );
  }
}

class _SelectionCheckMark extends StatelessWidget {
  const _SelectionCheckMark();

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.check_circle_rounded,
      size: context.appComponentTokens.iconSizeMd,
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
