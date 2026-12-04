import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/app_version_info_state.dart';
import 'package:sakuramedia/app/providers/app_shell_providers.dart';
import 'package:sakuramedia/app/providers/app_update_check_provider.dart';
import 'package:sakuramedia/config/app_release_channels.dart';
import 'package:sakuramedia/features/activity/data/announcements_api.dart';
import 'package:sakuramedia/features/activity/providers/announcement_feed_provider.dart';
import 'package:sakuramedia/features/activity/widgets/announcement_dialogs.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';

/// 账户卡版本入口的数据容器：读取版本、插件更新和前后端更新状态。
class SidebarVersionInfo extends ConsumerStatefulWidget {
  const SidebarVersionInfo({
    super.key,
    required this.onOpenPluginUpdates,
    this.onOpenFeatureGuide,
  });

  final VoidCallback onOpenPluginUpdates;
  final VoidCallback? onOpenFeatureGuide;

  @override
  ConsumerState<SidebarVersionInfo> createState() => _SidebarVersionInfoState();
}

class _SidebarVersionInfoState extends ConsumerState<SidebarVersionInfo> {
  bool _menuOpen = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(appShellSidebarCollapsedProvider, (_, next) {
      if (next && _menuOpen) {
        _menuOpen = false;
        Navigator.of(context, rootNavigator: true).maybePop();
      }
    });

    final version =
        ref.watch(appVersionInfoProvider).value ?? AppVersionInfoState.initial;
    final pluginUpdates = ref.watch(pluginsProvider).value?.updates.length ?? 0;
    final updates = ref.watch(appUpdateCheckProvider);
    final announcements = ref.watch(announcementFeedProvider);

    return SidebarVersionFooter(
      version: version,
      pluginUpdates: pluginUpdates,
      updates: updates,
      announcements: announcements.active,
      hasUnseenAnnouncements: announcements.hasUnseen,
      onOpenAnnouncement: (announcement) => showAnnouncementDetailDialog(
        context: context,
        announcement: announcement,
      ),
      onOpenFrontendRelease: () => openAnnouncementLink(
        context,
        ref,
        AppReleaseChannels.frontendPageUrl,
      ),
      onOpenBackendRelease: () =>
          openAnnouncementLink(context, ref, AppReleaseChannels.backendPageUrl),
      onOpenPluginUpdates: widget.onOpenPluginUpdates,
      onOpenFeatureGuide: widget.onOpenFeatureGuide,
      onMenuOpened: () {
        _menuOpen = true;
        ref.read(announcementFeedProvider.notifier).markSeen();
      },
      onMenuClosed: () => _menuOpen = false,
    );
  }
}

/// 账户卡里的版本入口：常态一行，点开后显示版本和可用更新。
///
/// 只负责展示和局部菜单交互；版本、更新状态与外链打开由容器提供。
class SidebarVersionFooter extends StatelessWidget {
  const SidebarVersionFooter({
    super.key,
    required this.version,
    required this.pluginUpdates,
    required this.updates,
    required this.onOpenFrontendRelease,
    required this.onOpenBackendRelease,
    required this.onOpenPluginUpdates,
    this.onOpenFeatureGuide,
    this.announcements = const <AnnouncementDto>[],
    this.hasUnseenAnnouncements = false,
    this.onOpenAnnouncement,
    this.onMenuOpened,
    this.onMenuClosed,
  });

  final AppVersionInfoState version;
  final int pluginUpdates;
  final AppUpdateCheckState updates;
  final VoidCallback onOpenFrontendRelease;
  final VoidCallback onOpenBackendRelease;
  final VoidCallback onOpenPluginUpdates;
  final VoidCallback? onOpenFeatureGuide;
  final List<AnnouncementDto> announcements;
  final bool hasUnseenAnnouncements;
  final ValueChanged<AnnouncementDto>? onOpenAnnouncement;
  final VoidCallback? onMenuOpened;
  final VoidCallback? onMenuClosed;

