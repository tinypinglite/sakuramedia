import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_management_actions.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_market_content.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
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
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

/// 插件管理页（桌面设置分栏 + 移动独立页共用，通过 [mobile] 区分布局）。
class PluginsPage extends ConsumerStatefulWidget {
  const PluginsPage({
    super.key,
    required this.mobile,
    this.active = true,
    this.initialTabIndex = 0,
  });

  final bool mobile;
  final bool active;
  final int initialTabIndex;

  @override
  ConsumerState<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends ConsumerState<PluginsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late int _activeTabIndex;

  PluginManagementActions get _actions =>
      PluginManagementActions(context: context, ref: ref);

  @override
  void initState() {
    super.initState();
    _activeTabIndex = widget.initialTabIndex.clamp(0, 1);
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: _activeTabIndex,
    )..addListener(_handleTabChange);
  }

  @override
  void didUpdateWidget(covariant PluginsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      final targetIndex = widget.initialTabIndex.clamp(0, 1);
      _activeTabIndex = targetIndex;
      if (_tabController.index != targetIndex) {
        _tabController.index = targetIndex;
      }
    }
  }

  void _handleTabChange() {
    if (_tabController.index != _activeTabIndex && mounted) {
      setState(() => _activeTabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    super.dispose();
  }

  Future<void> _onRefresh() {
    if (_activeTabIndex == 1) {
      return _actions.refreshMarket();
    }
    return _actions.refresh();
  }

  Future<void> _showMobileActions(PluginSummaryDto plugin) async {
    final l10n = AppLocalizations.of(context);
    final update = ref.read(pluginsProvider).value?.updates[plugin.pluginId];
    final action = await showAppActionMenu<_MobilePluginAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      title: plugin.displayName,
      titleSubtitle: l10n.pluginsActionsTitle,
      items: [
        AppMenuItem(
          value: _MobilePluginAction.toggle,
          label: plugin.enabled ? l10n.pluginsDisable : l10n.pluginsEnable,
          icon: plugin.enabled
              ? Icons.pause_circle_outline_rounded
              : Icons.play_circle_outline_rounded,
        ),
        if (update != null)
          AppMenuItem(
            value: _MobilePluginAction.update,
            label: l10n.pluginsUpdateTo(update.version),
            icon: Icons.system_update_outlined,
          ),
        if (_canTestPlugin(plugin))
          AppMenuItem(
            value: _MobilePluginAction.test,
            label: l10n.pluginsTestCapabilities,
            icon: Icons.science_outlined,
          ),
        AppMenuItem(
          value: _MobilePluginAction.delete,
          label: l10n.pluginDeleteTitle,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
          showDividerBefore: true,
        ),
      ],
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
        await _actions.openTest(plugin);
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

    final tabBarRow = Row(
      children: [
        Expanded(
          child: AppTabBar(
            key: const Key('plugins-tab-bar'),
            controller: _tabController,
            tabs: [
              Tab(text: l10n.pluginsTabInstalled),
              Tab(text: l10n.pluginsTabMarket),
            ],
          ),
        ),
      ],
    );
    final activeTab = _activeTabIndex == 0
        ? _buildInstalled(context, asyncPlugins)
        : PluginMarketContent(mobile: widget.mobile);

    if (!widget.mobile) {
      return AppPageRefreshScope(
        onRefresh: _onRefresh,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tabBarRow,
            SizedBox(height: spacing.lg),
            activeTab,
          ],
        ),
      );
    }

    return Column(
      key: const Key('mobile-settings-plugins'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tabBarRow,
        SizedBox(height: spacing.xs),
        Expanded(child: activeTab),
      ],
    );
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

    final isLoading = asyncPlugins.isLoading && state == null;
    final display = isLoading ? pluginsPlaceholderState() : state;
    final installBusy =
        state?.isInstalling == true || state?.busyPluginIds.isNotEmpty == true;
    final busy = installBusy || state?.isCheckingUpdates == true;
    final actionUnavailable = asyncPlugins.isLoading || asyncPlugins.hasError;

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

    final checkUpdatesBar = Row(
      children: [
        if (mobile) Expanded(child: checkUpdatesButton) else checkUpdatesButton,
        SizedBox(width: spacing.sm),
        Expanded(
          child: Text(
            state == null
                ? l10n.pluginsLoadingList
                : state.updates.isEmpty
                ? l10n.pluginsCheckReleaseUpdates
                : l10n.pluginsUpdatesFound(state.updates.length),
            textAlign: TextAlign.end,
            style: context.appText.captionMuted,
          ),
        ),
      ],
    );

    final installGroup = AppSettingsGroup(
      footer: l10n.pluginsZipSupport,
      children: [
        AppSettingCreateCell(
          key: Key(
            mobile ? 'mobile-plugins-install-button' : 'plugins-install-button',
          ),
          title: l10n.pluginInstallTitle,
          enabled: !(actionUnavailable || installBusy),
          onTap: _actions.install,
        ),
      ],
    );

    final emptyState = AppEmptyState(
      key: mobile ? null : const Key('plugins-empty-state'),
      icon: Icons.extension_outlined,
      title: l10n.pluginsEmptyTitle,
      message: mobile
          ? l10n.pluginsEmptyMessageMobile
          : l10n.pluginsEmptyMessage,
    );

    if (!mobile) {
      final loaded = display!;
      return AppSkeletonizer(
        enabled: isLoading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            noticeCard,
            SizedBox(height: spacing.lg),
            checkUpdatesBar,
            SizedBox(height: spacing.lg),
            if (loaded.plugins.isEmpty)
              emptyState
            else
              _buildPluginList(context, loaded, isLoading: isLoading),
            SizedBox(height: spacing.lg),
            installGroup,
          ],
        ),
      );
    }

    final Widget mobileBody;
    if (isLoading || (state != null && state.plugins.isNotEmpty)) {
      mobileBody = AppSkeletonizer(
        enabled: isLoading,
        child: _buildPluginList(context, display!, isLoading: isLoading),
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
      mobileBody = AppContentCard(
        key: const Key('mobile-plugins-empty-state'),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xl,
        ),
        child: emptyState,
      );
    }

    return AppAdaptiveRefreshScrollView(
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
                checkUpdatesBar,
                SizedBox(height: spacing.md),
                mobileBody,
                SizedBox(height: spacing.md),
                installGroup,
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPluginList(
    BuildContext context,
    PluginsState state, {
    required bool isLoading,
  }) {
    final l10n = AppLocalizations.of(context);
    final actions = _actions;
    final globalBusy = state.isInstalling || state.isCheckingUpdates;
    return AppSettingsGroup(
      key: const Key('plugins-list-card'),
      header: l10n.pluginsInstalledTitle,
      dividerIndent: AppSettingCell.iconDividerIndent(context),
      children: [
        for (final plugin in state.plugins)
          _buildPluginItem(
            context,
            plugin: plugin,
            update: state.updates[plugin.pluginId],
            busy: state.busyPluginIds.contains(plugin.pluginId),
            disabled:
                isLoading ||
                state.busyPluginIds.contains(plugin.pluginId) ||
                globalBusy,
            actions: actions,
          ),
      ],
    );
  }

  Widget _buildPluginItem(
    BuildContext context, {
    required PluginSummaryDto plugin,
    required PluginReleaseUpdate? update,
    required bool busy,
    required bool disabled,
    required PluginManagementActions actions,
  }) {
    final mobile = widget.mobile;
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final openSettings = disabled
        ? null
        : () => actions.openSettings(plugin, mobile: mobile);
    final titleText = Text(
      plugin.displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.appText.bodyMid,
    );
    final hasLoadError = plugin.loadStatus == 'error';
    final loadError = hasLoadError ? plugin.loadError?.trim() : null;
    final loadErrorChip = hasLoadError
        ? Tooltip(
            message: plugin.loadError ?? l10n.pluginsLoadErrorTooltip,
            child: AppStatusChip(
              label: l10n.pluginsLoadErrorBadge,
              palette: AppStatusChipPalette.error(),
              dense: true,
            ),
          )
        : null;
    final versionLine = Text(
      'v${plugin.version} · ${plugin.pluginId}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.appText.captionMuted,
    );
    final switchControl = busy
        ? const AppInlineSpinner()
        : AppSwitch(
            key: Key('plugin-enabled-switch-${plugin.pluginId}'),
            value: plugin.enabled,
            onChanged: disabled
                ? null
                : (enabled) => actions.toggle(plugin, enabled),
          );

    return AppInteractiveSurface(
      enabled: !disabled,
      key: Key('plugin-row-${plugin.pluginId}'),
      onTap: openSettings,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.lg,
          vertical: spacing.md,
        ),
        child: Row(
          children: [
            AppSettingIconBox(
              icon: Icons.extension_outlined,
              color: context.appTextPalette.secondary,
            ),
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
                      ?loadErrorChip,
                      if (mobile && update != null)
                        AppStatusChip(
                          label: l10n.pluginsUpdateAvailable,
                          palette: AppStatusChipPalette.warning(),
                          dense: true,
                        ),
                    ],
                  ),
                  SizedBox(height: spacing.xs / 2),
                  versionLine,
                  if (loadError != null && loadError.isNotEmpty) ...[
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
            SizedBox(width: spacing.md),
            if (!mobile && update != null) ...[
              AppButton(
                key: Key('plugin-upgrade-button-${plugin.pluginId}'),
                label: l10n.pluginsUpdateAction,
                variant: AppButtonVariant.primary,
                size: AppButtonSize.xSmall,
                onPressed: disabled
                    ? null
                    : () => actions.upgrade(plugin, update),
              ),
              SizedBox(width: spacing.xs),
            ],
            switchControl,
            SizedBox(width: spacing.xs),
            if (mobile)
              AppIconButton(
                key: Key('mobile-plugin-more-${plugin.pluginId}'),
                tooltip: l10n.pluginsMoreActions,
                semanticLabel: l10n.pluginsManageSemantic(plugin.displayName),
                icon: const Icon(Icons.more_horiz_rounded),
                onPressed: disabled ? null : () => _showMobileActions(plugin),
              )
            else ...[
              if (_canTestPlugin(plugin)) ...[
                AppIconButton(
                  key: Key('plugin-test-button-${plugin.pluginId}'),
                  tooltip: l10n.pluginsTestCapabilities,
                  semanticLabel: l10n.pluginsTestCapabilities,
                  icon: const Icon(Icons.science_outlined),
                  onPressed: disabled ? null : () => actions.openTest(plugin),
                ),
                SizedBox(width: spacing.xs),
              ],
              AppIconButton(
                key: Key('plugin-remove-button-${plugin.pluginId}'),
                tooltip: l10n.pluginDeleteTitle,
                semanticLabel: l10n.pluginsDeleteSemantic(plugin.displayName),
                icon: const Icon(Icons.delete_outline_rounded),
                iconColor: context.appTextPalette.error,
                onPressed: disabled ? null : () => actions.remove(plugin),
              ),
              SizedBox(width: spacing.xs),
              const AppSettingCellChevron(),
            ],
          ],
        ),
      ),
    );
  }
}

bool _canTestPlugin(PluginSummaryDto plugin) =>
    plugin.enabled &&
    plugin.loadStatus == 'ok' &&
    plugin.testCapabilities.isNotEmpty;

enum _MobilePluginAction { toggle, update, test, delete }
