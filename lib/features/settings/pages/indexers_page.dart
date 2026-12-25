import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/settings/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/settings/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/features/settings/widgets/indexer_connection_test_panel.dart';
import 'package:sakuramedia/features/settings/widgets/indexer_entry_editor.dart';
import 'package:sakuramedia/features/settings/widgets/indexer_entry_form.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

typedef _IndexersData = ({
  List<IndexerEntryDto> indexers,
  List<DownloadClientDto> clients,
  Set<int> clientIds,
  bool loading,
  Object? error,
  bool isSaving,
  bool isDirty,
});

/// 索引器设置页：桌面分类页与移动子页共用同一套列表、搜索、连通性测试和编辑器。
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

  Future<void> _refresh() => Future.wait<void>([
    ref.read(indexerSettingsProvider.notifier).reload(),
    ref.read(downloadClientsProvider.notifier).reload(),
  ]);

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

  Future<void> _openEditor(
    _IndexersData data, {
    IndexerEntryDto? initialEntry,
    int? editIndex,
  }) {
    return showIndexerEntryEditor(
      context,
      mobile: widget.mobile,
      existingEntries: data.indexers,
      downloadClients: data.clients,
      initialEntry: initialEntry,
      editingIndex: editIndex,
    );
  }

  Future<void> _deleteIndexer(int index, _IndexersData data) async {
    final entry = data.indexers[index];
    final l10n = AppLocalizations.of(context);
    final nextIndexers = List<IndexerEntryDto>.of(data.indexers)
      ..removeAt(index);
    await showAppConfigDeleteConfirm(
      context: context,
      title: l10n.indexerDeleteTitle,
      message: l10n.indexerDeleteMessage(entry.name),
      dialogKey: widget.mobile
          ? const Key('mobile-indexer-delete-drawer')
          : const Key('configuration-indexer-delete-dialog'),
      onDelete: () => ref
          .read(indexerSettingsProvider.notifier)
          .saveDraft(indexers: nextIndexers),
      successToast: l10n.indexerDeleted,
      failureFallback: l10n.indexerDeleteFailed,
    );
  }

  _IndexersData _readData({bool withPlaceholders = false}) {
    final settingsAsync = ref.watch(indexerSettingsProvider);
    final clientsAsync = ref.watch(downloadClientsProvider);
    final settings = settingsAsync.value;
    final clients =
        clientsAsync.value ??
        (withPlaceholders
            ? downloadClientPlaceholders()
            : const <DownloadClientDto>[]);
    return (
      indexers:
          settings?.draft.indexers ??
          (withPlaceholders
              ? indexerPlaceholders()
              : const <IndexerEntryDto>[]),
      clients: clients,
      clientIds: clients.map((client) => client.id).toSet(),
      loading:
          (settingsAsync.isLoading && settingsAsync.value == null) ||
          (clientsAsync.isLoading && clientsAsync.value == null),
      error: settingsAsync.error ?? clientsAsync.error,
      isSaving: settings?.isSaving ?? false,
      isDirty: settings?.isDirty ?? false,
    );
  }

  Widget _buildConnectionTestCard(BuildContext context, _IndexersData data) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final connectionTest = ref.watch(
      indexerConnectionTestProvider(_connectionTestScope),
    );
    final panel = IndexerConnectionTestPanel(
      isTesting: connectionTest.isTesting,
      isTestEnabled:
          !data.loading &&
          !data.isSaving &&
          (!widget.mobile || !data.isDirty) &&
          !connectionTest.isTesting,
      showTitle: widget.mobile,
      onTest: _testConnection,
      result: connectionTest.result,
      requestError: connectionTest.requestError,
      disabledMessage: widget.mobile && data.isDirty
          ? l10n.indexerUnsavedTestHint
          : null,
    );
    return AppContentCard(
      title: widget.mobile ? null : l10n.indexerTestPanelTitle,
      padding: widget.mobile ? EdgeInsets.all(spacing.md) : null,
      headerBottomSpacing: widget.mobile ? null : spacing.md,
      child: panel,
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

    final data = _readData(withPlaceholders: true);
    final l10n = AppLocalizations.of(context);
    final Widget child;
    if (!data.loading && data.error != null) {
      final message = apiErrorMessage(
        data.error!,
        fallback: widget.mobile
            ? l10n.indexerLoadFailedFallback
            : l10n.indexerConfigLoadFailedFallback,
        l10n: l10n,
      );
      child = widget.mobile
          ? AppMobileSectionError(
              title: l10n.indexerLoadFailedTitle,
              message: message,
              onRetry: _refresh,
            )
          : AppSectionError(
              title: l10n.indexerConfigLoadFailed,
              message: message,
              onRetry: _refresh,
            );
    } else {
      child = AppSkeletonizer(
        enabled: data.loading,
        child: _buildContent(context, data),
      );
    }

    if (widget.mobile) {
      return MobileConfigRefreshBody(onRefresh: _refresh, child: child);
    }
    return AppPageRefreshScope(onRefresh: _refresh, child: child);
  }

  Widget _buildContent(BuildContext context, _IndexersData data) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final sectionGap = widget.mobile ? spacing.md : spacing.lg;
    final query = _searchController.text.trim().toLowerCase();
    final filteredIndexers = <(int, IndexerEntryDto)>[
      for (var i = 0; i < data.indexers.length; i++)
        if (query.isEmpty || _matchesQuery(data.indexers[i], query))
          (i, data.indexers[i]),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppNoticeCard(
          leadingIcon: Icons.travel_explore_outlined,
          title: l10n.indexerOverviewTitle,
          description: l10n.indexerOverviewDescription,
        ),
        if (!data.loading && data.clients.isEmpty) ...[
          SizedBox(height: sectionGap),
          AppNoticeCard(
            key: const Key('indexers-no-downloader-warning'),
            leadingIcon: Icons.warning_amber_rounded,
            title: l10n.indexerGuideCreateDownloaderTitle,
            description: l10n.indexerGuideCreateDownloaderDescription,
          ),
        ],
        SizedBox(height: sectionGap),
        _buildConnectionTestCard(context, data),
        SizedBox(height: sectionGap),
        AppTextField(
          controller: _searchController,
          hintText: l10n.indexerSearchHint,
          prefix: Icon(
            Icons.search_rounded,
            size: context.appComponentTokens.iconSizeSm,
            color: context.appTextPalette.muted,
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: context.appFormTokens.fieldHorizontalPadding,
            vertical:
                context.appFormTokens.fieldVerticalPadding +
                context.appSpacing.xs,
          ),
        ),
        SizedBox(height: spacing.md),
        if (filteredIndexers.isEmpty)
          AppEmptyState(
            key: const Key('indexers-empty-state'),
            icon: Icons.travel_explore_outlined,
            message: query.isEmpty
                ? l10n.indexerEmptyDesktop
                : l10n.indexerEmptyNoMatch,
          )
        else
          AppSettingsGroup(
            dividerIndent: AppSettingCell.iconDividerIndent(context),
            children: [
              for (final (index, item) in filteredIndexers)
                _buildIndexerRow(context, item, index, data),
            ],
          ),
        SizedBox(height: spacing.lg),
        AppSettingsGroup(
          children: [
            AppSettingCreateCell(
              key: const Key('indexer-create-button'),
              title: l10n.indexerAddAction,
              enabled:
                  !data.loading && !data.isSaving && data.clients.isNotEmpty,
              onTap: data.loading || data.isSaving || data.clients.isEmpty
                  ? null
                  : () => _openEditor(data),
            ),
          ],
        ),
      ],
    );
  }

  bool _matchesQuery(IndexerEntryDto item, String query) {
    final source =
        '${item.name} ${item.url} ${item.kind} '
                '${item.apiKey ?? ''} ${item.downloadClientNames}'
            .toLowerCase();
    return source.contains(query);
  }

  Widget _buildIndexerRow(
    BuildContext context,
    IndexerEntryDto entry,
    int index,
    _IndexersData data,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final hasInvalidBinding =
        !data.loading && !_boundClientsStillExist(entry, data.clientIds);
    final subtitle = [
      entry.url,
      '${l10n.indexerApiKeyLine(_apiKeyStatus(l10n, entry))} · '
          '${l10n.indexerDownloaderLine(_boundClientsLabel(l10n, entry))}',
    ].join('\n');

    final cell = AppSettingCell(
      key: Key('indexer-entry-row-$index'),
      icon: Icons.travel_explore_outlined,
      title: entry.name,
      subtitle: subtitle,
      subtitleMaxLines: 3,
      onTap: data.loading || data.isSaving
          ? null
          : () => _openEditor(data, initialEntry: entry, editIndex: index),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IndexerKindBadge(kind: entry.kind),
          SizedBox(width: spacing.xs),
          AppIconButton(
            key: Key('indexer-entry-delete-$index'),
            tooltip: l10n.commonDelete,
            size: AppIconButtonSize.inline,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: data.loading || data.isSaving
                ? null
                : () => _deleteIndexer(index, data),
          ),
          SizedBox(width: spacing.xs),
          const AppSettingCellChevron(),
        ],
      ),
    );
    if (!hasInvalidBinding) return cell;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cell,
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.lg, 0, spacing.lg, spacing.md),
          child: _buildInvalidBindingBanner(context),
        ),
      ],
    );
  }

  Widget _buildInvalidBindingBanner(BuildContext context) {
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

bool _boundClientsStillExist(IndexerEntryDto entry, Set<int> clientIds) {
  return entry.downloadClients.isNotEmpty &&
      entry.downloadClientIds.every(clientIds.contains);
}

String _apiKeyStatus(AppLocalizations l10n, IndexerEntryDto entry) =>
    entry.hasApiKey ? l10n.indexerConfigured : l10n.indexerNotConfigured;

String _boundClientsLabel(AppLocalizations l10n, IndexerEntryDto entry) =>
    entry.downloadClientNames.isEmpty
    ? l10n.indexerNotMatched
    : entry.downloadClientNames;
