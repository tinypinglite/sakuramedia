import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/plugins/data/dto/plugin_dto.dart';
import 'package:sakuramedia/features/plugins/presentation/plugin_management_actions.dart';
import 'package:sakuramedia/features/plugins/presentation/plugin_placeholders.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugins_provider.dart';
import 'package:sakuramedia/features/plugins/presentation/providers/plugins_state.dart';
import 'package:sakuramedia/features/plugins/presentation/widgets/plugin_market_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 插件管理页（桌面设置分栏 + 移动独立页共用，通过 [mobile] 区分布局）。
class PluginsPage extends ConsumerStatefulWidget {
  const PluginsPage({super.key, required this.mobile, this.active = true});

  final bool mobile;
  final bool active;

  @override
  ConsumerState<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends ConsumerState<PluginsPage>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;

  PluginManagementActions get _actions =>
      PluginManagementActions(context: context, ref: ref);

  @override
  void initState() {
    super.initState();
    if (!widget.mobile) {
      _tabController = TabController(length: 2, vsync: this);
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() {
    if (!widget.mobile && _tabController?.index == 1) {
      return _actions.refreshMarket();
    }
    return _actions.refresh();
  }

  Future<void> _showMobileActions(PluginSummaryDto plugin) async {
    final update = ref.read(pluginsProvider).value?.updates[plugin.pluginId];
    final action = await _showMobilePluginActionsDrawer(
      context,
      plugin: plugin,
      update: update,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _MobilePluginAction.toggle:
        await _actions.toggle(plugin, !plugin.enabled);
      case _MobilePluginAction.update:
        final latestUpdate = ref
            .read(pluginsProvider)
            .value
            ?.updates[plugin.pluginId];
        if (latestUpdate != null) {
          await _actions.upgrade(plugin, latestUpdate);
        }
      case _MobilePluginAction.test:
        unawaited(_actions.openTest(plugin));
      case _MobilePluginAction.delete:
        await _actions.remove(plugin);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final asyncPlugins = ref.watch(pluginsProvider);
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    if (!widget.mobile) {
      return AppPageRefreshScope(
        onRefresh: _onRefresh,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: AppTabBar(
                    key: const Key('plugins-tab-bar'),
                    controller: _tabController!,
                    onTap: (_) => setState(() {}),
                    tabs: [
                      Tab(text: l10n.pluginsTabInstalled),
                      Tab(text: l10n.pluginsTabMarket),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.lg),
            if (_tabController!.index == 0)
              _buildInstalled(context, asyncPlugins)
            else
              const PluginMarketContent(mobile: false),
          ],
        ),
      );
    }

    return _buildInstalled(context, asyncPlugins);
  }

  Widget _buildInstalled(
    BuildContext context,
    AsyncValue<PluginsState> asyncPlugins,
  ) {
    final mobile = widget.mobile;
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final state = asyncPlugins.value;
    final errorMessage = asyncPlugins.hasError
        ? apiErrorMessage(
            asyncPlugins.error!,
            fallback: l10n.pluginsLoadFailedFallback,
            l10n: l10n,
          )
        : null;

    if (!mobile && errorMessage != null) {
      return AppSectionError(
        title: l10n.pluginsLoadFailed,
        message: errorMessage,
        onRetry: _actions.refresh,
      );
    }

    final isLoading = mobile
        ? asyncPlugins.isLoading && state == null
        : state == null;
    final display = isLoading ? pluginsPlaceholderState() : state;
    final busy =
        state?.isInstalling == true ||
        state?.isCheckingUpdates == true ||
        state?.busyPluginIds.isNotEmpty == true;
    final installBusy =
        state?.isInstalling == true || state?.busyPluginIds.isNotEmpty == true;
    final actionUnavailable =
        mobile && (asyncPlugins.isLoading || asyncPlugins.hasError);

    final noticeCard = AppNoticeCard(
      key: Key(
        mobile ? 'mobile-plugins-restart-notice' : 'plugins-restart-notice',
      ),
      leadingIcon: Icons.info_outline_rounded,
      title: mobile ? l10n.pluginsManagementTitle : null,
      description: mobile
          ? l10n.pluginsManageNotice
          : l10n.pluginsRestartNotice,
      stats: mobile
          ? [
              AppNoticeStat(
                label: l10n.pluginsTabInstalled,
                value: formatAppCount(state?.plugins.length ?? 0),
                valueStyle: context.appText.title,
              ),
              AppNoticeStat(
                label: l10n.pluginsUpdatableStat,
                value: formatAppCount(state?.updates.length ?? 0),
                valueStyle: context.appText.title,
              ),
            ]
          : const <AppNoticeStat>[],
    );

    final checkUpdatesButton = AppButton(
      key: Key(
        mobile
            ? 'mobile-plugins-check-updates-button'
            : 'plugins-check-updates-button',
      ),
      label: l10n.pluginsCheckUpdates,
      size: mobile ? AppButtonSize.medium : AppButtonSize.small,
      icon: const Icon(Icons.system_update_outlined),
      isLoading: state?.isCheckingUpdates == true,
      onPressed: actionUnavailable || busy ? null : _actions.checkUpdates,
    );

    final installButton = AppButton(
      key: Key(
        mobile ? 'mobile-plugins-install-button' : 'plugins-install-button',
      ),
      label: l10n.pluginInstallTitle,
      variant: AppButtonVariant.primary,
      size: mobile ? AppButtonSize.medium : AppButtonSize.small,
      icon: const Icon(Icons.upload_file_outlined),
      isLoading: state?.isInstalling == true,
      onPressed: actionUnavailable || installBusy ? null : _actions.install,
    );

    Widget buildEmptyState() {
      final empty = AppEmptyState(
        key: mobile ? null : const Key('plugins-empty-state'),
        icon: Icons.extension_outlined,
        title: l10n.pluginsEmptyTitle,
        message: mobile
            ? l10n.pluginsEmptyMessageMobile
            : l10n.pluginsEmptyMessage,
      );
      if (!mobile) return empty;
      return AppContentCard(
        key: const Key('mobile-plugins-empty-state'),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xl,
        ),
        child: empty,
      );
    }

    if (!mobile) {
      final loaded = display!;
      return AppSkeletonizer(
        enabled: isLoading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            noticeCard,
            SizedBox(height: spacing.lg),
            Row(
              children: [
                checkUpdatesButton,
                SizedBox(width: spacing.sm),
                // 主行动保留品牌底色会显得「加载中也可用」，用 shade 随骨架一起灰化。
                Skeleton.shade(child: installButton),
                SizedBox(width: spacing.md),
                Text(
                  l10n.pluginsZipSupport,
                  style: context.appText.captionMuted,
                ),
              ],
            ),
            SizedBox(height: spacing.lg),
            if (loaded.plugins.isEmpty)
              buildEmptyState()
            else
              AppContentCard(
                key: const Key('plugins-list-card'),
                title: l10n.pluginsInstalledTitle,
                headerTrailing: AppBadge(
                  label: l10n.pluginsCount(loaded.plugins.length),
                  tone: AppBadgeTone.neutral,
                ),
                padding: EdgeInsets.all(spacing.lg),
                headerBottomSpacing: spacing.sm,
                child: _buildPluginList(context, loaded),
              ),
          ],
        ),
      );
    }

