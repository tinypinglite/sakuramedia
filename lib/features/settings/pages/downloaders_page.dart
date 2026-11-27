import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/download_client_editor.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

typedef _DownloaderLabels = ({String providerName, String libraryName});

/// 下载器设置页：桌面分类页与移动子页共用数据、动作和编辑器。
class DownloadersPage extends ConsumerStatefulWidget {
  const DownloadersPage({super.key, required this.mobile, this.active = true});

  final bool mobile;
  final bool active;

  @override
  ConsumerState<DownloadersPage> createState() => _DownloadersPageState();
}

class _DownloadersPageState extends ConsumerState<DownloadersPage>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    if (widget.mobile) {
      _tabController = TabController(length: 2, vsync: this);
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _refresh() {
    return Future.wait<void>([
      ref.read(downloadClientsProvider.notifier).reload(),
      ref.read(mediaLibrariesProvider.notifier).reload(),
      ref.read(mediaProviderCatalogProvider.notifier).reload(),
    ]);
  }

  Future<void> _openEditor(
    _DownloadersData data, {
    DownloadClientDto? initialClient,
  }) {
    return showDownloadClientEditor(
      context,
      mobile: widget.mobile,
      libraries: initialClient == null
          ? data.downloadableLibraries
          : data.librariesForEdit(initialClient),
      providers: data.providers,
      initialClient: initialClient,
    );
  }

  Future<void> _deleteClient(DownloadClientDto client) async {
    final l10n = AppLocalizations.of(context);
    await showAppConfigDeleteConfirm(
      context: context,
      title: l10n.downloaderDeleteTitle,
      message: l10n.downloaderDeleteMessage(client.name),
      dialogKey: widget.mobile
          ? const Key('mobile-downloader-delete-drawer')
          : null,
      confirmKey: widget.mobile
          ? const Key('mobile-downloader-delete-confirm-button')
          : null,
      onDelete: () =>
          ref.read(downloadClientsProvider.notifier).delete(client.id),
      successToast: l10n.downloaderDeleted,
      failureFallback: l10n.downloaderDeleteFailed,
    );
  }

