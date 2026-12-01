import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/downloads_api.dart';
import 'package:sakuramedia/features/downloads/widgets/manual_download_form_fields.dart';
import 'package:sakuramedia/features/downloads/widgets/manual_download_movie_section.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';

/// 手动提交成功后的返回值；`clientName` 用于页面 toast。
class ManualDownloadResult {
  const ManualDownloadResult({
    required this.response,
    required this.clientName,
  });

  final DownloadRequestResponseDto response;
  final String clientName;
}

/// 从评论等上下文打开手动下载时的预填信息（进入紧凑模式）。
class ManualDownloadPrefill {
  const ManualDownloadPrefill({
    required this.sourceUri,
    this.sourceKind = DownloadSourceKind.magnet,
    required this.movieNumber,
    this.movieTitle,
    this.movieCoverUrl,
  });

  final String sourceUri;
  final DownloadSourceKind sourceKind;
  final String movieNumber;
  final String? movieTitle;
  final String? movieCoverUrl;
}

/// 打开手动添加下载表单：桌面居中弹窗，移动端底部抽屉。
Future<ManualDownloadResult?> showManualDownloadDialog(
  BuildContext hostContext, {
  ManualDownloadPrefill? prefill,
}) {
  return showAppAdaptiveModal<ManualDownloadResult>(
    context: hostContext,
    modalKey: const Key('manual-download-modal'),
    desktopWidth: hostContext.appLayoutTokens.dialogWidthMd,
    mobileHeightFactor: 0.9,
    mobileMaxHeightFactor: prefill == null ? null : 0.72,
    enableDrag: false,
    showDrawerHandle: false,
    showDesktopCloseButton: false,
    builder: (_) =>
        _ManualDownloadDialog(hostContext: hostContext, prefill: prefill),
  );
}

typedef _ResolvedSource = ({
  ManualDownloadSourceMode? mode,
  DownloadSourceKind? kind,
  bool supported,
});

class _ManualDownloadDialog extends ConsumerStatefulWidget {
  const _ManualDownloadDialog({required this.hostContext, this.prefill});

  final BuildContext hostContext;
  final ManualDownloadPrefill? prefill;

  @override
  ConsumerState<_ManualDownloadDialog> createState() =>
      _ManualDownloadDialogState();
}

