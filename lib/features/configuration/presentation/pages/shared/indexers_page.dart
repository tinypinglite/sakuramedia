import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/configuration/data/dto/download_client_dto.dart';
import 'package:sakuramedia/features/configuration/data/dto/indexer_settings_dto.dart';
import 'package:sakuramedia/features/configuration/presentation/configuration_placeholders.dart';
import 'package:sakuramedia/features/configuration/presentation/forms/indexer_entry_form.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/indexer_connection_test_provider.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/mobile/mobile_config_widgets.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/config_delete_helpers.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/indexer_connection_test_panel.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/indexer_entry_editor.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_info_block.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';

/// 索引器设置页：桌面分类页与移动子页共用 provider、动作和编辑表单。
class IndexersPage extends ConsumerStatefulWidget {
  const IndexersPage({super.key, required this.mobile, this.active = true});

  final bool mobile;
  final bool active;

  @override
  ConsumerState<IndexersPage> createState() => _IndexersPageState();
}

class _IndexersPageState extends ConsumerState<IndexersPage> {
  final TextEditingController _searchController = TextEditingController();
  final Object _connectionTestScope = Object();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_handleSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_handleSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _handleSearchChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() {
    return Future.wait<void>([
      ref.read(indexerSettingsProvider.notifier).reload(),
      ref.read(downloadClientsProvider.notifier).reload(),
    ]);
  }

  Future<void> _testConnection() async {
    final result = await ref
        .read(indexerConnectionTestProvider(_connectionTestScope).notifier)
        .testConnection(
          () => ref.read(indexerSettingsApiProvider).testConnection(),
        );
    if (!mounted || result == null) return;
    final l10n = AppLocalizations.of(context);
    showToast(
      result.healthy
          ? l10n.indexerConnectionHealthy
          : l10n.indexerConnectionTestFailed,
      tone: result.healthy ? AppToastTone.success : AppToastTone.error,
    );
  }

  Future<void> _saveDesktopEdit(_IndexersData data, {int? editIndex}) async {
    final entry = await showIndexerEntryEditor(
      context,
      mobile: false,
      existingEntries: data.indexers,
      downloadClients: data.clients,
      initialEntry: editIndex == null ? null : data.indexers[editIndex],
    );
    if (entry == null || !mounted) return;
    final next = List<IndexerEntryDto>.of(data.indexers);
    if (editIndex == null) {
      next.add(entry);
    } else {
      next[editIndex] = entry;
    }
    final l10n = AppLocalizations.of(context);
    await saveIndexerDraft(
      ref: ref,
      context: context,
      indexers: next,
      successToast: editIndex == null
          ? l10n.indexerCreated
          : l10n.indexerUpdated,
    );
  }

