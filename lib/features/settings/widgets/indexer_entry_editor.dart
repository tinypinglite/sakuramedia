import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/settings/widgets/indexer_entry_form.dart';
import 'package:sakuramedia/features/settings/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/settings/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

/// 索引器设置的标准保存流程：校验完整草稿 → PATCH → 成功/失败 toast。
Future<bool> saveIndexerDraft({
  required WidgetRef ref,
  required BuildContext context,
  required List<IndexerEntryDto> indexers,
  required String successToast,
  String? failureFallback,
}) async {
  final l10n = AppLocalizations.of(context);
  final duplicateNames = findDuplicateIndexerNames(indexers);
  if (duplicateNames.isNotEmpty) {
    showToast(
      l10n.indexerNameDuplicateWithName(duplicateNames.first),
      tone: AppToastTone.warning,
    );
    return false;
  }

  final availableClientIds =
      ref
          .read(downloadClientsProvider)
          .value
          ?.map((client) => client.id)
          .toSet() ??
      const <int>{};
  for (final item in indexers) {
    if (!isValidIndexerHttpUrl(item.url)) {
      showToast(l10n.indexerUrlMustBeHttp, tone: AppToastTone.warning);
      return false;
    }
    if (!isSupportedIndexerKind(item.kind)) {
      showToast(l10n.indexerUnsupportedKind, tone: AppToastTone.warning);
      return false;
    }
    if (!item.downloadClientIds.every(availableClientIds.contains)) {
      showToast(l10n.indexerDownloadersInvalid, tone: AppToastTone.error);
      return false;
    }
  }

  try {
    await ref
        .read(indexerSettingsProvider.notifier)
        .saveDraft(indexers: indexers);
    if (!context.mounted) return false;
    showToast(successToast, tone: AppToastTone.success);
    return true;
  } catch (error) {
    if (!context.mounted) return false;
    showToast(
      apiErrorMessage(
        error,
        fallback: failureFallback ?? l10n.indexerSaveFailed,
        l10n: l10n,
      ),
      tone: AppToastTone.error,
    );
    return false;
  }
}

Future<IndexerEntryDto?> showIndexerEntryEditor(
  BuildContext context, {
  required bool mobile,
  required List<IndexerEntryDto> existingEntries,
  required List<DownloadClientDto> downloadClients,
  IndexerEntryDto? initialEntry,
}) {
  final dismissController = AppModalDismissController();
  final inset = context.appLayoutTokens.dialogInsetPadding;
  return showAppAdaptiveModal<IndexerEntryDto>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    drawerKey: const Key('mobile-indexer-editor-drawer'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    desktopInsetPadding: EdgeInsets.all(inset),
    mobileHeightFactor: 0.8,
    dismissController: dismissController,
    builder: (_) => _IndexerEntryEditor(
      mobile: mobile,
      existingEntries: existingEntries,
      downloadClients: downloadClients,
      initialEntry: initialEntry,
      dismissController: dismissController,
    ),
  );
}

class _IndexerEntryEditor extends ConsumerStatefulWidget {
  const _IndexerEntryEditor({
    required this.mobile,
    required this.existingEntries,
    required this.downloadClients,
    this.initialEntry,
    this.dismissController,
  });

  final bool mobile;
  final List<IndexerEntryDto> existingEntries;
  final List<DownloadClientDto> downloadClients;
  final IndexerEntryDto? initialEntry;
  final AppModalDismissController? dismissController;

  @override
  ConsumerState<_IndexerEntryEditor> createState() =>
      _IndexerEntryEditorState();
}