    final Widget mobileBody;
    if (isLoading || (state != null && state.plugins.isNotEmpty)) {
      mobileBody = AppSkeletonizer(
        enabled: isLoading,
        child: _buildPluginList(context, display!),
      );
    } else if (errorMessage != null) {
      mobileBody = AppMobileSectionError(
        key: const Key('mobile-plugins-error-state'),
        title: l10n.pluginsLoadFailed,
        message: errorMessage,
        onRetry: _actions.refresh,
        retryButtonKey: const Key('mobile-plugins-retry-button'),
      );
    } else {
      mobileBody = buildEmptyState();
    }

    return ColoredBox(
      key: const Key('mobile-settings-plugins'),
      color: context.appColors.surfaceCard,
      child: Column(
        children: [
          Expanded(
            child: AppAdaptiveRefreshScrollView(
              onRefresh: _actions.refresh,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.lg),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        noticeCard,
                        SizedBox(height: spacing.md),
                        Row(
                          children: [
                            Expanded(child: checkUpdatesButton),
                            SizedBox(width: spacing.sm),
                            Expanded(
                              child: Text(
                                state == null
                                    ? l10n.pluginsLoadingList
                                    : state.updates.isEmpty
                                    ? l10n.pluginsCheckReleaseUpdates
                                    : l10n.pluginsUpdatesFound(
                                        state.updates.length,
                                      ),
                                textAlign: TextAlign.end,
                                style: context.appText.captionMuted,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: spacing.md),
                        mobileBody,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.md),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    key: const Key('mobile-plugins-market-button'),
                    label: l10n.pluginsMarket,
                    variant: AppButtonVariant.secondary,
                    icon: const Icon(Icons.storefront_outlined),
                    onPressed: () =>
                        MobileRoutes.settingsPluginMarket().push(context),
                  ),
                ),
                SizedBox(width: spacing.sm),
                Expanded(child: installButton),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPluginList(BuildContext context, PluginsState state) {
    final spacing = context.appSpacing;
    final actions = _actions;
    return Column(
      crossAxisAlignment: widget.mobile
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < state.plugins.length; i++) ...[
          if (i > 0)
            widget.mobile
                ? SizedBox(height: spacing.sm)
                : Divider(
                    height: 1,
                    indent: spacing.xl,
                    color: context.appColors.borderSubtle,
                  ),
          _PluginItem(
            plugin: state.plugins[i],
            update: state.updates[state.plugins[i].pluginId],
            busy: state.busyPluginIds.contains(state.plugins[i].pluginId),
            disabled:
                state.busyPluginIds.contains(state.plugins[i].pluginId) ||
                state.isInstalling ||
                state.isCheckingUpdates,
            mobile: widget.mobile,
            actions: actions,
            onMobileMore: widget.mobile
                ? () => unawaited(_showMobileActions(state.plugins[i]))
                : null,
          ),
        ],
      ],
    );
  }
}

bool _canTestPlugin(PluginSummaryDto plugin) =>
    plugin.enabled &&
    plugin.loadStatus == 'ok' &&
    plugin.testCapabilities.isNotEmpty;

/// 已安装插件条目：桌面为列表行，移动端为独立卡片。
class _PluginItem extends StatelessWidget {
  const _PluginItem({
    required this.plugin,
    required this.update,
    required this.busy,
    required this.disabled,
    required this.mobile,
    required this.actions,
    this.onMobileMore,
  });

  final PluginSummaryDto plugin;
  final PluginReleaseUpdate? update;
  final bool busy;
  final bool disabled;
  final bool mobile;
  final PluginManagementActions actions;
  final VoidCallback? onMobileMore;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final openSettings = disabled
        ? null
        : () => unawaited(actions.openSettings(plugin, mobile: mobile));
    final titleText = Text(
      plugin.displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.appText.bodyMid,
    );
    final loadErrorChip = plugin.loadStatus == 'error'
        ? Tooltip(
            message: plugin.loadError ?? l10n.pluginsLoadErrorTooltip,
            child: AppStatusChip(
              label: l10n.pluginsLoadErrorBadge,
              palette: AppStatusChipPalette.forSemantic(
                AppStatusSemantic.error,
              ),
              dense: true,
            ),
          )
        : null;
    final versionLine = Text(
      'v${plugin.version} · ${plugin.pluginId}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: mobile ? context.appText.caption : context.appText.captionMuted,
    );
    final icon = mobile
        ? Container(
            width: context.appComponentTokens.iconSizeXl + spacing.md,
            height: context.appComponentTokens.iconSizeXl + spacing.md,
            decoration: BoxDecoration(
              color: context.appColors.surfaceMuted,
              borderRadius: context.appRadius.mdBorder,
            ),
            child: Icon(
              Icons.extension_outlined,
              color: context.appTextPalette.secondary,
              size: context.appComponentTokens.iconSizeMd,
            ),
          )
        : Icon(
            Icons.extension_outlined,
            size: context.appComponentTokens.iconSizeMd,
            color: context.appTextPalette.muted,
          );

    if (mobile) {
      return AppContentCard(
        key: Key('mobile-plugin-card-${plugin.pluginId}'),
        padding: EdgeInsets.zero,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: AppInteractiveSurface(
                  enabled: !disabled,
                  key: Key('mobile-plugin-card-body-${plugin.pluginId}'),
                  onTap: openSettings,
                  child: Padding(
                    padding: EdgeInsets.all(spacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        icon,
                        SizedBox(width: spacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: spacing.xs,
                                runSpacing: spacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  titleText,
                                  AppStatusChip(
                                    label: plugin.enabled
                                        ? l10n.pluginsEnabled
                                        : l10n.pluginsDisabled,
                                    palette: AppStatusChipPalette.forSemantic(
                                      plugin.enabled
                                          ? AppStatusSemantic.success
                                          : AppStatusSemantic.neutral,
                                    ),
                                    dense: true,
                                  ),
                                  ?loadErrorChip,
                                  if (update != null)
                                    AppStatusChip(
                                      label: l10n.pluginsUpdateAvailable,
                                      palette: AppStatusChipPalette.forSemantic(
                                        AppStatusSemantic.warning,
                                      ),
                                      dense: true,
                                    ),
                                ],
                              ),
                              SizedBox(height: spacing.xs),
                              versionLine,
                              if (plugin.loadStatus == 'error' &&
                                  plugin.loadError != null &&
                                  plugin.loadError!.trim().isNotEmpty) ...[
                                SizedBox(height: spacing.xs),
                                Text(
                                  plugin.loadError!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.appText.captionError,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: spacing.sm, right: spacing.sm),
              child: AppIconButton(
                key: Key('mobile-plugin-more-${plugin.pluginId}'),
                tooltip: l10n.pluginsMoreActions,
                semanticLabel: l10n.pluginsManageSemantic(plugin.displayName),
                icon: const Icon(Icons.more_horiz_rounded),
                onPressed: disabled ? null : onMobileMore,
              ),
            ),
          ],
        ),
      );
    }

    return AppInteractiveSurface(
      enabled: !disabled,
      key: Key('plugin-row-${plugin.pluginId}'),
      onTap: openSettings,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.md),
        child: Row(
          children: [
            icon,
            SizedBox(width: spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: titleText),
                      if (loadErrorChip != null) ...[
                        SizedBox(width: spacing.sm),
                        loadErrorChip,
                      ],
                    ],
                  ),
                  SizedBox(height: spacing.xs / 2),
                  versionLine,
                ],
              ),
            ),
            SizedBox(width: spacing.md),
            if (update != null) ...[
              AppButton(
                key: Key('plugin-upgrade-button-${plugin.pluginId}'),
                label: l10n.pluginsUpdateAction,
                variant: AppButtonVariant.primary,
                size: AppButtonSize.xSmall,
                onPressed: disabled
                    ? null
                    : () => unawaited(actions.upgrade(plugin, update!)),
              ),
              SizedBox(width: spacing.xs),
            ],
            if (busy)
              const AppInlineSpinner()
            else
              AppSwitch(
                key: Key('plugin-enabled-switch-${plugin.pluginId}'),
                value: plugin.enabled,
                onChanged: disabled
                    ? null
                    : (enabled) => unawaited(actions.toggle(plugin, enabled)),
              ),
            SizedBox(width: spacing.xs),
            if (_canTestPlugin(plugin)) ...[
              AppIconButton(
                key: Key('plugin-test-button-${plugin.pluginId}'),
                tooltip: l10n.pluginsTestCapabilities,
                semanticLabel: l10n.pluginsTestCapabilities,
                icon: const Icon(Icons.science_outlined),
                onPressed: disabled
                    ? null
                    : () => unawaited(actions.openTest(plugin)),
              ),
              SizedBox(width: spacing.xs),
            ],
            AppIconButton(
              key: Key('plugin-remove-button-${plugin.pluginId}'),
              tooltip: l10n.pluginDeleteTitle,
              semanticLabel: l10n.pluginsDeleteSemantic(plugin.displayName),
              icon: const Icon(Icons.delete_outline_rounded),
              iconColor: context.appTextPalette.error,
              onPressed: disabled
                  ? null
                  : () => unawaited(actions.remove(plugin)),
            ),
            SizedBox(width: spacing.xs),
            Icon(
              Icons.chevron_right_rounded,
              size: context.appComponentTokens.iconSizeSm,
              color: context.appTextPalette.muted,
            ),
          ],
        ),
      ),
    );
  }
}

