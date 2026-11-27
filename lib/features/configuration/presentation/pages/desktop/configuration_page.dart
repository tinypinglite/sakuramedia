import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/account/presentation/widgets/account_security_content.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/desktop/advanced_settings_section.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/media_libraries_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/downloaders_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/indexers_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/media_tags_page.dart';
import 'package:sakuramedia/features/configuration/presentation/pages/shared/metadata_sources_page.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/configuration_tab_request_provider.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/appearance_settings_content.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/client_proxy_settings_content.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/download_selection_policy_content.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/system_maintenance_content.dart';
import 'package:sakuramedia/features/external_player/data/external_player_channel.dart';
import 'package:sakuramedia/features/external_player/presentation/widgets/external_player_settings_content.dart';
import 'package:sakuramedia/features/movies/presentation/pages/desktop/blacklisted_movies_section.dart';
import 'package:sakuramedia/features/plugins/presentation/pages/desktop/plugins_section.dart';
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
  static const Key _defaultCategoryKey = Key(
    'configuration-tab-media-libraries',
  );
  static const Key _downloadSelectionCategoryKey = Key(
    'configuration-tab-download-selection',
  );
  static const Key _advancedCategoryKey = Key('configuration-tab-advanced');

  List<_ConfigurationTab> get _tabs => _buildTabs(AppLocalizations.of(context));
  int _selectedIndex = 2;
  final Set<Key> _dirtyTabs = <Key>{};
  AppBackGuardController? _backGuard;
  AppBackGuardRegistration? _backGuardRegistration;
  bool _isConfirmingBack = false;

  // 顺序即右侧 IndexedStack 的索引；itemKey 沿用原 tab key，保持深链/测试兼容。
  List<_ConfigurationTab> _buildTabs(AppLocalizations l10n) {
    return [
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-account-security'),
          label: l10n.configTabAccountSecurity,
          icon: Icons.shield_outlined,
        ),
        builder: (active) =>
            AccountSecurityContent(mobile: false, active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-appearance'),
          label: l10n.configTabAppearance,
          icon: Icons.palette_outlined,
        ),
        builder: (active) => const AppearanceSettingsContent(),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: _defaultCategoryKey,
          label: l10n.configTabMediaLibraries,
          icon: Icons.folder_open_outlined,
        ),
        keepAlive: false,
        builder: (active) => MediaLibrariesPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-media-tags'),
          label: l10n.configTabMediaTags,
          icon: Icons.sell_outlined,
        ),
        builder: (active) => MediaTagsPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-metadata-sources'),
          label: l10n.configTabMetadataSources,
          icon: Icons.cloud_sync_outlined,
        ),
        keepAlive: false,
        builder: (active) => MetadataSourcesPage(
          active: active,
          onDirtyChanged: (dirty) => _handleTabDirtyChanged(
            const Key('configuration-tab-metadata-sources'),
            dirty,
          ),
        ),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-downloads'),
          label: l10n.configTabDownloadClients,
          icon: Icons.download_outlined,
        ),
        keepAlive: false,
        builder: (active) => DownloadersPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-indexers'),
          label: l10n.configTabIndexers,
          icon: Icons.travel_explore_outlined,
        ),
        keepAlive: false,
        builder: (active) => IndexersPage(mobile: false, active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: _downloadSelectionCategoryKey,
          label: l10n.configTabDownloadSelection,
          icon: Icons.filter_alt_outlined,
        ),
        selfScrolling: true,
        rendersOwnHeader: true,
        builder: (active) => active
            ? DownloadSelectionPolicyContent(
                mobile: false,
                onDirtyChanged: (dirty) => _handleTabDirtyChanged(
                  _downloadSelectionCategoryKey,
                  dirty,
                ),
              )
            : const SizedBox.shrink(),
      ),
      if (const ExternalPlayerChannel().isSupported)
        _ConfigurationTab(
          category: _ConfigurationCategory(
            itemKey: const Key('configuration-tab-external-player'),
            label: l10n.configTabExternalPlayer,
            icon: Icons.open_in_new_rounded,
          ),
          keepAlive: false,
          builder: (active) => ExternalPlayerSettingsContent(active: active),
        ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-blacklisted-movies'),
          label: l10n.configTabBlacklistedMovies,
          icon: Icons.block_outlined,
        ),
        // 列表页自持滚动容器（滚到底加载下一页），不再套外层滚动视图。
        selfScrolling: true,
        builder: (active) => BlacklistedMoviesSection(active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: _advancedCategoryKey,
          label: l10n.configTabAdvanced,
          icon: Icons.tune_outlined,
        ),
        builder: (active) => DesktopAdvancedSettingsSection(
          active: active,
          onDirtyChanged: (dirty) =>
              _handleTabDirtyChanged(_advancedCategoryKey, dirty),
        ),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-plugins'),
          label: l10n.configTabPlugins,
          icon: Icons.extension_outlined,
        ),
        keepAlive: false,
        builder: (active) => DesktopPluginsSection(active: active),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-system-maintenance'),
          label: l10n.configTabSystemMaintenance,
          icon: Icons.build_outlined,
        ),
        builder: (active) => SystemMaintenanceContent(
          active: active,
          variant: SystemMaintenanceContentVariant.desktop,
        ),
      ),
      _ConfigurationTab(
        category: _ConfigurationCategory(
          itemKey: const Key('configuration-tab-client-proxy'),
          label: l10n.clientProxyTitle,
          icon: Icons.settings_ethernet_rounded,
        ),
        builder: (active) => const ClientProxySettingsContent(),
      ),
      // 媒体维护 / 媒体管理已迁出：并入侧边栏「管理 > 媒体管理」独立页（三 tab）。
    ];
  }

  Future<void> _select(int index) async {
    if (_selectedIndex == index) {
      return;
    }
    final leavingKey = _tabs[_selectedIndex].category.itemKey;
    if (_dirtyTabs.contains(leavingKey)) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configUnsavedChangesTitle,
        message: l10n.configLeaveUnsavedMessage,
        confirmLabel: l10n.configLeaveConfirm,
        dialogKey: const Key('configuration-advanced-leave-confirm-dialog'),
        confirmKey: const Key('configuration-advanced-leave-confirm-button'),
        cancelKey: const Key('configuration-advanced-leave-cancel-button'),
      );
      if (!confirmed || !mounted) {
        return;
      }
      if (leavingKey == _downloadSelectionCategoryKey) {
        ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
      }
    }
    setState(() {
      _dirtyTabs.remove(leavingKey);
      _selectedIndex = index;
    });
    _syncBackGuard();
  }

  void _handleTabDirtyChanged(Key tabKey, bool dirty) {
    if (dirty == _dirtyTabs.contains(tabKey)) return;
    setState(() {
      if (dirty) {
        _dirtyTabs.add(tabKey);
      } else {
        _dirtyTabs.remove(tabKey);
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
  void _applyTabRequest(String? tabKey) {
    if (tabKey == null) {
      return;
    }
    Future.microtask(() {
      if (!mounted) {
        return;
      }
      ref.read(configurationTabRequestProvider.notifier).clear();
      final index = _tabs.indexWhere(
        (tab) => tab.category.itemKey == Key(tabKey),
      );
      if (index >= 0) {
        unawaited(_select(index));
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
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configUnsavedChangesTitle,
        message: l10n.configLeaveUnsavedMessage,
        confirmLabel: l10n.configLeaveConfirm,
        dialogKey: const Key('configuration-advanced-leave-confirm-dialog'),
        confirmKey: const Key('configuration-advanced-leave-confirm-button'),
        cancelKey: const Key('configuration-advanced-leave-cancel-button'),
      );
      if (!confirmed || !mounted) {
        return false;
      }
      if (_dirtyTabs.contains(_downloadSelectionCategoryKey)) {
        ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
      }
      setState(_dirtyTabs.clear);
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
      key: const Key('configuration-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSettingsRail(
          selectedIndex: _selectedIndex,
          onSelected: _select,
          items: [
            for (final tab in _tabs)
              AppSettingsRailItem(
                itemKey: tab.category.itemKey,
                label: tab.category.label,
                icon: tab.category.icon,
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
                    _tabs[_selectedIndex].category.label,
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
    return tab.selfScrolling
        ? child
        : _ConfigurationTabScrollView(child: child);
  }
}

/// 系统设置单个分类页：分类描述 + 内容构建器。
class _ConfigurationTab {
  const _ConfigurationTab({
    required this.category,
    required this.builder,
    this.keepAlive = true,
    this.selfScrolling = false,
    this.rendersOwnHeader = false,
  });

  final _ConfigurationCategory category;
  final Widget Function(bool active) builder;

  final bool keepAlive;

  /// 内容自带标题行时为 true，外层不再渲染共享标题（标题与操作区由内容负责）。
  final bool rendersOwnHeader;

  /// 内容自带滚动容器（分页列表）时为 true，外层不再包 [_ConfigurationTabScrollView]。
  final bool selfScrolling;
}

/// 系统设置左侧分类项描述。
class _ConfigurationCategory {
  const _ConfigurationCategory({
    required this.itemKey,
    required this.label,
    required this.icon,
  });

  final Key itemKey;
  final String label;
  final IconData icon;
}

class _ConfigurationTabScrollView extends StatelessWidget {
  const _ConfigurationTabScrollView({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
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
