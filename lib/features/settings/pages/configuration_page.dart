import 'package:flutter/foundation.dart' show kIsWeb;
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
import 'package:sakuramedia/features/settings/pages/storage_connections_page.dart';
import 'package:sakuramedia/features/settings/pages/strm_export_page.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/advanced_settings_section.dart';
import 'package:sakuramedia/features/settings/widgets/agent_connect_card.dart';
import 'package:sakuramedia/features/settings/widgets/appearance_settings_content.dart';
import 'package:sakuramedia/features/settings/widgets/network_proxy_dialog.dart';
import 'package:sakuramedia/features/settings/widgets/system_maintenance_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_rail.dart';
import 'package:sakuramedia/widgets/base/navigation/app_back_guard.dart';

class DesktopConfigurationPage extends ConsumerStatefulWidget {
  const DesktopConfigurationPage({super.key, this.initialTab});

  final String? initialTab;

  @override
  ConsumerState<DesktopConfigurationPage> createState() =>
      _DesktopConfigurationPageState();
}

class _DesktopConfigurationPageState
    extends ConsumerState<DesktopConfigurationPage> {
  List<_ConfigurationTab> get _tabs => _buildTabs(AppLocalizations.of(context));
  _ConfigurationTabId _selectedTabId = _ConfigurationTabId.mediaLibraries;
  final Set<_ConfigurationTabId> _dirtyTabs = <_ConfigurationTabId>{};
  AppBackGuardController? _backGuard;
  AppBackGuardRegistration? _backGuardRegistration;
  bool _isConfirmingBack = false;
  final Map<_ConfigurationTabId, int> _discardRevisions =
      <_ConfigurationTabId, int>{};

  int _discardRevisionFor(_ConfigurationTabId tabId) =>
      _discardRevisions[tabId] ?? 0;

  void _incrementDiscardRevisions(Iterable<_ConfigurationTabId> tabIds) {
    for (final tabId in tabIds) {
      _discardRevisions[tabId] = _discardRevisionFor(tabId) + 1;
    }
  }

  // 顺序即右侧 IndexedStack 的索引。
  List<_ConfigurationTab> _buildTabs(AppLocalizations l10n) {
    final general = l10n.configSectionGeneral;
    final media = l10n.configSectionMedia;
    final downloads = l10n.configSectionDownloads;
    final system = l10n.configSectionSystem;
    return [
      _ConfigurationTab(
        id: _ConfigurationTabId.accountSecurity,
        label: l10n.configTabAccountSecurity,
        icon: Icons.shield_outlined,
        sectionLabel: general,
        builder: (active) =>
            AccountSecurityContent(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.appearance,
        label: l10n.configTabAppearance,
        icon: Icons.palette_outlined,
        sectionLabel: general,
        builder: (active) => const AppearanceSettingsContent(),
      ),
      if (!kIsWeb)
        _ConfigurationTab(
          id: _ConfigurationTabId.clientProxy,
          label: l10n.clientProxyTitle,
          icon: Icons.settings_ethernet_rounded,
          sectionLabel: general,
          builder: (active) => const ClientProxySettingsContent(),
        ),
      if (const ExternalPlayerChannel().isSupported)
        _ConfigurationTab(
          id: _ConfigurationTabId.externalPlayer,
          label: l10n.configTabExternalPlayer,
          icon: Icons.open_in_new_rounded,
          sectionLabel: general,
          keepAlive: false,
          builder: (active) => ExternalPlayerSettingsContent(active: active),
        ),
      _ConfigurationTab(
        id: _ConfigurationTabId.storageConnections,
        label: l10n.configTabStorageConnections,
        icon: Icons.cloud_outlined,
        sectionLabel: media,
        keepAlive: false,
        builder: (active) =>
            StorageConnectionsPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.mediaLibraries,
        label: l10n.configTabMediaLibraries,
        icon: Icons.folder_open_outlined,
        sectionLabel: media,
        keepAlive: false,
        builder: (active) => MediaLibrariesPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.mediaTags,
        label: l10n.configTabMediaTags,
        icon: Icons.sell_outlined,
        sectionLabel: media,
        builder: (active) => MediaTagsPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.metadataSources,
        label: l10n.configTabMetadataSources,
        icon: Icons.cloud_sync_outlined,
        sectionLabel: media,
        keepAlive: false,
        builder: (active) => MetadataSourcesPage(
          key: ValueKey<int>(
            _discardRevisionFor(_ConfigurationTabId.metadataSources),
          ),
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
        sectionLabel: media,
        keepAlive: false,
        builder: (active) => StrmExportPage(
          key: ValueKey<int>(
            _discardRevisionFor(_ConfigurationTabId.strmExport),
          ),
          mobile: false,
          active: active,
          onDirtyChanged: (dirty) =>
              _handleTabDirtyChanged(_ConfigurationTabId.strmExport, dirty),
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.blacklistedMovies,
        label: l10n.configTabBlacklistedMovies,
        icon: Icons.block_outlined,
        sectionLabel: media,
        // 列表页自持滚动容器（滚到底加载下一页），不再套外层滚动视图。
        selfScrolling: true,
        builder: (active) => BlacklistedMoviesSection(active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.downloads,
        label: l10n.configTabDownloadClients,
        icon: Icons.download_outlined,
        sectionLabel: downloads,
        keepAlive: false,
        builder: (active) => DownloadersPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.indexers,
        label: l10n.configTabIndexers,
        icon: Icons.travel_explore_outlined,
        sectionLabel: downloads,
        keepAlive: false,
        builder: (active) => IndexersPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.downloadSelection,
        label: l10n.configTabDownloadSelection,
        icon: Icons.filter_alt_outlined,
        sectionLabel: downloads,
        selfScrolling: true,
        rendersOwnHeader: true,
        builder: (active) => active
            ? DownloadSelectionPolicyContent(
                key: ValueKey<int>(
                  _discardRevisionFor(_ConfigurationTabId.downloadSelection),
                ),
                mobile: false,
                onDirtyChanged: (dirty) => _handleTabDirtyChanged(
                  _ConfigurationTabId.downloadSelection,
                  dirty,
                ),
              )
            : const SizedBox.shrink(),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.plugins,
        label: l10n.configTabPlugins,
        icon: Icons.extension_outlined,
        sectionLabel: system,
        keepAlive: false,
        builder: (active) => PluginsPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.agentConnect,
        label: l10n.agentConnectTitle,
        icon: Icons.smart_toy_outlined,
        sectionLabel: system,
        keepAlive: false,
        builder: (_) => const KeyedSubtree(
          key: Key('agent-connect-page'),
          child: AgentConnectCard(isMobile: false),
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.systemMaintenance,
        label: l10n.configTabSystemMaintenance,
        icon: Icons.build_outlined,
        sectionLabel: system,
        builder: (active) => SystemMaintenanceContent(
          active: active,
          variant: SystemMaintenanceContentVariant.desktop,
        ),
      ),
      _ConfigurationTab(
        id: _ConfigurationTabId.advanced,
        label: l10n.configTabAdvanced,
        icon: Icons.tune_outlined,
        sectionLabel: system,
        builder: (active) => DesktopAdvancedSettingsSection(
          key: ValueKey<int>(_discardRevisionFor(_ConfigurationTabId.advanced)),
          active: active,
          onDirtyChanged: (dirty) =>
              _handleTabDirtyChanged(_ConfigurationTabId.advanced, dirty),
        ),
      ),
      // 媒体维护 / 媒体管理已迁出：并入侧边栏「管理 > 媒体管理」独立页。
    ];
  }

  static _ConfigurationTabId? _resolveTabId(String? rawTabId) {
    final normalized = rawTabId?.trim();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    for (final id in _ConfigurationTabId.values) {
      if (id.wireId == normalized || id.alias == normalized) {
        return id;
      }
    }
    return null;
  }

  int _resolveSelectedIndex(List<_ConfigurationTab> tabs) {
    final selected = tabs.indexWhere((tab) => tab.id == _selectedTabId);
    if (selected >= 0) return selected;
    final fallback = tabs.indexWhere(
      (tab) => tab.id == _ConfigurationTabId.mediaLibraries,
    );
    return fallback >= 0 ? fallback : 0;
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

  bool get _isDownloadSelectionSaving =>
      ref.read(downloadSelectionPolicyProvider).value?.isSaving == true;

  Future<void> _select(int index) async {
    final tabs = _tabs;
    if (index < 0 || index >= tabs.length) return;
    final targetId = tabs[index].id;
    final leavingTabId = tabs[_resolveSelectedIndex(tabs)].id;
    if (leavingTabId == targetId) {
      return;
    }
    if (leavingTabId == _ConfigurationTabId.downloadSelection &&
        _isDownloadSelectionSaving) {
      return;
    }
    final wasDirty = _dirtyTabs.contains(leavingTabId);
    if (wasDirty) {
      if (_isConfirmingBack) {
        return;
      }
      _isConfirmingBack = true;
      final bool confirmed;
      try {
        confirmed = await _confirmLeaveUnsaved();
      } finally {
        _isConfirmingBack = false;
      }
      if (!confirmed || !mounted) {
        return;
      }
      if (leavingTabId == _ConfigurationTabId.downloadSelection) {
        if (_isDownloadSelectionSaving) {
          return;
        }
        ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
      }
    }
    setState(() {
      if (wasDirty) {
        _incrementDiscardRevisions(<_ConfigurationTabId>[leavingTabId]);
      }
      _dirtyTabs.remove(leavingTabId);
      _selectedTabId = targetId;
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
    final initialId = _resolveTabId(widget.initialTab);
    if (initialId != null) {
      _selectedTabId = initialId;
    }
    _applyTabRequest(ref.read(configurationTabRequestProvider));
  }

  @override
  void didUpdateWidget(covariant DesktopConfigurationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      final targetId = _resolveTabId(widget.initialTab);
      if (targetId != null) {
        Future.microtask(() {
          if (!mounted) {
            return;
          }
          final index = _tabs.indexWhere((tab) => tab.id == targetId);
          if (index >= 0) {
            _select(index);
          }
        });
      }
    }
  }

  /// 消费「去修复」等入口留下的一次性跳转请求：切到对应分类后立即清空信号。
  void _applyTabRequest(String? tabId) {
    final targetId = _resolveTabId(tabId);
    if (targetId == null) {
      return;
    }
    Future.microtask(() {
      if (!mounted) {
        return;
      }
      ref.read(configurationTabRequestProvider.notifier).clear();
      final index = _tabs.indexWhere((tab) => tab.id == targetId);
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
    if (_dirtyTabs.contains(_ConfigurationTabId.downloadSelection) &&
        _isDownloadSelectionSaving) {
      return false;
    }
    _isConfirmingBack = true;
    try {
      final confirmed = await _confirmLeaveUnsaved();
      if (!confirmed || !mounted) {
        return false;
      }
      final dirtySnapshot = Set<_ConfigurationTabId>.of(_dirtyTabs);
      if (dirtySnapshot.contains(_ConfigurationTabId.downloadSelection)) {
        if (_isDownloadSelectionSaving) {
          return false;
        }
        ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
      }
      setState(() {
        _incrementDiscardRevisions(dirtySnapshot);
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
    final tabs = _tabs;
    final selectedIndex = _resolveSelectedIndex(tabs);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSettingsRail(
          selectedIndex: selectedIndex,
          onSelected: _select,
          items: [
            for (final tab in tabs)
              AppSettingsRailItem(
                itemKey: Key(tab.id.wireId),
                label: tab.label,
                icon: tab.icon,
                sectionLabel: tab.sectionLabel,
              ),
          ],
        ),
        SizedBox(width: spacing.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!tabs[selectedIndex].rendersOwnHeader)
                Padding(
                  padding: EdgeInsets.only(bottom: spacing.lg),
                  child: Text(
                    tabs[selectedIndex].label,
                    style: context.appText.title,
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: selectedIndex,
                  sizing: StackFit.expand,
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      _buildTabContent(tabs, i, selectedIndex),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabContent(
    List<_ConfigurationTab> tabs,
    int index,
    int selectedIndex,
  ) {
    final tab = tabs[index];
    final active = index == selectedIndex;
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
  accountSecurity(
    'configuration-tab-account-security',
    alias: 'account-security',
  ),
  appearance('configuration-tab-appearance', alias: 'appearance'),
  clientProxy('configuration-tab-client-proxy', alias: 'client-proxy'),
  externalPlayer('configuration-tab-external-player', alias: 'external-player'),
  storageConnections(
    'configuration-tab-storage-connections',
    alias: 'storage-connections',
  ),
  mediaLibraries('configuration-tab-media-libraries', alias: 'media-libraries'),
  mediaTags('configuration-tab-media-tags', alias: 'media-tags'),
  metadataSources(
    'configuration-tab-metadata-sources',
    alias: 'metadata-sources',
  ),
  strmExport('configuration-tab-strm-export', alias: 'strm-export'),
  blacklistedMovies(
    'configuration-tab-blacklisted-movies',
    alias: 'blacklisted-movies',
  ),
  downloads('configuration-tab-downloads', alias: 'downloads'),
  indexers('configuration-tab-indexers', alias: 'indexers'),
  downloadSelection(
    'configuration-tab-download-selection',
    alias: 'download-selection',
  ),
  plugins('configuration-tab-plugins', alias: 'plugins'),
  agentConnect('configuration-tab-agent-connect', alias: 'agent-connect'),
  systemMaintenance(
    'configuration-tab-system-maintenance',
    alias: 'system-maintenance',
  ),
  advanced('configuration-tab-advanced', alias: 'advanced');

  const _ConfigurationTabId(this.wireId, {required this.alias});

  final String wireId;
  final String alias;
}

/// 系统设置单个分类页：分类描述 + 内容构建器。
class _ConfigurationTab {
  const _ConfigurationTab({
    required this.id,
    required this.label,
    required this.icon,
    required this.builder,
    this.sectionLabel,
    this.keepAlive = true,
    this.selfScrolling = false,
    this.rendersOwnHeader = false,
  });

  final _ConfigurationTabId id;
  final String label;
  final IconData icon;
  final Widget Function(bool active) builder;
  final String? sectionLabel;
  final bool keepAlive;

  /// 内容自带标题行时为 true，外层不再渲染共享标题（标题与操作区由内容负责）。
  final bool rendersOwnHeader;

  /// 内容自带滚动容器（分页列表）时为 true，外层不再包外层滚动视图。
  final bool selfScrolling;
}