enum _MobilePluginAction { toggle, update, test, delete }

Future<_MobilePluginAction?> _showMobilePluginActionsDrawer(
  BuildContext context, {
  required PluginSummaryDto plugin,
  required PluginReleaseUpdate? update,
}) {
  return showAppBottomDrawer<_MobilePluginAction>(
    context: context,
    drawerKey: Key('mobile-plugin-actions-drawer-${plugin.pluginId}'),
    maxHeightFactor: 0.58,
    builder: (drawerContext) {
      final spacing = drawerContext.appSpacing;
      final l10n = AppLocalizations.of(drawerContext);

      Widget actionRow({
        required Key key,
        required IconData icon,
        required String label,
        required _MobilePluginAction action,
        bool danger = false,
      }) {
        final palette = drawerContext.appTextPalette;
        final foreground = danger ? palette.error : palette.primary;
        return Material(
          key: key,
          color: Colors.transparent,
          child: AppInteractiveSurface(
            onTap: () => Navigator.of(drawerContext).pop(action),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.md),
              child: Row(
                children: [
                  Icon(icon, color: foreground),
                  SizedBox(width: spacing.md),
                  Expanded(
                    child: Text(
                      label,
                      style: danger
                          ? drawerContext.appText.body.copyWith(
                              color: palette.error,
                            )
                          : drawerContext.appText.body,
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: palette.muted),
                ],
              ),
            ),
          ),
        );
      }

      return AppBottomDrawerScrollRegion(
        builder: (context, controller) => SingleChildScrollView(
          controller: controller,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(plugin.displayName, style: context.appText.subtitle),
              SizedBox(height: spacing.xs),
              Text(l10n.pluginsActionsTitle, style: context.appText.caption),
              SizedBox(height: spacing.md),
              actionRow(
                key: Key('mobile-plugin-toggle-${plugin.pluginId}'),
                icon: plugin.enabled
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                label: plugin.enabled
                    ? l10n.pluginsDisable
                    : l10n.pluginsEnable,
                action: _MobilePluginAction.toggle,
              ),
              if (update != null)
                actionRow(
                  key: Key('mobile-plugin-update-${plugin.pluginId}'),
                  icon: Icons.system_update_outlined,
                  label: l10n.pluginsUpdateTo(update.version),
                  action: _MobilePluginAction.update,
                ),
              if (_canTestPlugin(plugin))
                actionRow(
                  key: Key('mobile-plugin-test-${plugin.pluginId}'),
                  icon: Icons.science_outlined,
                  label: l10n.pluginsTestCapabilities,
                  action: _MobilePluginAction.test,
                ),
              actionRow(
                key: Key('mobile-plugin-delete-${plugin.pluginId}'),
                icon: Icons.delete_outline_rounded,
                label: l10n.pluginDeleteTitle,
                action: _MobilePluginAction.delete,
                danger: true,
              ),
            ],
          ),
        ),
      );
    },
  );
}
