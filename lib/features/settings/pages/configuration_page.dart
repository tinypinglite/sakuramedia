import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/auth/widgets/account_security_content.dart';
import 'package:sakuramedia/features/downloads/pages/download_selection_policy_page.dart';
import 'package:sakuramedia/features/downloads/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/features/media/pages/media_tags_page.dart';
import 'package:sakuramedia/features/movies/widgets/blacklisted_movies_section.dart';
import 'package:sakuramedia/features/player/data/external_player_channel.dart';
import 'package:sakuramedia/features/player/widgets/external_player_settings_content.dart';
import 'package:sakuramedia/features/settings/pages/downloaders_page.dart';
import 'package:sakuramedia/features/settings/pages/indexers_page.dart';
import 'package:sakuramedia/features/settings/pages/media_libraries_page.dart';
import 'package:sakuramedia/features/settings/pages/metadata_sources_page.dart';
import 'package:sakuramedia/features/settings/pages/plugins_page.dart';
import 'package:sakuramedia/features/settings/pages/strm_export_page.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/advanced_settings_section.dart';
import 'package:sakuramedia/features/settings/widgets/appearance_settings_content.dart';
import 'package:sakuramedia/features/settings/widgets/network_proxy_dialog.dart';
import 'package:sakuramedia/features/settings/widgets/system_maintenance_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_rail.dart';
import 'package:sakuramedia/widgets/base/navigation/app_back_guard.dart';

class DesktopConfigurationPage extends ConsumerStatefulWidget {
  const DesktopConfigurationPage({super.key});

  @override
  ConsumerState<DesktopConfigurationPage> createState() =>
      _DesktopConfigurationPageState();
}

