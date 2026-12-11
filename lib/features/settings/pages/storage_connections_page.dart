import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';
import 'package:sakuramedia/features/settings/providers/storage_connections_provider.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/features/settings/widgets/storage_connection_editor.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

/// 存储连接设置页（桌面与移动双端共用）。
class StorageConnectionsPage extends ConsumerStatefulWidget {
  const StorageConnectionsPage({
    super.key,
    required this.mobile,
    this.active = true,
  });

  final bool mobile;
  final bool active;

  @override
  ConsumerState<StorageConnectionsPage> createState() =>
      _StorageConnectionsPageState();
}

class _StorageConnectionsPageState
    extends ConsumerState<StorageConnectionsPage> {
  final Set<int> _testingIds = <int>{};

  Future<void> _refresh() => Future.wait<void>([
    ref.read(storageConnectionsProvider.notifier).reload(),
    ref.read(storageProviderCatalogProvider.notifier).reload(),
  ]);

  Future<void> _createConnection() async {
    final l10n = AppLocalizations.of(context);
    List<StorageProviderCatalogDto> providers;
    try {
      providers = await ref.read(storageProviderCatalogProvider.future);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaLibraryProviderCatalogLoadFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
      return;
    }
    if (!mounted) return;
    if (providers.isEmpty) {
      showToast(l10n.mediaLibraryNoProviderInstalled, tone: AppToastTone.warning);
      return;
    }
    await showStorageConnectionEditor(
      context,
      mobile: widget.mobile,
      providers: providers,
    );
  }

  Future<void> _editConnection(StorageConnectionDto connection) async {
    final l10n = AppLocalizations.of(context);
    List<StorageProviderCatalogDto> providers;
    try {
      providers = await ref.read(storageProviderCatalogProvider.future);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.storageConnectionLoadFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
      return;
    }
    if (!mounted) return;
    await showStorageConnectionEditor(
      context,
      mobile: widget.mobile,
      providers: providers,
      initialConnection: connection,
    );
  }

  Future<void> _testConnection(StorageConnectionDto connection) async {
    if (_testingIds.contains(connection.id)) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _testingIds.add(connection.id));
    try {
      final result = await ref
          .read(storageConnectionsApiProvider)
          .testConnection(connection.id);
      if (!mounted) return;
      final primaryCheck = result.checks
          .cast<StorageConnectionDiagnosticCheckDto?>()
          .firstWhere(
            (c) => c != null && c.status != 'ok',
            orElse: () => result.checks.isNotEmpty ? result.checks.first : null,
          );
      final isWarning = result.status == 'warning';
      final tone = result.isOk
          ? AppToastTone.success
          : (isWarning ? AppToastTone.warning : AppToastTone.error);
      final fallback = result.isOk
          ? l10n.storageConnectionTestSuccess
          : (isWarning
                ? l10n.storageConnectionTestWarning
                : l10n.storageConnectionTestFailed);
      showToast(primaryCheck?.message ?? fallback, tone: tone);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.storageConnectionTestFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) {
        setState(() => _testingIds.remove(connection.id));
      }
    }
  }

  Future<void> _deleteConnection(StorageConnectionDto connection) async {
    final l10n = AppLocalizations.of(context);
    await showAppConfigDeleteConfirm(
      context: context,
      title: l10n.storageConnectionDeleteTitle,
      message: l10n.storageConnectionDeleteMessage(connection.name),
      onDelete: () =>
          ref.read(storageConnectionsProvider.notifier).delete(connection.id),
      successToast: l10n.storageConnectionDeleted,
      failureFallback: l10n.storageConnectionDeleteFailed,
    );
  }

  Future<void> _showActions(StorageConnectionDto connection) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<String>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      title: connection.name,
      items: [
        if (connection.supportsConnectionBrowse)
          AppMenuItem<String>(
            value: 'test',
            label: l10n.storageConnectionTestAction,
            icon: Icons.network_check_rounded,
          ),
        AppMenuItem<String>(
          value: 'edit',
          label: l10n.commonEdit,
          icon: Icons.edit_outlined,
        ),
        AppMenuItem<String>(
          value: 'delete',
          label: l10n.commonDelete,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
          showDividerBefore: true,
        ),
      ],
    );
    if (!mounted || action == null) return;
    if (action == 'test') {
      await _testConnection(connection);
    } else if (action == 'edit') {
      await _editConnection(connection);
    } else if (action == 'delete') {
      await _deleteConnection(connection);
    }
  }

  String _subtitle(AppLocalizations l10n, StorageConnectionDto conn) {
    final parts = <String>[
      conn.providerDisplayName ?? conn.providerKey,
      if (conn.accountKey != null && conn.accountKey!.isNotEmpty)
        l10n.storageConnectionAccountLabel(conn.accountKey!),
      l10n.storageConnectionLibraryCount(conn.libraryCount),
    ];
    final space = conn.spaceUsage;
    if (space != null && space.totalBytes != null && space.freeBytes != null) {
      parts.add(
        l10n.storageConnectionSpaceSummary(
          formatFileSize(space.freeBytes!),
          formatFileSize(space.totalBytes!),
        ),
      );
    }
    return parts.join(' · ');
  }

  IconData _iconFor(StorageConnectionDto conn) =>
      conn.providerKey == 'local'
      ? Icons.storage_outlined
      : Icons.cloud_queue_rounded;

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    return widget.mobile ? _buildMobile(context) : _buildDesktop(context);
  }

  Widget _buildDesktop(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final asyncConnections = ref.watch(storageConnectionsProvider);

    final Widget body;
    if (asyncConnections.hasError) {
      body = AppSectionError(
        title: l10n.storageConnectionLoadFailed,
        message: apiErrorMessage(
          asyncConnections.error!,
          fallback: l10n.storageConnectionLoadFailed,
          l10n: l10n,
        ),
        onRetry: _refresh,
      );
    } else {
      final isLoading =
          asyncConnections.isLoading && asyncConnections.value == null;
      final items = isLoading
          ? storageConnectionPlaceholders()
          : (asyncConnections.value ?? const <StorageConnectionDto>[]);
      body = AppSkeletonizer(
        enabled: isLoading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppNoticeCard(
              leadingIcon: Icons.cloud_outlined,
              title: l10n.storageConnectionTitle,
              description: l10n.storageConnectionIntroNotice,
            ),
            SizedBox(height: spacing.lg),
            if (items.isEmpty)
              AppEmptyState(message: l10n.storageConnectionEmpty)
            else
              AppSettingsGroup(
                dividerIndent: spacing.lg + spacing.xxl + spacing.md,
                children: [
                  for (final conn in items)
                    AppSettingCell(
                      icon: _iconFor(conn),
                      title: conn.name,
                      subtitle: _subtitle(l10n, conn),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (conn.supportsConnectionBrowse) ...[
                            AppIconButton(
                              tooltip: l10n.storageConnectionTestAction,
                              size: AppIconButtonSize.inline,
                              icon: const Icon(Icons.network_check_rounded),
                              onPressed: _testingIds.contains(conn.id)
                                  ? null
                                  : () => _testConnection(conn),
                            ),
                            SizedBox(width: spacing.xs),
                          ],
                          AppSettingInlineActions(
                            editKey: Key('storage-connection-edit-${conn.id}'),
                            deleteKey: Key(
                              'storage-connection-delete-${conn.id}',
                            ),
                            onEdit: () => _editConnection(conn),
                            onDelete: () => _deleteConnection(conn),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            SizedBox(height: spacing.lg),
            AppSettingsGroup(
              children: [
                AppSettingCreateCell(
                  title: l10n.storageConnectionAddAction,
                  onTap: _createConnection,
                ),
              ],
            ),
          ],
        ),
      );
    }

    return AppPageRefreshScope(onRefresh: _refresh, child: body);
  }

  Widget _buildMobile(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final asyncConnections = ref.watch(storageConnectionsProvider);

    return ColoredBox(
      color: context.appColors.surfaceCard,
      child: Column(
        children: [
          Expanded(
            child: MobileConfigRefreshBody(
              onRefresh: _refresh,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppNoticeCard(
                    leadingIcon: Icons.cloud_outlined,
                    title: l10n.storageConnectionTitle,
                    description: l10n.storageConnectionIntroNotice,
                  ),
                  SizedBox(height: spacing.md),
                  MobileConfigListBody<StorageConnectionDto>(
                    loading:
                        asyncConnections.isLoading &&
                        asyncConnections.value == null,
                    error: asyncConnections.error,
                    items:
                        asyncConnections.value ??
                        const <StorageConnectionDto>[],
                    loadingBuilder: (_) =>
                        MobileConfigSkeletonList<StorageConnectionDto>(
                          items: storageConnectionPlaceholders(),
                          itemBuilder: _buildMobileCard,
                        ),
                    errorTitle: l10n.storageConnectionLoadFailed,
                    errorMessage: asyncConnections.hasError
                        ? apiErrorMessage(
                            asyncConnections.error!,
                            fallback: l10n.storageConnectionLoadFailed,
                            l10n: l10n,
                          )
                        : '',
                    emptyMessage: l10n.storageConnectionEmpty,
                    onRetry: _refresh,
                    cardBuilder: _buildMobileCard,
                  ),
                ],
              ),
            ),
          ),
          MobileConfigBottomAction(
            label: l10n.storageConnectionAddAction,
            onPressed: _createConnection,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCard(BuildContext context, StorageConnectionDto conn) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    return MobileEntityListCard(
      leading: MobileConfigIconBox(
        icon: _iconFor(conn),
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(conn.name, style: context.appText.bodyBold),
      body: [
        SizedBox(height: spacing.xs),
        Text(_subtitle(l10n, conn), style: context.appText.caption),
      ],
      onTap: () => _editConnection(conn),
      trailingAction: AppIconButton(
        tooltip: l10n.mediaLibraryMoreActions,
        backgroundColor: colors.surfaceMuted,
        borderColor: colors.borderSubtle,
        onPressed: () => _showActions(conn),
        icon: const Icon(Icons.more_horiz_rounded),
      ),
    );
  }
}
