import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/providers/storage_connections_provider.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_wizard.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_editor.dart';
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

/// 媒体库设置页：桌面分类页与移动子页共用同一份数据、动作和编辑器。
class MediaLibrariesPage extends ConsumerStatefulWidget {
  const MediaLibrariesPage({
    super.key,
    required this.mobile,
    this.active = true,
  });

  final bool mobile;
  final bool active;

  @override
  ConsumerState<MediaLibrariesPage> createState() => _MediaLibrariesPageState();
}

class _MediaLibrariesPageState extends ConsumerState<MediaLibrariesPage> {
  @override
  void didUpdateWidget(covariant MediaLibrariesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) {
          ref.read(mediaProviderCatalogProvider.notifier).reload();
        }
      });
    }
  }

  Future<List<MediaProviderDto>?> _loadCatalog({bool showError = true}) async {
    try {
      return await ref.read(mediaProviderCatalogProvider.future);
    } catch (error) {
      if (showError && mounted) {
        final l10n = AppLocalizations.of(context);
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaLibraryProviderCatalogLoadFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
      return null;
    }
  }

  Future<void> _refreshDesktop() {
    return Future.wait<void>([
      ref.read(mediaLibrariesProvider.notifier).reload(),
      ref.read(mediaProviderCatalogProvider.notifier).reload(),
    ]);
  }

  Future<void> _refreshMobile() async {
    final message = await ref.read(mediaLibrariesProvider.notifier).refresh();
    if (mounted && message != null) showToast(message);
  }

  Future<void> _createLibrary() async {
    final l10n = AppLocalizations.of(context);
    try {
      final connections = await ref.read(storageConnectionsProvider.future);
      final v21Providers = await ref.read(
        storageProviderCatalogProvider.future,
      );
      if (!mounted) return;
      if (v21Providers.isNotEmpty) {
        await showMediaLibraryWizard(
          context,
          mobile: widget.mobile,
          connections: connections,
          providers: v21Providers,
        );
        return;
      }
    } catch (_) {
      // 回退到旧版 Provider 目录创建向导（兼容尚未拆层的服务端测试）。
    }
    final providers = await _loadCatalog();
    if (!mounted || providers == null) return;
    if (providers.isEmpty) {
      showToast(l10n.mediaLibraryNoProviderInstalled, tone: AppToastTone.warning);
      return;
    }
    await showMediaLibraryEditor(
      context,
      mobile: widget.mobile,
      providers: providers,
    );
  }

  Future<void> _editLibrary(MediaLibraryDto library) async {
    final l10n = AppLocalizations.of(context);
    if (library.isExternalScan || library.connectionId > 0) {
      try {
        final connections = await ref.read(storageConnectionsProvider.future);
        final v21Providers = await ref.read(
          storageProviderCatalogProvider.future,
        );
        if (!mounted) return;
        if (connections.any((c) => c.id == library.connectionId)) {
          await showMediaLibraryWizard(
            context,
            mobile: widget.mobile,
            connections: connections,
            providers: v21Providers,
            initialLibrary: library,
          );
          return;
        }
        if (library.isExternalScan) {
          showToast(
            l10n.storageConnectionLoadFailed,
            tone: AppToastTone.error,
          );
          return;
        }
      } catch (error) {
        if (library.isExternalScan) {
          if (mounted) {
            showToast(
              apiErrorMessage(
                error,
                fallback: l10n.storageConnectionLoadFailed,
                l10n: l10n,
              ),
              tone: AppToastTone.error,
            );
          }
          return;
        }
        // 托管库读取连接失败时降级旧编辑器。
      }
    }
    final providers =
        await _loadCatalog(showError: false) ?? const <MediaProviderDto>[];
    if (!mounted) return;
    await showMediaLibraryEditor(
      context,
      mobile: widget.mobile,
      providers: providers,
      initialLibrary: library,
    );
  }

  Future<void> _deleteLibrary(MediaLibraryDto library) async {
    final l10n = AppLocalizations.of(context);
    await showAppConfigDeleteConfirm(
      context: context,
      title: l10n.mediaLibraryDeleteTitle,
      message: library.isExternalScan
          ? l10n.mediaLibraryDeleteScanConfirmMessage(library.name)
          : l10n.mediaLibraryDeleteMessage(library.name),
      dialogKey: widget.mobile
          ? const Key('mobile-media-library-delete-drawer')
          : null,
      onDelete: () => ref
          .read(mediaLibrariesProvider.notifier)
          .delete(library.id, purgeIndex: library.isExternalScan),
      successToast: l10n.mediaLibraryDeleted,
      failureFallback: l10n.mediaLibraryDeleteFailed,
    );
  }

  Future<void> _handleMobileActions(MediaLibraryDto library) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_MediaLibraryAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      drawerKey: const Key('mobile-media-library-actions-drawer'),
      title: library.name,
      items: [
        AppMenuItem(
          key: const Key('mobile-media-library-action-edit'),
          value: _MediaLibraryAction.edit,
          label: l10n.mediaLibraryEditAction,
          icon: Icons.edit_outlined,
        ),
        AppMenuItem(
          key: const Key('mobile-media-library-action-delete'),
          value: _MediaLibraryAction.delete,
          label: l10n.mediaLibraryDeleteAction,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _MediaLibraryAction.edit:
        await _editLibrary(library);
      case _MediaLibraryAction.delete:
        await _deleteLibrary(library);
    }
  }

  Widget? _buildCatalogStatusNotice(
    BuildContext context,
    AsyncValue<List<MediaProviderDto>> catalog, {
    required double bottomSpacing,
  }) {
    final l10n = AppLocalizations.of(context);
    final (IconData icon, String description)? notice;
    if (catalog.hasError) {
      notice = (
        Icons.warning_amber_rounded,
        l10n.mediaLibraryProviderCatalogUnavailable,
      );
    } else if (catalog.hasValue && catalog.value!.isEmpty) {
      notice = (
        Icons.extension_off_outlined,
        l10n.mediaLibraryNoProviderInstalled,
      );
    } else {
      notice = null;
    }
    if (notice == null) return null;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: AppNoticeCard(leadingIcon: notice.$1, description: notice.$2),
    );
  }

  String _providerLabel(
    AppLocalizations l10n,
    MediaLibraryDto library,
    MediaProviderDto? provider, {
    required bool catalogReady,
  }) {
    final base =
        provider?.displayName ??
        (catalogReady
            ? l10n.mediaLibraryProviderUnavailable(library.providerKey)
            : library.providerKey);
    final modeTag = library.isExternalScan
        ? (library.isVideoScan
              ? l10n.mediaLibraryBadgeScanVideo
              : l10n.mediaLibraryBadgeScanJav)
        : l10n.mediaLibraryBadgeManaged;
    final parts = <String>[
      modeTag,
      if (library.connectionName.isNotEmpty) library.connectionName else base,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    return widget.mobile ? _buildMobile(context) : _buildDesktop(context);
  }

  Widget _buildDesktop(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final libraries = ref.watch(mediaLibrariesProvider);
    final Widget content;
    if (libraries.hasError) {
      content = AppSectionError(
        key: const Key('media-libraries-error-state'),
        title: l10n.mediaLibraryLoadFailedTitle,
        message: apiErrorMessage(
          libraries.error!,
          fallback: l10n.mediaLibraryLoadFailedFallback,
          l10n: l10n,
        ),
        onRetry: () => ref.read(mediaLibrariesProvider.notifier).reload(),
      );
    } else {
      final catalog = ref.watch(mediaProviderCatalogProvider);
      final display = libraries.value ?? mediaLibraryPlaceholders();
      content = AppSkeletonizer(
        enabled: libraries.value == null,
        child: _buildDesktopLoaded(context, display, catalog),
      );
    }
    return AppPageRefreshScope(onRefresh: _refreshDesktop, child: content);
  }

  Widget _buildDesktopLoaded(
    BuildContext context,
    List<MediaLibraryDto> libraries,
    AsyncValue<List<MediaProviderDto>> catalog,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final providers = catalog.value ?? const <MediaProviderDto>[];
    final catalogNotice = _buildCatalogStatusNotice(
      context,
      catalog,
      bottomSpacing: spacing.lg,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppNoticeCard(
          leadingIcon: Icons.folder_open_outlined,
          title: l10n.mediaLibraryStorageTitle,
          description: l10n.mediaLibraryStorageDescriptionDesktop,
        ),
        SizedBox(height: spacing.lg),
        ?catalogNotice,
        if (libraries.isEmpty)
          AppEmptyState(
            key: const Key('media-libraries-empty-state'),
            message: l10n.mediaLibraryEmpty,
          )
        else
          AppSettingsGroup(
            dividerIndent: spacing.lg + spacing.xxl + spacing.md,
            children: [
              for (final library in libraries)
                _buildDesktopLibraryCell(
                  context,
                  library,
                  providers,
                  catalogReady: catalog.hasValue,
                ),
            ],
          ),
        SizedBox(height: spacing.lg),
        AppSettingsGroup(
          children: [
            AppSettingCreateCell(
              key: const Key('configuration-media-library-create-button'),
              title: l10n.mediaLibraryAdd,
              onTap: _createLibrary,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDesktopLibraryCell(
    BuildContext context,
    MediaLibraryDto library,
    List<MediaProviderDto> providers, {
    required bool catalogReady,
  }) {
    final l10n = AppLocalizations.of(context);
    final provider = providers.findByKey(library.providerKey);
    final unavailable = catalogReady && provider == null;
    return AppSettingCell(
      key: Key('media-library-card-${library.id}'),
      icon: Icons.folder_open_outlined,
      title: library.name,
      subtitle: _providerLabel(
        l10n,
        library,
        provider,
        catalogReady: catalogReady,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unavailable) ...[
            Text(
              l10n.mediaLibraryUnavailable,
              style: context.appText.captionError,
            ),
            SizedBox(width: context.appSpacing.sm),
          ],
          Text('ID ${library.id}', style: context.appText.captionMuted),
          SizedBox(width: context.appSpacing.sm),
          AppSettingInlineActions(
            editKey: Key('media-library-edit-${library.id}'),
            deleteKey: Key('media-library-delete-${library.id}'),
            onEdit: () => _editLibrary(library),
            onDelete: () => _deleteLibrary(library),
          ),
        ],
      ),
    );
  }

  Widget _buildMobile(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final libraries = ref.watch(mediaLibrariesProvider);
    final catalog = ref.watch(mediaProviderCatalogProvider);
    final providers = catalog.value ?? const <MediaProviderDto>[];
    final catalogNotice = _buildCatalogStatusNotice(
      context,
      catalog,
      bottomSpacing: spacing.md,
    );

    return ColoredBox(
      key: const Key('mobile-settings-media-libraries'),
      color: context.appColors.surfaceCard,
      child: Column(
        children: [
          Expanded(
            child: MobileConfigRefreshBody(
              onRefresh: _refreshMobile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppNoticeCard(
                    key: const Key('mobile-media-libraries-notice-card'),
                    leadingIcon: Icons.folder_open_outlined,
                    title: l10n.mediaLibraryStorageTitle,
                    description: l10n.mediaLibraryStorageDescriptionMobile,
                  ),
                  SizedBox(height: spacing.md),
                  ?catalogNotice,
                  MobileConfigListBody<MediaLibraryDto>(
                    loading: libraries.isLoading && libraries.value == null,
                    error: libraries.error,
                    items: libraries.value ?? const <MediaLibraryDto>[],
                    loadingBuilder: (_) =>
                        MobileConfigSkeletonList<MediaLibraryDto>(
                          items: mediaLibraryPlaceholders(count: 3),
                          itemBuilder: (context, library) =>
                              _buildMobileLibraryCard(
                                context,
                                library,
                                const <MediaProviderDto>[],
                                catalogReady: false,
                              ),
                        ),
                    errorTitle: l10n.mediaLibraryLoadFailedTitle,
                    errorMessage: libraries.hasError
                        ? apiErrorMessage(
                            libraries.error!,
                            fallback: l10n.mediaLibraryLoadFailedFallback,
                            l10n: l10n,
                          )
                        : '',
                    emptyMessage: l10n.mediaLibraryEmpty,
                    onRetry: () =>
                        ref.read(mediaLibrariesProvider.notifier).reload(),
                    cardBuilder: (context, library) => _buildMobileLibraryCard(
                      context,
                      library,
                      providers,
                      catalogReady: catalog.hasValue,
                    ),
                  ),
                ],
              ),
            ),
          ),
          MobileConfigBottomAction(
            label: l10n.mediaLibraryAdd,
            onPressed: _createLibrary,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLibraryCard(
    BuildContext context,
    MediaLibraryDto library,
    List<MediaProviderDto> providers, {
    required bool catalogReady,
  }) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final provider = providers.findByKey(library.providerKey);
    final unavailable = catalogReady && provider == null;
    return MobileEntityListCard(
      leading: MobileConfigIconBox(
        icon: Icons.folder_open_outlined,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(library.name, style: context.appText.bodyBold),
      body: [
        SizedBox(height: spacing.xs),
        Text(
          _providerLabel(l10n, library, provider, catalogReady: catalogReady),
          style: unavailable
              ? context.appText.captionError
              : context.appText.caption,
        ),
        SizedBox(height: spacing.sm),
        Text('ID: ${library.id}', style: context.appText.captionMuted),
        SizedBox(height: spacing.xs),
        Text(
          l10n.mediaLibraryUpdatedAt(
            formatUpdatedAtLabel(library.updatedAt) ?? l10n.commonUnknown,
          ),
          style: context.appText.captionMuted,
        ),
      ],
      onTap: () => _editLibrary(library),
      trailingAction: AppIconButton(
        key: Key('mobile-media-library-more-${library.id}'),
        tooltip: l10n.mediaLibraryMoreActions,
        backgroundColor: colors.surfaceMuted,
        borderColor: colors.borderSubtle,
        onPressed: () => _handleMobileActions(library),
        icon: const Icon(Icons.more_horiz_rounded),
      ),
    );
  }
}

enum _MediaLibraryAction { edit, delete }