  _DownloadersData _readData({bool withPlaceholders = false}) {
    final clientsAsync = ref.watch(downloadClientsProvider);
    final librariesAsync = ref.watch(mediaLibrariesProvider);
    final providersAsync = ref.watch(mediaProviderCatalogProvider);
    return _DownloadersData(
      clients:
          clientsAsync.value ??
          (withPlaceholders
              ? downloadClientPlaceholders()
              : const <DownloadClientDto>[]),
      libraries:
          librariesAsync.value ??
          (withPlaceholders
              ? mediaLibraryPlaceholders()
              : const <MediaLibraryDto>[]),
      providers:
          providersAsync.value ??
          (withPlaceholders
              ? mediaProviderPlaceholders()
              : const <MediaProviderDto>[]),
      loading:
          (clientsAsync.isLoading && clientsAsync.value == null) ||
          (librariesAsync.isLoading && librariesAsync.value == null) ||
          (providersAsync.isLoading && providersAsync.value == null),
      error: clientsAsync.error ?? librariesAsync.error,
      providerCatalogUnavailable: providersAsync.hasError,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    return widget.mobile ? _buildMobile(context) : _buildDesktop(context);
  }

  Widget _buildDesktop(BuildContext context) {
    final data = _readData(withPlaceholders: true);
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final Widget child;
    if (!data.loading && data.error != null) {
      child = AppSectionError(
        key: const Key('downloaders-error-state'),
        title: l10n.downloaderConfigLoadFailed,
        message: apiErrorMessage(
          data.error!,
          fallback: l10n.downloaderConfigLoadFailedFallback,
          l10n: l10n,
        ),
        onRetry: _refresh,
      );
    } else {
      child = AppSkeletonizer(
        enabled: data.loading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (data.providerCatalogUnavailable)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.lg),
                child: Text(
                  l10n.downloaderProviderUnavailable,
                  style: context.appText.captionMuted,
                ),
              )
            else if (data.downloadableLibraries.isEmpty)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.lg),
                child: Text(
                  l10n.downloaderNoDownloadableLibraryProvider,
                  style: context.appText.captionMuted.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            if (data.clients.isEmpty)
              AppEmptyState(
                key: const Key('downloaders-empty-state'),
                message: l10n.downloaderEmpty,
              )
            else
              AppSettingsGroup(
                children: [
                  for (final client in data.clients)
                    _buildDesktopCard(context, client, data),
                ],
              ),
            SizedBox(height: spacing.lg),
            AppSettingsGroup(
              children: [
                AppSettingCreateCell(
                  key: const Key('configuration-download-client-create-button'),
                  title: l10n.downloaderCreate,
                  enabled: data.downloadableLibraries.isNotEmpty,
                  onTap: data.downloadableLibraries.isEmpty
                      ? null
                      : () => _openEditor(data),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return AppPageRefreshScope(onRefresh: _refresh, child: child);
  }

  Widget _buildDesktopCard(
    BuildContext context,
    DownloadClientDto client,
    _DownloadersData data,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final labels = data.labels(client, l10n);
    return Padding(
      key: Key('download-client-card-${client.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppSettingIconBox(icon: Icons.cloud_download_outlined),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.bodyMid,
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      '${labels.providerName} · ${labels.libraryName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.captionMuted,
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.sm),
              AppSettingInlineActions(
                editKey: Key('download-client-edit-${client.id}'),
                deleteKey: Key('download-client-delete-${client.id}'),
                onEdit: () => _openEditor(data, initialClient: client),
                onDelete: () => _deleteClient(client),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Padding(
            padding: EdgeInsets.only(left: spacing.xxl + spacing.md),
            child: Wrap(
              spacing: spacing.md,
              runSpacing: spacing.sm,
              children: [
                _buildInfoTile(
                  context,
                  l10n.commonProvider,
                  labels.providerName,
                ),
                _buildInfoTile(
                  context,
                  l10n.downloaderMediaLibraryLabel,
                  labels.libraryName,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(BuildContext context, String label, String value) {
    return Container(
      padding: EdgeInsets.all(context.appSpacing.sm),
      decoration: BoxDecoration(
        color: context.appColors.surfaceCard,
        borderRadius: context.appRadius.smBorder,
        border: Border.all(color: context.appColors.borderSubtle),
      ),
      child: Text('$label: $value', style: context.appText.caption),
    );
  }

  Widget _buildMobile(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final data = _readData();
    return ColoredBox(
      key: const Key('mobile-settings-downloaders'),
      color: context.appColors.surfaceCard,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(vertical: spacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppTabBar(
                controller: _tabController!,
                variant: AppTabBarVariant.compact,
                tabs: [
                  Tab(
                    key: const Key('mobile-downloaders-tab-downloaders'),
                    text: l10n.downloaderTabDownloaders,
                  ),
                  Tab(
                    key: const Key('mobile-downloaders-tab-guide'),
                    text: l10n.downloaderTabGuide,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController!,
              children: [
                AppKeepAlive(child: _buildMobileDownloadersTab(context, data)),
                AppKeepAlive(child: _buildMobileGuideTab(context, data)),
              ],
            ),
          ),
          MobileConfigBottomAction(
            buttonKey: const Key('mobile-downloaders-create-button'),
            label: l10n.downloaderAdd,
            showTopBorder: false,
            onPressed:
                data.loading ||
                    data.error != null ||
                    data.downloadableLibraries.isEmpty
                ? null
                : () => _openEditor(data),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDownloadersTab(
    BuildContext context,
    _DownloadersData data,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    const emptyLabels = (providerName: '', libraryName: '');
    return MobileConfigRefreshBody(
      onRefresh: _refresh,
      padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppNoticeCard(
            key: const Key('mobile-downloaders-overview-card'),
            title: l10n.downloaderOverviewTitle,
            description: l10n.downloaderOverviewDescription,
            stats: [
              AppNoticeStat(
                label: l10n.downloaderConfiguredCount,
                value: '${data.clients.length}',
                valueStyle: context.appText.title,
              ),
              AppNoticeStat(
                label: l10n.downloaderAvailableLibraries,
                value: '${data.downloadableLibraries.length}',
                valueStyle: context.appText.title,
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          if (data.providerCatalogUnavailable) ...[
            AppNoticeCard(
              key: const Key('mobile-downloaders-provider-catalog-error'),
              leadingIcon: Icons.warning_amber_rounded,
              description: l10n.downloaderProviderUnavailable,
            ),
            SizedBox(height: spacing.md),
          ],
          MobileConfigListBody<DownloadClientDto>(
            loading: data.loading,
            error: data.error,
            items: data.clients,
            loadingBuilder: (_) => MobileConfigSkeletonList<DownloadClientDto>(
              items: downloadClientPlaceholders(count: 3),
              itemBuilder: (context, client) => _buildMobileCard(
                context,
                client,
                emptyLabels,
                onEdit: () {},
                onDelete: () {},
              ),
            ),
            errorTitle: l10n.downloaderLoadFailedTitle,
            errorMessage: data.error != null
                ? apiErrorMessage(
                    data.error!,
                    fallback: l10n.downloaderLoadFailedFallback,
                    l10n: l10n,
                  )
                : '',
            emptyMessage: l10n.downloaderEmpty,
            onRetry: _refresh,
            emptyKey: const Key('mobile-downloaders-empty-state'),
            errorKey: const Key('mobile-downloaders-error-state'),
            retryKey: const Key('mobile-downloaders-retry-button'),
            cardBuilder: (context, client) => _buildMobileCard(
              context,
              client,
              data.labels(client, l10n),
              onEdit: () => _openEditor(data, initialClient: client),
              onDelete: () => _deleteClient(client),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCard(
    BuildContext context,
    DownloadClientDto client,
    _DownloaderLabels labels, {
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return MobileEntityListCard(
      outerKey: Key('mobile-downloader-card-${client.id}'),
      bodyKey: Key('mobile-downloader-card-body-${client.id}'),
      leading: const MobileConfigIconBox(icon: Icons.cloud_download_outlined),
      title: Text(
        client.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.appText.bodyMid,
      ),
      body: [
        SizedBox(height: spacing.xs),
        Text(
          '${l10n.commonProvider}: ${labels.providerName}',
          style: context.appText.caption,
        ),
        Text(
          '${l10n.downloaderMediaLibraryLabel}: ${labels.libraryName}',
          style: context.appText.caption,
        ),
      ],
      onTap: onEdit,
      trailingAction: AppIconButton(
        key: Key('mobile-downloader-delete-${client.id}'),
        tooltip: l10n.commonDelete,
        size: AppIconButtonSize.mini,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    );
  }

  Widget _buildMobileGuideTab(BuildContext context, _DownloadersData data) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final hasLibraries = data.downloadableLibraries.isNotEmpty;
    final hasClients = data.clients.isNotEmpty;

    return MobileConfigRefreshBody(
      onRefresh: _refresh,
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MobileConfigOnboardingCard(
            key: const Key('mobile-downloaders-guide-step-libraries'),
            title: l10n.downloaderGuideLibrariesTitle,
            description: l10n.downloaderGuideLibrariesDescription,
            tip: l10n.downloaderGuideLibrariesTip,
            badgeLabel: hasLibraries
                ? l10n.downloaderGuideConfigured
                : l10n.downloaderGuidePending,
            badgeTone: hasLibraries
                ? AppBadgeTone.success
                : AppBadgeTone.warning,
            actionLabel: l10n.downloaderGuideGoToLibraries,
            onActionTap: () =>
                GoRouter.of(context).push(mobileSettingsMediaLibrariesPath),
          ),
          SizedBox(height: spacing.md),
          MobileConfigOnboardingCard(
            key: const Key('mobile-downloaders-guide-step-downloaders'),
            title: l10n.downloaderGuideConfigureTitle,
            description: l10n.downloaderGuideConfigureDescription,
            tip: l10n.downloaderGuideSensitiveHint,
            badgeLabel: hasClients
                ? l10n.downloaderGuideConfigured
                : l10n.downloaderGuidePending,
            badgeTone: hasClients ? AppBadgeTone.success : AppBadgeTone.warning,
            actionLabel: l10n.downloaderGuideSwitchToDownloaders,
            onActionTap: () => _tabController!.animateTo(0),
          ),
        ],
      ),
    );
  }
}

class _DownloadersData {
  _DownloadersData({
    required this.clients,
    required this.libraries,
    required this.providers,
    required this.loading,
    required this.error,
    required this.providerCatalogUnavailable,
  }) : providersByKey = {
         for (final provider in providers) provider.providerKey: provider,
       },
       librariesById = {for (final library in libraries) library.id: library} {
    downloadableLibraries = libraries
        .where(
          (library) =>
              providersByKey[library.providerKey]?.supportsDownloads ?? false,
        )
        .toList();
  }

  final List<DownloadClientDto> clients;
  final List<MediaLibraryDto> libraries;
  final List<MediaProviderDto> providers;
  final Map<String, MediaProviderDto> providersByKey;
  final Map<int, MediaLibraryDto> librariesById;
  late final List<MediaLibraryDto> downloadableLibraries;
  final bool loading;
  final Object? error;
  final bool providerCatalogUnavailable;

  _DownloaderLabels labels(DownloadClientDto client, AppLocalizations l10n) {
    final library = librariesById[client.libraryId];
    final provider = providersByKey[library?.providerKey];
    return (
      providerName:
          provider?.displayName ??
          library?.providerKey ??
          l10n.downloaderUnknownProvider,
      libraryName:
          library?.name ?? l10n.downloaderUnmatchedLibrary(client.libraryId),
    );
  }

  List<MediaLibraryDto> librariesForEdit(DownloadClientDto client) {
    if (downloadableLibraries.any(
      (library) => library.id == client.libraryId,
    )) {
      return downloadableLibraries;
    }
    final currentLibrary = librariesById[client.libraryId];
    return currentLibrary == null
        ? downloadableLibraries
        : [currentLibrary, ...downloadableLibraries];
  }
}
