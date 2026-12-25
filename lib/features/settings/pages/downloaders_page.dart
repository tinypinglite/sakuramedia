import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

typedef _DownloaderLabels = ({String providerName, String libraryName});

/// 下载器设置页：桌面分类页与移动子页共用同一套列表、动作和编辑器。
class DownloadersPage extends ConsumerWidget {
  const DownloadersPage({super.key, required this.mobile, this.active = true});

  final bool mobile;
  final bool active;

  Future<void> _refresh(WidgetRef ref) {
    return Future.wait<void>([
      ref.read(downloadClientsProvider.notifier).reload(),
      ref.read(mediaLibrariesProvider.notifier).reload(),
      ref.read(mediaProviderCatalogProvider.notifier).reload(),
    ]);
  }

  Future<void> _openEditor(
    BuildContext context,
    _DownloadersData data, {
    DownloadClientDto? initialClient,
  }) {
    return showDownloadClientEditor(
      context,
      mobile: mobile,
      libraries: initialClient == null
          ? data.downloadableLibraries
          : data.librariesForEdit(initialClient),
      providers: data.providers,
      initialClient: initialClient,
    );
  }

  Future<void> _deleteClient(
    BuildContext context,
    WidgetRef ref,
    DownloadClientDto client,
  ) async {
    final l10n = AppLocalizations.of(context);
    await showAppConfigDeleteConfirm(
      context: context,
      title: l10n.downloaderDeleteTitle,
      message: l10n.downloaderDeleteMessage(client.name),
      dialogKey: mobile ? const Key('mobile-downloader-delete-drawer') : null,
      onDelete: () =>
          ref.read(downloadClientsProvider.notifier).delete(client.id),
      successToast: l10n.downloaderDeleted,
      failureFallback: l10n.downloaderDeleteFailed,
    );
  }

  _DownloadersData _readData(WidgetRef ref, {bool withPlaceholders = false}) {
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
          (librariesAsync.value
              ?.where((library) => library.isManaged)
              .toList()) ??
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
  Widget build(BuildContext context, WidgetRef ref) {
    if (!active) return const SizedBox.shrink();
    final data = _readData(ref, withPlaceholders: true);
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final noticeGap = mobile ? spacing.md : spacing.lg;

    final Widget child;
    if (!data.loading && data.error != null) {
      final message = apiErrorMessage(
        data.error!,
        fallback: mobile
            ? l10n.downloaderLoadFailedFallback
            : l10n.downloaderConfigLoadFailedFallback,
        l10n: l10n,
      );
      child = mobile
          ? AppMobileSectionError(
              key: const Key('downloaders-error-state'),
              title: l10n.downloaderLoadFailedTitle,
              message: message,
              onRetry: () => _refresh(ref),
            )
          : AppSectionError(
              key: const Key('downloaders-error-state'),
              title: l10n.downloaderConfigLoadFailed,
              message: message,
              onRetry: () => _refresh(ref),
            );
    } else {
      child = AppSkeletonizer(
        enabled: data.loading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppNoticeCard(
              key: Key(
                mobile
                    ? 'mobile-downloaders-overview-card'
                    : 'downloaders-overview-card',
              ),
              leadingIcon: Icons.cloud_download_outlined,
              title: l10n.downloaderOverviewTitle,
              description: l10n.downloaderOverviewDescription,
            ),
            SizedBox(height: noticeGap),
            if (!data.loading && data.providerCatalogUnavailable) ...[
              AppNoticeCard(
                key: Key(
                  mobile
                      ? 'mobile-downloaders-provider-catalog-error'
                      : 'downloaders-provider-catalog-error',
                ),
                leadingIcon: Icons.warning_amber_rounded,
                description: l10n.downloaderProviderUnavailable,
              ),
              SizedBox(height: noticeGap),
            ] else if (!data.loading && data.downloadableLibraries.isEmpty) ...[
              AppNoticeCard(
                key: const Key('downloaders-no-library-warning'),
                leadingIcon: Icons.warning_amber_rounded,
                description: l10n.downloaderNoDownloadableLibraryProvider,
              ),
              SizedBox(height: noticeGap),
            ],
            if (data.clients.isEmpty)
              AppEmptyState(
                key: const Key('downloaders-empty-state'),
                message: l10n.downloaderEmpty,
              )
            else
              AppSettingsGroup(
                dividerIndent: AppSettingCell.iconDividerIndent(context),
                children: [
                  for (final client in data.clients)
                    _buildClientCell(context, ref, client, data),
                ],
              ),
            SizedBox(height: spacing.lg),
            AppSettingsGroup(
              children: [
                AppSettingCreateCell(
                  key: const Key('configuration-download-client-create-button'),
                  title: l10n.downloaderCreate,
                  enabled:
                      !data.loading && data.downloadableLibraries.isNotEmpty,
                  onTap: data.loading || data.downloadableLibraries.isEmpty
                      ? null
                      : () => _openEditor(context, data),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (mobile) {
      return MobileConfigRefreshBody(
        key: const Key('mobile-settings-downloaders'),
        onRefresh: () => _refresh(ref),
        child: child,
      );
    }
    return AppPageRefreshScope(onRefresh: () => _refresh(ref), child: child);
  }

  Widget _buildClientCell(
    BuildContext context,
    WidgetRef ref,
    DownloadClientDto client,
    _DownloadersData data,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final labels = data.labels(client, l10n);
    return AppSettingCell(
      key: Key('download-client-card-${client.id}'),
      icon: Icons.cloud_download_outlined,
      title: client.name,
      subtitle: '${labels.providerName} · ${labels.libraryName}',
      onTap: data.loading
          ? null
          : () => _openEditor(context, data, initialClient: client),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconButton(
            key: Key('download-client-delete-${client.id}'),
            tooltip: l10n.commonDelete,
            size: AppIconButtonSize.inline,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: data.loading
                ? null
                : () => _deleteClient(context, ref, client),
          ),
          SizedBox(width: spacing.xs),
          const AppSettingCellChevron(),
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