  Future<void> _deleteIndexer(
    int index,
    _IndexersData data, {
    bool mobile = false,
  }) async {
    final entry = data.indexers[index];
    final l10n = AppLocalizations.of(context);
    final nextIndexers = List<IndexerEntryDto>.of(data.indexers)
      ..removeAt(index);
    if (mobile) {
      await showAppConfigDeleteConfirm(
        context: context,
        title: l10n.indexerDeleteTitle,
        message: l10n.indexerDeleteMessage(entry.name),
        dialogKey: const Key('mobile-indexer-delete-drawer'),
        confirmKey: const Key('mobile-indexer-delete-confirm-button'),
        onDelete: () async {
          await ref
              .read(indexerSettingsProvider.notifier)
              .saveDraft(indexers: nextIndexers);
        },
        successToast: l10n.indexerDeleted,
        failureFallback: l10n.indexerDeleteFailed,
      );
      return;
    }
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.indexerDeleteTitle,
      message: l10n.indexerDeleteMessage(entry.name),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: const Key('configuration-indexer-delete-dialog'),
      confirmKey: const Key('configuration-indexer-delete-confirm-button'),
      cancelKey: const Key('configuration-indexer-delete-cancel-button'),
    );
    if (!confirmed || !mounted) return;
    await saveIndexerDraft(
      ref: ref,
      context: context,
      indexers: nextIndexers,
      successToast: l10n.indexerDeleted,
    );
  }

  Future<void> _openMobileEditor(
    _IndexersData data, {
    IndexerEntryDto? initialEntry,
  }) {
    return showIndexerEntryEditor(
      context,
      mobile: true,
      existingEntries: data.indexers,
      downloadClients: data.clients,
      initialEntry: initialEntry,
    );
  }

  Future<void> _handleMobileDetail(
    IndexerEntryDto entry,
    _IndexersData data,
  ) async {
    final action = await showAppBottomDrawer<_IndexerDetailAction>(
      context: context,
      drawerKey: const Key('mobile-indexer-detail-drawer'),
      heightFactor: 0.58,
      builder: (_) => _MobileIndexerDetailDrawer(
        entry: entry,
        hasInvalidBinding: !_boundClientsStillExist(entry, data.clients),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _IndexerDetailAction.edit:
        await _openMobileEditor(data, initialEntry: entry);
      case _IndexerDetailAction.delete:
        final index = data.indexers.indexWhere((item) => item.id == entry.id);
        if (index >= 0) await _deleteIndexer(index, data, mobile: true);
    }
  }

  _IndexersData _readData({bool withPlaceholders = false}) {
    final settingsAsync = ref.watch(indexerSettingsProvider);
    final clientsAsync = ref.watch(downloadClientsProvider);
    final settings = settingsAsync.value;
    return _IndexersData(
      indexers:
          settings?.draft.indexers ??
          (withPlaceholders
              ? indexerPlaceholders()
              : const <IndexerEntryDto>[]),
      clients:
          clientsAsync.value ??
          (withPlaceholders
              ? downloadClientPlaceholders()
              : const <DownloadClientDto>[]),
      loading:
          (settingsAsync.isLoading && settingsAsync.value == null) ||
          (clientsAsync.isLoading && clientsAsync.value == null),
      error: settingsAsync.error ?? clientsAsync.error,
      isSaving: settings?.isSaving ?? false,
      isDirty: settings?.isDirty ?? false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    ref.listen<AsyncValue<IndexerSettingsState>>(indexerSettingsProvider, (
      previous,
      next,
    ) {
      if (!identical(previous?.value?.draft, next.value?.draft)) {
        ref
            .read(indexerConnectionTestProvider(_connectionTestScope).notifier)
            .invalidate();
      }
    });
    return widget.mobile ? _buildMobile(context) : _buildDesktop(context);
  }

  Widget _buildDesktop(BuildContext context) {
    final data = _readData(withPlaceholders: true);
    final l10n = AppLocalizations.of(context);
    final Widget child;
    if (!data.loading && data.error != null) {
      child = AppSectionError(
        key: const Key('indexers-error-state'),
        title: l10n.indexerConfigLoadFailed,
        message: apiErrorMessage(
          data.error!,
          fallback: l10n.indexerConfigLoadFailedFallback,
          l10n: l10n,
        ),
        onRetry: _refresh,
      );
    } else {
      child = AppSkeletonizer(
        enabled: data.loading,
        child: _buildDesktopContent(context, data),
      );
    }
    return AppPageRefreshScope(onRefresh: _refresh, child: child);
  }

  Widget _buildDesktopContent(BuildContext context, _IndexersData data) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final connectionTest = ref.watch(
      indexerConnectionTestProvider(_connectionTestScope),
    );
    final query = _searchController.text.trim().toLowerCase();
    final filteredIndexers = query.isEmpty
        ? data.indexers
        : data.indexers
              .where((item) {
                final source =
                    '${item.name} ${item.url} ${item.kind} '
                            '${item.apiKey ?? ''} ${item.downloadClientNames}'
                        .toLowerCase();
                return source.contains(query);
              })
              .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppContentCard(
          title: l10n.indexerTestPanelTitle,
          headerBottomSpacing: spacing.md,
          child: IndexerConnectionTestPanel(
            key: const Key('configuration-indexer-connection-test-panel'),
            isTesting: connectionTest.isTesting,
            isTestEnabled: !data.isSaving && !connectionTest.isTesting,
            onTest: _testConnection,
            result: connectionTest.result,
            requestError: connectionTest.requestError,
            testButtonKey: const Key(
              'configuration-indexer-connection-test-button',
            ),
            resultKey: const Key(
              'configuration-indexer-connection-test-result',
            ),
          ),
        ),
        SizedBox(height: spacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.indexerListTitle,
                style: context.appText.captionMuted,
              ),
            ),
            AppButton(
              key: const Key('configuration-indexer-create-button'),
              onPressed: data.clients.isEmpty || data.isSaving
                  ? null
                  : () => _saveDesktopEdit(data),
              icon: const Icon(Icons.add_rounded),
              label: l10n.indexerAddAction,
              size: AppButtonSize.small,
              variant: AppButtonVariant.primary,
            ),
          ],
        ),
        if (data.clients.isEmpty) ...[
          SizedBox(height: spacing.sm),
          Text(
            l10n.indexerCreateDownloaderHint,
            style: context.appText.captionMuted,
          ),
        ],
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _searchController,
          hintText: l10n.indexerSearchHint,
          prefix: Icon(
            Icons.search_rounded,
            size: context.appComponentTokens.iconSizeSm,
            color: context.appTextPalette.muted,
          ),
          isDense: false,
        ),
        SizedBox(height: spacing.md),
        if (filteredIndexers.isEmpty)
          AppContentCard(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.xl,
              vertical: spacing.xxxl,
            ),
            child: AppEmptyState(
              icon: Icons.travel_explore_outlined,
              message: query.isEmpty
                  ? l10n.indexerEmptyDesktop
                  : l10n.indexerEmptyNoMatch,
            ),
          )
        else
          AppSettingsGroup(
            children: [
              for (final item in filteredIndexers)
                _buildDesktopCard(
                  context,
                  item,
                  data.indexers.indexOf(item),
                  data,
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildDesktopCard(
    BuildContext context,
    IndexerEntryDto entry,
    int index,
    _IndexersData data,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: Key('indexer-entry-card-$index'),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: Row(
        children: [
          IndexerSourceAvatar(kind: entry.kind),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.bodyMid,
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    IndexerKindBadge(kind: entry.kind),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(
                  entry.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.caption,
                ),
                SizedBox(height: spacing.xs),
                Text(
                  l10n.indexerApiKeyLine(_apiKeyStatus(l10n, entry)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMuted,
                ),
                SizedBox(height: spacing.xs),
                Text(
                  l10n.indexerDownloaderLine(entry.downloadClientNames),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMuted,
                ),
              ],
            ),
          ),
          SizedBox(width: spacing.md),
          AppSettingInlineActions(
            editKey: Key('indexer-entry-edit-$index'),
            deleteKey: Key('indexer-entry-delete-$index'),
            onEdit: () {
              if (!data.isSaving) _saveDesktopEdit(data, editIndex: index);
            },
            onDelete: () {
              if (!data.isSaving) _deleteIndexer(index, data);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMobile(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final data = _readData();
    return ColoredBox(
      key: const Key('mobile-settings-indexers'),
      color: context.appColors.surfaceCard,
      child: Column(
        children: [
          Expanded(
            child: MobileConfigRefreshBody(
              onRefresh: _refresh,
              child: _buildMobileBody(context, data),
            ),
          ),
          MobileConfigBottomAction(
            buttonKey: const Key('mobile-indexers-create-button'),
            label: l10n.indexerAdd,
            padding: EdgeInsets.symmetric(vertical: spacing.md),
            onPressed: !data.loading && data.clients.isNotEmpty
                ? () => _openMobileEditor(data)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileBody(BuildContext context, _IndexersData data) {
    final l10n = AppLocalizations.of(context);
    if (!data.loading &&
        data.error != null &&
        data.indexers.isEmpty &&
        data.clients.isEmpty) {
      return AppMobileSectionError(
        key: const Key('mobile-indexers-error-state'),
        title: l10n.indexerLoadFailedTitle,
        message: apiErrorMessage(
          data.error!,
          fallback: l10n.indexerLoadFailedFallback,
          l10n: l10n,
        ),
        onRetry: _refresh,
        retryButtonKey: const Key('mobile-indexers-retry-button'),
      );
    }

    final spacing = context.appSpacing;
    final displayIndexers = data.loading
        ? indexerPlaceholders(count: 3)
        : data.indexers;
    final connectionTest = ref.watch(
      indexerConnectionTestProvider(_connectionTestScope),
    );

    return AppSkeletonizer(
      enabled: data.loading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppNoticeCard(
            key: const Key('mobile-indexers-overview-card'),
            title: l10n.indexerOverviewTitle,
            description: l10n.indexerOverviewDescription,
            stats: [
              AppNoticeStat(
                label: l10n.indexerApiKeyConfigured,
                value: l10n.indexerCountValue(
                  displayIndexers.where((entry) => entry.hasApiKey).length,
                ),
              ),
              AppNoticeStat(
                label: l10n.indexerCountLabel,
                value: '${displayIndexers.length}',
              ),
              AppNoticeStat(
                label: l10n.indexerBoundDownloadClientsLabel,
                value:
                    '${displayIndexers.where((entry) => _boundClientsStillExist(entry, data.clients)).length}',
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          AppContentCard(
            key: const Key('mobile-indexers-connection-test-card'),
            padding: EdgeInsets.all(spacing.md),
            child: IndexerConnectionTestPanel(
              key: const Key('mobile-indexers-connection-test-panel'),
              isTesting: connectionTest.isTesting,
              isTestEnabled:
                  !data.isSaving && !data.isDirty && !connectionTest.isTesting,
              onTest: _testConnection,
              result: connectionTest.result,
              requestError: connectionTest.requestError,
              disabledMessage: data.isDirty
                  ? l10n.indexerUnsavedTestHint
                  : null,
              testButtonKey: const Key(
                'mobile-indexers-connection-test-button',
              ),
              resultKey: const Key('mobile-indexers-connection-test-result'),
            ),
          ),
          SizedBox(height: spacing.md),
          if (!data.loading && data.clients.isEmpty) ...[
            MobileConfigOnboardingCard(
              key: const Key('mobile-indexers-guide-downloaders'),
              title: l10n.indexerGuideCreateDownloaderTitle,
              description: l10n.indexerGuideCreateDownloaderDescription,
              actionLabel: l10n.indexerGuideGoToDownloaders,
              onActionTap: () =>
                  GoRouter.of(context).push(mobileSettingsDownloadersPath),
            ),
            SizedBox(height: spacing.md),
          ],
          if (displayIndexers.isEmpty)
            MobileConfigEmptyCard(
              key: const Key('mobile-indexers-empty-state'),
              message: l10n.indexerEmpty,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (
                  var index = 0;
                  index < displayIndexers.length;
                  index++
                ) ...[
                  if (index > 0) SizedBox(height: spacing.sm),
                  _MobileIndexerCard(
                    entry: displayIndexers[index],
                    hasInvalidBinding:
                        !data.loading &&
                        !_boundClientsStillExist(
                          displayIndexers[index],
                          data.clients,
                        ),
                    onTap: data.loading
                        ? () {}
                        : () =>
                              _handleMobileDetail(displayIndexers[index], data),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _IndexersData {
  const _IndexersData({
    required this.indexers,
    required this.clients,
    required this.loading,
    required this.error,
    required this.isSaving,
    required this.isDirty,
  });

  final List<IndexerEntryDto> indexers;
  final List<DownloadClientDto> clients;
  final bool loading;
  final Object? error;
  final bool isSaving;
  final bool isDirty;
}

bool _boundClientsStillExist(
  IndexerEntryDto entry,
  List<DownloadClientDto> clients,
) {
  final existingIds = clients.map((client) => client.id).toSet();
  return entry.downloadClients.isNotEmpty &&
      entry.downloadClientIds.every(existingIds.contains);
}

String _apiKeyStatus(AppLocalizations l10n, IndexerEntryDto entry) =>
    entry.hasApiKey ? l10n.indexerConfigured : l10n.indexerNotConfigured;

String _boundClientsLabel(AppLocalizations l10n, IndexerEntryDto entry) =>
    entry.downloadClientNames.isEmpty
    ? l10n.indexerNotMatched
    : entry.downloadClientNames;

class _InvalidBindingBanner extends StatelessWidget {
  const _InvalidBindingBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.appSpacing.sm),
      decoration: BoxDecoration(
        color: context.appColors.warningSurface,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Text(
        AppLocalizations.of(context).indexerBoundDownloaderInvalid,
        style: context.appText.caption.copyWith(
          color: context.appTextPalette.primary,
        ),
      ),
    );
  }
}

class _MobileIndexerCard extends StatelessWidget {
  const _MobileIndexerCard({
    required this.entry,
    required this.hasInvalidBinding,
    required this.onTap,
  });

  final IndexerEntryDto entry;
  final bool hasInvalidBinding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return MobileEntityListCard(
      outerKey: Key('mobile-indexer-card-${entry.id}'),
      bodyKey: Key('mobile-indexer-card-body-${entry.id}'),
      leading: IndexerSourceAvatar(kind: entry.kind),
      title: Text(entry.name, style: context.appText.bodyBold),
      titleTrailing: IndexerKindBadge(kind: entry.kind),
      body: [
        SizedBox(height: spacing.xs),
        Text(entry.url, style: context.appText.caption),
        SizedBox(height: spacing.sm),
        Text(
          l10n.indexerApiKeyLine(_apiKeyStatus(l10n, entry)),
          style: context.appText.caption,
        ),
        SizedBox(height: spacing.sm),
        Text(
          l10n.indexerBoundDownloadClientsLine(_boundClientsLabel(l10n, entry)),
          style: context.appText.caption,
        ),
        if (hasInvalidBinding) ...[
          SizedBox(height: spacing.sm),
          _InvalidBindingBanner(
            key: Key('mobile-indexer-invalid-binding-${entry.id}'),
          ),
        ],
      ],
      onTap: onTap,
    );
  }
}

enum _IndexerDetailAction { edit, delete }

class _MobileIndexerDetailDrawer extends StatelessWidget {
  const _MobileIndexerDetailDrawer({
    required this.entry,
    required this.hasInvalidBinding,
  });

  final IndexerEntryDto entry;
  final bool hasInvalidBinding;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return AppBottomDrawerScrollRegion(
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.name, style: context.appText.subtitle),
                      SizedBox(height: spacing.xs),
                      Text(entry.url, style: context.appText.caption),
                    ],
                  ),
                ),
                IndexerKindBadge(kind: entry.kind),
              ],
            ),
            SizedBox(height: spacing.lg),
            AppInfoBlock(
              label: l10n.indexerKindLabel,
              value: entry.kind.toUpperCase(),
            ),
            SizedBox(height: spacing.sm),
            AppInfoBlock(
              label: l10n.commonApiKey,
              value: _apiKeyStatus(l10n, entry),
            ),
            SizedBox(height: spacing.sm),
            AppInfoBlock(
              label: l10n.indexerBoundDownloadClientLabel,
              value: _boundClientsLabel(l10n, entry),
            ),
            if (hasInvalidBinding) ...[
              SizedBox(height: spacing.sm),
              const _InvalidBindingBanner(),
            ],
            SizedBox(height: spacing.xl),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    key: const Key('mobile-indexer-detail-edit-button'),
                    label: l10n.commonEdit,
                    variant: AppButtonVariant.primary,
                    onPressed: () =>
                        Navigator.of(context).pop(_IndexerDetailAction.edit),
                  ),
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  child: AppButton(
                    key: const Key('mobile-indexer-detail-delete-button'),
                    label: l10n.commonDelete,
                    variant: AppButtonVariant.danger,
                    onPressed: () =>
                        Navigator.of(context).pop(_IndexerDetailAction.delete),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