class _DesktopConfigurationPageState
    extends ConsumerState<DesktopConfigurationPage> {
  List<_ConfigurationTab> get _tabs => _buildTabs(AppLocalizations.of(context));
  int _selectedIndex = 2;
  final Set<_ConfigurationTabId> _dirtyTabs = <_ConfigurationTabId>{};
  AppBackGuardController? _backGuard;
  AppBackGuardRegistration? _backGuardRegistration;
  bool _isConfirmingBack = false;
  int _strmExportDiscardRevision = 0;

  // 顺序即右侧 IndexedStack 的索引。
  List<_ConfigurationTab> _buildTabs(AppLocalizations l10n) {
    return [
      _ConfigurationTab(
        id: _ConfigurationTabId.accountSecurity,
        label: l10n.configTabAccountSecurity,
        icon: Icons.shield_outlined,
        builder: (active) =>
            AccountSecurityContent(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.appearance,
        label: l10n.configTabAppearance,
        icon: Icons.palette_outlined,
        builder: (active) => const AppearanceSettingsContent(),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.mediaLibraries,
        label: l10n.configTabMediaLibraries,
        icon: Icons.folder_open_outlined,
        keepAlive: false,
        builder: (active) => MediaLibrariesPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.mediaTags,
        label: l10n.configTabMediaTags,
        icon: Icons.sell_outlined,
        builder: (active) => MediaTagsPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.metadataSources,
        label: l10n.configTabMetadataSources,
        icon: Icons.cloud_sync_outlined,
        keepAlive: false,
        builder: (active) => MetadataSourcesPage(
          active: active,
          onDirtyChanged: (dirty) => _handleTabDirtyChanged(
            _ConfigurationTabId.metadataSources,
            dirty,
          ),
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.strmExport,
        label: l10n.configTabStrmExport,
        icon: Icons.output_rounded,
        keepAlive: false,
        builder: (active) => StrmExportPage(
          key: ValueKey<int>(_strmExportDiscardRevision),
          mobile: false,
          active: active,
          onDirtyChanged: (dirty) =>
              _handleTabDirtyChanged(_ConfigurationTabId.strmExport, dirty),
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.downloads,
        label: l10n.configTabDownloadClients,
        icon: Icons.download_outlined,
        keepAlive: false,
        builder: (active) => DownloadersPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.indexers,
        label: l10n.configTabIndexers,
        icon: Icons.travel_explore_outlined,
        keepAlive: false,
        builder: (active) => IndexersPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.downloadSelection,
        label: l10n.configTabDownloadSelection,
        icon: Icons.filter_alt_outlined,
        selfScrolling: true,
        rendersOwnHeader: true,
        builder: (active) => active
            ? DownloadSelectionPolicyContent(
                mobile: false,
                onDirtyChanged: (dirty) => _handleTabDirtyChanged(
                  _ConfigurationTabId.downloadSelection,
                  dirty,
                ),
              )
            : const SizedBox.shrink(),
      ),
      if (const ExternalPlayerChannel().isSupported)
        _ConfigurationTab(
          id: _ConfigurationTabId.externalPlayer,
          label: l10n.configTabExternalPlayer,
          icon: Icons.open_in_new_rounded,
          keepAlive: false,
          builder: (active) => ExternalPlayerSettingsContent(active: active),
        ),
      _ConfigurationTab(
        id: _ConfigurationTabId.blacklistedMovies,
        label: l10n.configTabBlacklistedMovies,
        icon: Icons.block_outlined,
        // 列表页自持滚动容器（滚到底加载下一页），不再套外层滚动视图。
        selfScrolling: true,
        builder: (active) => BlacklistedMoviesSection(active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.advanced,
        label: l10n.configTabAdvanced,
        icon: Icons.tune_outlined,
        builder: (active) => DesktopAdvancedSettingsSection(
          active: active,
          onDirtyChanged: (dirty) =>
              _handleTabDirtyChanged(_ConfigurationTabId.advanced, dirty),
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.plugins,
        label: l10n.configTabPlugins,
        icon: Icons.extension_outlined,
        keepAlive: false,
        builder: (active) => PluginsPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.systemMaintenance,
        label: l10n.configTabSystemMaintenance,
        icon: Icons.build_outlined,
        builder: (active) => SystemMaintenanceContent(
          active: active,
          variant: SystemMaintenanceContentVariant.desktop,
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.clientProxy,
        label: l10n.clientProxyTitle,
        icon: Icons.settings_ethernet_rounded,
        builder: (active) => const ClientProxySettingsContent(),
      ),
      // 媒体维护 / 媒体管理已迁出：并入侧边栏「管理 > 媒体管理」独立页（三 tab）。
    ];
  }

  Future<bool> _confirmLeaveUnsaved() {
    final l10n = AppLocalizations.of(context);
    return showAppConfirmDialog(
      context,
      title: l10n.configUnsavedChangesTitle,
      message: l10n.configLeaveUnsavedMessage,
      confirmLabel: l10n.configLeaveConfirm,
      dialogKey: const Key('configuration-advanced-leave-confirm-dialog'),
    );
  }

  Future<void> _select(int index) async {
    if (_selectedIndex == index) {
      return;
    }
    final leavingTabId = _tabs[_selectedIndex].id;
    if (_dirtyTabs.contains(leavingTabId)) {
      final confirmed = await _confirmLeaveUnsaved();
      if (!confirmed || !mounted) {
        return;
      }
      if (leavingTabId == _ConfigurationTabId.downloadSelection) {
        ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
      }
    }
    setState(() {
      _dirtyTabs.remove(leavingTabId);
      _selectedIndex = index;
    });
    _syncBackGuard();
  }

  void _handleTabDirtyChanged(_ConfigurationTabId tabId, bool dirty) {
    if (dirty == _dirtyTabs.contains(tabId)) return;
    setState(() {
      if (dirty) {
        _dirtyTabs.add(tabId);
      } else {
        _dirtyTabs.remove(tabId);
      }
    });
    _syncBackGuard();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final guard = AppBackGuardScope.maybeOf(context);
    if (identical(guard, _backGuard)) {
      return;
    }
    _backGuardRegistration?.dispose();
    _backGuardRegistration = null;
    _backGuard = guard;
    _syncBackGuard();
  }

  @override
  void initState() {
    super.initState();
    _applyTabRequest(ref.read(configurationTabRequestProvider));
  }

  /// 消费「去修复」等入口留下的一次性跳转请求：切到对应分类后立即清空信号。
  void _applyTabRequest(String? tabId) {
    if (tabId == null) {
      return;
    }
    Future.microtask(() {
      if (!mounted) {
        return;
      }
      ref.read(configurationTabRequestProvider.notifier).clear();
      final index = _tabs.indexWhere((tab) => tab.id.wireId == tabId);
      if (index >= 0) {
        _select(index);
      }
    });
  }

  void _syncBackGuard() {
    if (_dirtyTabs.isEmpty) {
      _backGuardRegistration?.dispose();
      _backGuardRegistration = null;
      return;
    }
    _backGuardRegistration ??= _backGuard?.register(_confirmLeavePage);
  }

  Future<bool> _confirmLeavePage() async {
    if (_dirtyTabs.isEmpty) {
      return true;
    }
    if (_isConfirmingBack) {
      return false;
    }
    _isConfirmingBack = true;
    try {
      final confirmed = await _confirmLeaveUnsaved();
      if (!confirmed || !mounted) {
        return false;
      }
      if (_dirtyTabs.contains(_ConfigurationTabId.downloadSelection)) {
        ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
      }
      final discardStrmExport = _dirtyTabs.contains(
        _ConfigurationTabId.strmExport,
      );
      setState(() {
        if (discardStrmExport) {
          _strmExportDiscardRevision += 1;
        }
        _dirtyTabs.clear();
      });
      _syncBackGuard();
      return true;
    } finally {
      _isConfirmingBack = false;
    }
  }

  @override
  void dispose() {
    _backGuardRegistration?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(configurationTabRequestProvider, (previous, next) {
      _applyTabRequest(next);
    });
    final spacing = context.appSpacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSettingsRail(
          selectedIndex: _selectedIndex,
          onSelected: _select,
          items: [
            for (final tab in _tabs)
              AppSettingsRailItem(
                itemKey: Key(tab.id.wireId),
                label: tab.label,
                icon: tab.icon,
              ),
          ],
        ),
        SizedBox(width: spacing.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_tabs[_selectedIndex].rendersOwnHeader)
                Padding(
                  padding: EdgeInsets.only(bottom: spacing.lg),
                  child: Text(
                    _tabs[_selectedIndex].label,
                    style: context.appText.title,
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  sizing: StackFit.expand,
                  children: [
                    for (var i = 0; i < _tabs.length; i++) _buildTabContent(i),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabContent(int index) {
    final tab = _tabs[index];
    final active = index == _selectedIndex;
    if (!active && !tab.keepAlive) {
      return const SizedBox.shrink();
    }
    final child = tab.builder(active);
    if (tab.selfScrolling) return child;
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(
          right: context.appSpacing.lg,
          bottom: context.appSpacing.xxl,
        ),
        child: child,
      ),
    );
  }
}

enum _ConfigurationTabId {
  accountSecurity('configuration-tab-account-security'),
  appearance('configuration-tab-appearance'),
  mediaLibraries('configuration-tab-media-libraries'),
  mediaTags('configuration-tab-media-tags'),
  metadataSources('configuration-tab-metadata-sources'),
  strmExport('configuration-tab-strm-export'),
  downloads('configuration-tab-downloads'),
  indexers('configuration-tab-indexers'),
  downloadSelection('configuration-tab-download-selection'),
  externalPlayer('configuration-tab-external-player'),
  blacklistedMovies('configuration-tab-blacklisted-movies'),
  advanced('configuration-tab-advanced'),
  plugins('configuration-tab-plugins'),
  systemMaintenance('configuration-tab-system-maintenance'),
  clientProxy('configuration-tab-client-proxy');

  const _ConfigurationTabId(this.wireId);

  final String wireId;
}

/// 系统设置单个分类页：分类描述 + 内容构建器。
class _ConfigurationTab {
  const _ConfigurationTab({
    required this.id,
    required this.label,
    required this.icon,
    required this.builder,
    this.keepAlive = true,
    this.selfScrolling = false,
    this.rendersOwnHeader = false,
  });

  final _ConfigurationTabId id;
  final String label;
  final IconData icon;
  final Widget Function(bool active) builder;
  final bool keepAlive;

  /// 内容自带标题行时为 true，外层不再渲染共享标题（标题与操作区由内容负责）。
  final bool rendersOwnHeader;

  /// 内容自带滚动容器（分页列表）时为 true，外层不再包外层滚动视图。
  final bool selfScrolling;
}