class _IndexerEntryEditorState extends ConsumerState<_IndexerEntryEditor>
    with FormSubmitState<_IndexerEntryEditor> {
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _apiKeyController;
  late final FocusNode _nameFocusNode;
  late final FocusNode _urlFocusNode;
  late String _kind;
  late List<int> _selectedClientIds;

  bool get _isEditing => widget.initialEntry != null;

  @override
  bool get usesMobileFormValidation => widget.mobile;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEntry;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _urlController = TextEditingController(text: initial?.url ?? '');
    _apiKeyController = TextEditingController(text: initial?.apiKey ?? '');
    _kind = initial?.kind ?? 'pt';
    _selectedClientIds = List<int>.of(
      initial?.downloadClientIds ?? const <int>[],
    );
    _nameFocusNode = FocusNode();
    _urlFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _apiKeyController.dispose();
    _nameFocusNode.dispose();
    _urlFocusNode.dispose();
    super.dispose();
  }

  IndexerEntryDto _buildEntry() {
    final clientsById = <int, DownloadClientDto>{
      for (final client in widget.downloadClients) client.id: client,
    };
    final apiKey = _apiKeyController.text.trim();
    return IndexerEntryDto(
      id: widget.initialEntry?.id ?? 0,
      name: _nameController.text.trim(),
      url: _urlController.text.trim(),
      kind: _kind,
      apiKey: apiKey.isEmpty ? null : apiKey,
      downloadClients: [
        for (final id in _selectedClientIds)
          if (clientsById[id] case final client?)
            IndexerBoundClientDto(id: client.id, name: client.name),
      ],
    );
  }

  IndexerEntryDto? _validateAndBuildEntry() {
    if (!validateForm()) return null;
    final entry = _buildEntry();
    if (entry.downloadClients.isEmpty) {
      showToast(
        AppLocalizations.of(context).indexerSelectDownloader,
        tone: AppToastTone.warning,
      );
      return null;
    }
    return entry;
  }

  void _submitDesktop() {
    final entry = _validateAndBuildEntry();
    if (entry != null) Navigator.of(context).pop(entry);
  }

  Future<void> _submitMobile() async {
    if (isSubmitting) return;
    final entry = _validateAndBuildEntry();
    if (entry == null) return;
    final l10n = AppLocalizations.of(context);
    final nextEntries = List<IndexerEntryDto>.of(widget.existingEntries);
    final existingIndex = nextEntries.indexWhere(
      (item) => item.id == widget.initialEntry?.id,
    );
    if (existingIndex >= 0) {
      nextEntries[existingIndex] = entry;
    } else {
      nextEntries.add(entry);
    }
    setSubmitting(true);
    final saved = await saveIndexerDraft(
      ref: ref,
      context: context,
      indexers: nextEntries,
      successToast: _isEditing ? l10n.indexerUpdated : l10n.indexerCreated,
      failureFallback: _isEditing
          ? l10n.indexerUpdateFailed
          : l10n.indexerCreateFailed,
    );
    if (!mounted) return;
    if (!saved) {
      setSubmitting(false);
      return;
    }
    Navigator.of(context).pop(entry);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = _isEditing ? l10n.indexerEditTitle : l10n.indexerAdd;
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IndexerEntryFormFields(
          controllers: (
            name: _nameController,
            url: _urlController,
            apiKey: _apiKeyController,
            nameFocusNode: widget.mobile ? _nameFocusNode : null,
            urlFocusNode: widget.mobile ? _urlFocusNode : null,
          ),
          kind: _kind,
          existingEntries: widget.existingEntries,
          editingEntryId: widget.initialEntry?.id,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          onKindChanged: (value) => setState(() => _kind = value),
          onSubmitted: widget.mobile ? _submitMobile : _submitDesktop,
        ),
        SizedBox(height: context.appSpacing.lg),
        IndexerDownloadClientBindingField(
          kind: _kind,
          downloadClients: widget.downloadClients,
          selectedDownloadClientIds: _selectedClientIds,
          enabled: !isSubmitting,
          onDownloadClientsChanged: (value) =>
              setState(() => _selectedClientIds = value),
        ),
      ],
    );

    if (widget.mobile) {
      return AppBottomFormSheet(
        formKey: formKey,
        title: title,
        isSubmitting: isSubmitting,
        dismissController: widget.dismissController,
        onSubmit: _submitMobile,
        body: fields,
      );
    }
    return AppBottomFormSheet.desktop(
      formKey: formKey,
      title: title,
      body: fields,
      dismissController: widget.dismissController,
      onSubmit: widget.downloadClients.isEmpty ? null : _submitDesktop,
    );
  }
}