class _ManualDownloadDialogState extends ConsumerState<_ManualDownloadDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _sourceController = TextEditingController();
  final TextEditingController _movieNumberController = TextEditingController();
  final TextEditingController _displayNameController = TextEditingController();
  late final ManualDownloadMovieResolver _movieResolver;

  ManualDownloadSourceMode _sourceMode = ManualDownloadSourceMode.link;
  ManualDownloadMediaKind _mediaKind = ManualDownloadMediaKind.jav;
  int? _clientId;
  int? _collectionId;
  PickedFileWithBytes? _torrentFile;
  String? _fileError;
  String? _submitError;
  bool _deleteSourceAfterImport = false;
  bool _isSubmitting = false;
  bool _hasAttemptedSubmit = false;

  bool get _isCompact => widget.prefill != null;
  bool get _isMobile => AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
  DownloadSourceLink? get _detectedLink =>
      parseDetectedDownloadSourceLink(_sourceController.text);

  @override
  void initState() {
    super.initState();
    final prefill = widget.prefill;
    if (prefill != null) {
      _sourceController.text = prefill.sourceUri;
      _movieNumberController.text = prefill.movieNumber;
      _sourceMode = prefill.sourceKind == DownloadSourceKind.torrent
          ? ManualDownloadSourceMode.torrent
          : ManualDownloadSourceMode.link;
      final coverUrl = prefill.movieCoverUrl?.trim() ?? '';
      _movieResolver = ManualDownloadMovieResolver(
        initial: ManualDownloadMovieResolved(
          rawInput: prefill.movieNumber,
          movie: ManualDownloadMovieSummary(
            movieNumber: prefill.movieNumber,
            title: prefill.movieTitle?.trim() ?? '',
            coverUrl: coverUrl.isEmpty ? null : coverUrl,
          ),
          source: ManualDownloadMovieSource.currentMovie,
        ),
      );
    } else {
      _movieResolver = ManualDownloadMovieResolver();
    }
    _movieResolver.addListener(_onMovieResolutionChanged);
  }

  @override
  void dispose() {
    _movieResolver
      ..removeListener(_onMovieResolutionChanged)
      ..dispose();
    _sourceController.dispose();
    _movieNumberController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  void _onMovieResolutionChanged() {
    if (!mounted) return;
    setState(() {});
    if (_hasAttemptedSubmit && !_movieResolver.isResolving) {
      _formKey.currentState?.validate();
    }
  }

  DownloadClientDto? _selectedClient(List<DownloadClientDto> clients) {
    if (clients.isEmpty) return null;
    final matched = clients.where((c) => c.id == _clientId).firstOrNull;
    if (matched != null) return matched;
    if (_isCompact) {
      final preferredKind = _detectedLink?.kind ?? widget.prefill?.sourceKind;
      if (preferredKind != null) {
        final compatible = clients
            .where((c) => _supports(c, preferredKind))
            .firstOrNull;
        if (compatible != null) return compatible;
      }
    }
    return clients.first;
  }

  bool _supports(DownloadClientDto? client, DownloadSourceKind kind) =>
      client?.supportedSourceKinds.contains(kind.apiValue) ?? false;

  Set<ManualDownloadSourceMode> _availableModes(DownloadClientDto? client) =>
      <ManualDownloadSourceMode>{
        if (_supports(client, DownloadSourceKind.magnet) ||
            _supports(client, DownloadSourceKind.ed2k) ||
            _supports(client, DownloadSourceKind.http))
          ManualDownloadSourceMode.link,
        if (_supports(client, DownloadSourceKind.torrent))
          ManualDownloadSourceMode.torrent,
      };

  _ResolvedSource _resolveSource(DownloadClientDto? client) {
    final available = _availableModes(client);
    final mode = _isCompact
        ? _sourceMode
        : (available.contains(_sourceMode)
              ? _sourceMode
              : available.firstOrNull);
    final kind = switch (mode) {
      null => null,
      ManualDownloadSourceMode.torrent => DownloadSourceKind.torrent,
      ManualDownloadSourceMode.link =>
        _detectedLink?.kind ?? (_isCompact ? widget.prefill?.sourceKind : null),
    };
    final supported =
        client != null &&
        mode != null &&
        (kind == null || _supports(client, kind));
    return (mode: mode, kind: kind, supported: supported);
  }

  String? _validateLink(String? value) {
    final l10n = AppLocalizations.of(context);
    final text = value?.trim() ?? '';
    if (text.isEmpty) return l10n.downloadSourceRequired;
    if (text.contains('\n') || text.contains('\r')) {
      return l10n.downloadSourceSingleOnly;
    }
    return parseDetectedDownloadSourceLink(text) != null
        ? null
        : l10n.downloadLinkInvalid;
  }

  void _onClientChanged(int? clientId, List<DownloadClientDto> clients) {
    final client = clients.where((item) => item.id == clientId).firstOrNull;
    final available = _availableModes(client);
    setState(() {
      _clientId = clientId;
      if (!_isCompact &&
          !available.contains(_sourceMode) &&
          available.isNotEmpty) {
        _sourceMode = available.first;
      }
      _submitError = null;
      _fileError = null;
    });
  }

  Future<void> _resolveMovieNumber() {
    if (_isSubmitting) return Future<void>.value();
    return _movieResolver.resolve(
      rawInput: _movieNumberController.text,
      moviesApi: ref.read(moviesApiProvider),
      l10n: AppLocalizations.of(context),
    );
  }

  Future<void> _pickTorrentFile() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await pickFileWithBytes(
        type: _isMobile ? FileType.any : FileType.custom,
        allowedExtensions: _isMobile ? null : const <String>['torrent'],
        maxBytes: DownloadsApi.maxManualTorrentBytes,
        tooLargeMessage: l10n.downloadTorrentTooLarge,
        l10n: l10n,
        unreadableMessage: l10n.downloadTorrentUnreadable,
        pickerUnavailableMessage: l10n.downloadTorrentPickerUnavailable,
        openFailureMessage: l10n.downloadTorrentPickerOpenFailed,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _torrentFile = picked;
        _fileError = null;
      });
    } on FilePickerWithBytesException catch (error) {
      if (mounted) setState(() => _fileError = error.message);
    }
  }

  Future<void> _pickCollection() async {
    final result = await showPickVideoCollectionSingleDialog(
      context,
      selectedCollectionId: _collectionId,
    );
    if (result != null && mounted) {
      setState(() => _collectionId = result.collectionId);
    }
  }

  Future<void> _createCollection() async {
    final created = await showVideoCollectionDialog(
      context,
      presentation: _isMobile
          ? CollectionEditorPresentation.bottomFormSheet
          : CollectionEditorPresentation.dialog,
    );
    if (created == null || !mounted) return;
    setState(() => _collectionId = created.id);
    await ref.read(videoCollectionsOverviewProvider.notifier).refresh();
  }

  void _goConfigureClients() {
    final mobile = _isMobile;
    if (!mobile) {
      ref
          .read(configurationTabRequestProvider.notifier)
          .request('configuration-tab-downloads');
    }
    Navigator.of(context).pop();
    if (!widget.hostContext.mounted) return;
    if (mobile) {
      widget.hostContext.push(mobileSettingsDownloadersPath);
    } else {
      widget.hostContext.go(desktopConfigurationPath);
    }
  }

  Future<DownloadRequestResponseDto> _sendManualRequest(
    DownloadClientDto client,
    ManualDownloadSourceMode mode,
  ) {
    final api = ref.read(downloadsApiProvider);
    final movieNumber = _mediaKind == ManualDownloadMediaKind.jav
        ? _movieResolver.resolvedMovieNumber
        : null;
    final collectionId = _mediaKind == ManualDownloadMediaKind.video
        ? _collectionId
        : null;
    final displayName = _displayNameController.text.trim();
    return mode == ManualDownloadSourceMode.link
        ? api.createManualDownloadRequest(
            clientId: client.id,
            mediaKind: _mediaKind,
            sourceUri: _sourceController.text.trim(),
            sourceKind: _detectedLink!.kind.apiValue,
            movieNumber: movieNumber,
            collectionId: collectionId,
            displayName: displayName,
            deleteSourceAfterImport: _deleteSourceAfterImport,
          )
        : api.createManualTorrentDownloadRequest(
            clientId: client.id,
            mediaKind: _mediaKind,
            torrentBytes: _torrentFile!.bytes,
            fileName: _torrentFile!.fileName,
            movieNumber: movieNumber,
            collectionId: collectionId,
            displayName: displayName,
            deleteSourceAfterImport: _deleteSourceAfterImport,
          );
  }

  Future<void> _submit() async {
    if (_isSubmitting || _movieResolver.isResolving) return;
    final clients =
        ref.read(downloadClientsProvider).value ?? const <DownloadClientDto>[];
    final client = _selectedClient(clients);
    if (client == null) return;
    final l10n = AppLocalizations.of(context);
    final source = _resolveSource(client);
    if (!source.supported) {
      setState(() => _submitError = l10n.downloadSourceUnsupported);
      return;
    }

    _hasAttemptedSubmit = true;
    final formValid = _formKey.currentState?.validate() ?? false;
    if (source.mode == ManualDownloadSourceMode.torrent &&
        _torrentFile == null) {
      setState(() => _fileError = l10n.downloadTorrentFileRequired);
      return;
    }
    if (!formValid) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
      _fileError = null;
    });
    try {
      final response = await _sendManualRequest(client, source.mode!);
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(ManualDownloadResult(response: response, clientName: client.name));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError = apiErrorMessage(
          error,
          fallback: l10n.downloadCreateTaskFailed,
          l10n: l10n,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final clientsAsync = ref.watch(downloadClientsProvider);
    final selectedClient = _selectedClient(
      clientsAsync.value ?? const <DownloadClientDto>[],
    );
    final l10n = AppLocalizations.of(context);
    final source = _resolveSource(selectedClient);
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final canSubmit =
        !_isSubmitting && !_movieResolver.isResolving && source.supported;

    return PopScope(
      canPop: !_isSubmitting,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ManualDownloadDialogHeader(
              compact: _isCompact,
              isSubmitting: _isSubmitting,
              onClose: () => Navigator.of(context).pop(),
            ),
            SizedBox(height: spacing.lg),
            Flexible(
              child: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ..._buildFormChildren(
                        clientsAsync,
                        selectedClient,
                        source,
                      ),
                      if (_submitError != null)
                        Padding(
                          padding: EdgeInsets.only(top: spacing.md),
                          child: AppInlineErrorBanner(
                            key: const Key('manual-download-submit-error'),
                            message: _submitError!,
                            tone: AppInlineErrorTone.error,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: spacing.lg),
            AppModalActionRow(
              submitLabel: l10n.downloadSubmit,
              showCancel: false,
              equalWidth: isDrawer,
              onSubmit: _submit,
              isSubmitting: _isSubmitting,
              submitDisabled: !canSubmit,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFormChildren(
    AsyncValue<List<DownloadClientDto>> clientsAsync,
    DownloadClientDto? selectedClient,
    _ResolvedSource source,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final clientField = ManualDownloadClientField(
      clientsAsync: clientsAsync,
      selectedClient: selectedClient,
      isSubmitting: _isSubmitting,
      onClientChanged: _onClientChanged,
      onConfigureClients: _goConfigureClients,
      showLabel: !_isCompact,
    );

    if (_isCompact) {
      return <Widget>[
        clientField,
        SizedBox(height: spacing.md),
        if (selectedClient != null && !source.supported)
          _unsupportedBanner(
            const Key('manual-download-source-selected-unsupported'),
          )
        else if (selectedClient != null)
          _buildSourceInput(source, compact: true),
        ManualDownloadMovieResolutionView(
          resolution: _movieResolver.resolution,
        ),
      ];
    }

    final availableModes = _availableModes(selectedClient);
    return <Widget>[
      Text(l10n.downloadSectionSettings, style: context.appText.captionMid),
      SizedBox(height: spacing.sm),
      clientField,
      SizedBox(height: spacing.xl),
      if (selectedClient != null) ...[
        Row(
          children: [
            Text(l10n.downloadSectionSource, style: context.appText.captionMid),
            if (availableModes.length > 1) ...[
              const Spacer(),
              ManualDownloadSourceModeControl(
                available: availableModes,
                selected: source.mode!,
                enabled: !_isSubmitting,
                onChanged: (value) {
                  if (value == _sourceMode) return;
                  setState(() {
                    _sourceMode = value;
                    _submitError = null;
                    _fileError = null;
                  });
                  if (_hasAttemptedSubmit) _formKey.currentState?.validate();
                },
              ),
            ],
          ],
        ),
        SizedBox(height: spacing.sm),
        if (source.mode == null)
          _unsupportedBanner(const Key('manual-download-source-unsupported'))
        else ...[
          _buildSourceInput(source),
          if (!source.supported)
            Padding(
              padding: EdgeInsets.only(top: spacing.sm),
              child: _unsupportedBanner(
                const Key('manual-download-source-selected-unsupported'),
              ),
            ),
        ],
        SizedBox(height: spacing.md),
      ],
      ManualDownloadMediaKindSelector(
        selected: _mediaKind,
        enabled: !_isSubmitting,
        onChanged: (kind) {
          if (kind == _mediaKind) return;
          _movieResolver.reset();
          setState(() => _mediaKind = kind);
        },
      ),
      SizedBox(height: spacing.md),
      if (_mediaKind == ManualDownloadMediaKind.jav)
        ManualDownloadMovieNumberField(
          controller: _movieNumberController,
          resolver: _movieResolver,
          enabled: !_isSubmitting,
          onQuery: _resolveMovieNumber,
        )
      else
        ManualDownloadVideoCollectionField(
          collectionId: _collectionId,
          onTap: _pickCollection,
          onCreate: _createCollection,
          enabled: !_isSubmitting,
        ),
      SizedBox(height: spacing.md),
      AppTextField(
        controller: _displayNameController,
        label: l10n.downloadDisplayNameLabel,
        helperText: l10n.downloadDisplayNameHelper,
        enabled: !_isSubmitting,
      ),
      SizedBox(height: spacing.md),
      ManualDownloadDeleteSourceRow(
        value: _deleteSourceAfterImport,
        enabled: !_isSubmitting,
        onChanged: (value) => setState(() => _deleteSourceAfterImport = value),
      ),
    ];
  }

  Widget _buildSourceInput(_ResolvedSource source, {bool compact = false}) {
    if (source.mode == ManualDownloadSourceMode.torrent) {
      return ManualDownloadTorrentField(
        file: _torrentFile,
        fileError: _fileError,
        enabled: !_isSubmitting,
        onPick: _pickTorrentFile,
      );
    }
    return ManualDownloadLinkField(
      controller: _sourceController,
      detectedLink: _detectedLink,
      enabled: !_isSubmitting,
      onChanged: _onLinkChanged,
      validator: _validateLink,
      compact: compact,
    );
  }

  void _onLinkChanged(String _) {
    setState(() => _submitError = null);
    if (_hasAttemptedSubmit) _formKey.currentState?.validate();
  }

  Widget _unsupportedBanner(Key key) => AppInlineErrorBanner(
    key: key,
    message: AppLocalizations.of(context).downloadSourceUnsupported,
    tone: AppInlineErrorTone.error,
  );
}