  @override
  Widget build(BuildContext context) {
    final hasUpdates =
        updates.hasFrontendUpdate ||
        updates.hasBackendUpdate ||
        pluginUpdates > 0;
    final l10n = appL10n(context);
    final tooltip = hasUnseenAnnouncements
        ? l10n.shellVersionTooltipNotice(version.tooltipLabelFor(l10n))
        : hasUpdates
        ? l10n.shellVersionTooltipUpdate(version.tooltipLabelFor(l10n))
        : version.tooltipLabelFor(l10n);

    return AppGlassAnchoredMenu(
      width: 300,
      minWidth: 300,
      maxWidth: 300,
      estimatedHeight: 360,
      maxHeight: 420,
      borderRadius: context.appRadius.lgBorder,
      onOpen: onMenuOpened,
      onClose: onMenuClosed,
      triggerBuilder: (context, isOpen, toggle) => Tooltip(
        message: tooltip,
        child: Semantics(
          label: tooltip,
          child: AppInteractiveSurface(
            onTap: toggle,
            focusRingRadius: context.appRadius.smBorder,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.appSpacing.sm,
                vertical: context.appSpacing.xs * 1.5,
              ),
              child: Row(
                children: <Widget>[
                  _VersionInfoIcon(
                    hasUpdates: hasUpdates,
                    hasUnseenAnnouncements: hasUnseenAnnouncements,
                  ),
                  SizedBox(width: context.appSpacing.sm),
                  Expanded(
                    child: Text(
                      '${version.frontendVersionLabel} · '
                      '${version.backendVersionLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.micro,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      contentBuilder: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.appSpacing.md,
              context.appSpacing.sm,
              context.appSpacing.md,
              context.appSpacing.xs,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.shellSystemVersion,
                    style: context.appText.bodyBold,
                  ),
                ),
                if (hasUpdates)
                  AppBadge(
                    label: l10n.shellUpdateBadge,
                    tone: AppBadgeTone.primary,
                    size: AppBadgeSize.compact,
                  ),
              ],
            ),
          ),
          _versionRow(
            context,
            l10n.shellClientLabel,
            version.frontendVersionLabel,
          ),
          _versionRow(
            context,
            l10n.shellServerLabel,
            version.backendVersionLabel,
          ),
          if (hasUpdates)
            Padding(
              key: const Key('sidebar-update-notice'),
              padding: EdgeInsets.symmetric(
                horizontal: context.appSpacing.md,
                vertical: context.appSpacing.sm,
              ),
              child: _UpdateSummary(
                frontendUpdateVersion: updates.frontendUpdateVersion,
                backendUpdateVersion: updates.backendUpdateVersion,
                pluginUpdates: pluginUpdates,
              ),
            ),
          if (updates.hasFrontendUpdate)
            _action(
              context,
              label: l10n.shellClientReleasePage,
              onTap: () {
                close();
                onOpenFrontendRelease();
              },
            ),
          if (updates.hasBackendUpdate)
            _action(
              context,
              label: l10n.shellServerReleasePage,
              onTap: () {
                close();
                onOpenBackendRelease();
              },
            ),
          if (pluginUpdates > 0)
            _action(
              context,
              label: l10n.shellViewPluginUpdates,
              onTap: () {
                close();
                onOpenPluginUpdates();
              },
              primary: true,
            ),
          if (onOpenFeatureGuide != null)
            _action(
              context,
              label: l10n.featureGuideEntryLabel,
              onTap: () {
                close();
                onOpenFeatureGuide!();
              },
            ),
          if (announcements.isNotEmpty)
            _announcementSection(context, close: close, l10n: l10n),
        ],
      ),
    );
  }

  Widget _announcementSection(
    BuildContext context, {
    required VoidCallback close,
    required AppLocalizations l10n,
  }) {
    final locale = Localizations.localeOf(context);
    return Padding(
      key: const Key('sidebar-announcements-section'),
      padding: EdgeInsets.only(top: context.appSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.appSpacing.md,
              context.appSpacing.xs,
              context.appSpacing.md,
              context.appSpacing.xs,
            ),
            child: Text(
              l10n.shellAnnouncementsTitle,
              style: context.appText.captionStrong,
            ),
          ),
          for (final announcement in announcements)
            AppGlassMenuRow(
              key: Key('sidebar-announcement-${announcement.id}'),
              leading: Icon(
                announcement.level.icon,
                size: context.appComponentTokens.iconSizeSm,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(announcement.titleFor(locale)),
              subtitle: Text(announcement.bodyFor(locale)),
              trailing: AppBadge(
                label: announcement.level.label(l10n),
                tone: announcement.level.badgeTone,
                size: AppBadgeSize.compact,
              ),
              minHeight: 52,
              onTap: onOpenAnnouncement == null
                  ? null
                  : () {
                      close();
                      onOpenAnnouncement!(announcement);
                    },
            ),
        ],
      ),
    );
  }
}

Widget _versionRow(BuildContext context, String label, String value) {
  return AppGlassMenuRow(
    title: Text(label),
    titleStyle: context.appText.captionMuted,
    trailing: Text(
      value,
      style: context.appText.caption.copyWith(
        fontWeight: FontWeight.w500,
        color: context.appTextPalette.tertiary,
      ),
    ),
    enabled: false,
    minHeight: 32,
  );
}

Widget _action(
  BuildContext context, {
  required String label,
  required VoidCallback onTap,
  bool primary = false,
}) {
  return AppGlassMenuRow(
    title: Text(label),
    titleStyle: primary
        ? context.appText.caption.copyWith(
            fontWeight: FontWeight.w500,
            color: context.appTextPalette.accent,
          )
        : context.appText.caption.copyWith(
            color: context.appTextPalette.primary,
          ),
    minHeight: 36,
    onTap: onTap,
  );
}

class _VersionInfoIcon extends StatelessWidget {
  const _VersionInfoIcon({
    required this.hasUpdates,
    required this.hasUnseenAnnouncements,
  });

  final bool hasUpdates;
  final bool hasUnseenAnnouncements;

  @override
  Widget build(BuildContext context) {
    return Badge(
      key: const Key('sidebar-version-update-dot'),
      isLabelVisible: hasUpdates || hasUnseenAnnouncements,
      smallSize: 6,
      backgroundColor: hasUnseenAnnouncements
          ? context.appTextPalette.error
          : context.appTextPalette.accent,
      child: Icon(
        Icons.info_outline_rounded,
        size: context.appComponentTokens.iconSizeSm,
        color: context.appTextPalette.muted,
      ),
    );
  }
}

class _UpdateSummary extends StatelessWidget {
  const _UpdateSummary({
    required this.frontendUpdateVersion,
    required this.backendUpdateVersion,
    required this.pluginUpdates,
  });

  final String? frontendUpdateVersion;
  final String? backendUpdateVersion;
  final int pluginUpdates;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final details = <String>[
      if (frontendUpdateVersion != null)
        l10n.shellClientVersion(frontendUpdateVersion!),
      if (backendUpdateVersion != null)
        l10n.shellServerVersion(backendUpdateVersion!),
      if (pluginUpdates > 0) l10n.shellPluginUpdateCount(pluginUpdates),
    ].join(' · ');

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: l10n.shellUpdatesAvailable,
            style: context.appText.caption.copyWith(
              fontWeight: FontWeight.w500,
              color: context.appTextPalette.accent,
            ),
          ),
          TextSpan(
            text: '\n$details',
            style: context.appText.micro.copyWith(
              color: context.appTextPalette.accent,
            ),
          ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
