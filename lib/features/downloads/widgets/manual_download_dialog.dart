import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/configuration/data/dto/download_client_dto.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/configuration_tab_request_provider.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/downloads_api.dart';
import 'package:sakuramedia/features/downloads/widgets/manual_download_form_fields.dart';
import 'package:sakuramedia/features/downloads/widgets/manual_download_movie_section.dart';
import 'package:sakuramedia/features/shared/presentation/file_picker_with_bytes.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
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

enum _SourceMode { link, torrent }

typedef _ResolvedSource = ({
  _SourceMode? mode,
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

  _SourceMode _sourceMode = _SourceMode.link;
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
          ? _SourceMode.torrent
          : _SourceMode.link;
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
    for (final client in clients) {
      if (client.id == _clientId) return client;
    }
    if (_isCompact) {
      final preferredKind = _detectedLink?.kind ?? widget.prefill?.sourceKind;
      if (preferredKind != null) {
        for (final client in clients) {
          if (client.supportedSourceKinds.contains(preferredKind.apiValue)) {
            return client;
          }
        }
      }
    }
    return clients.first;
  }

  bool _supports(DownloadClientDto? client, DownloadSourceKind kind) =>
      client?.supportedSourceKinds.contains(kind.apiValue) ?? false;

  Set<_SourceMode> _availableModes(DownloadClientDto? client) => <_SourceMode>{
    if (_supports(client, DownloadSourceKind.magnet) ||
        _supports(client, DownloadSourceKind.ed2k) ||
        _supports(client, DownloadSourceKind.http))
      _SourceMode.link,
    if (_supports(client, DownloadSourceKind.torrent)) _SourceMode.torrent,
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
      _SourceMode.torrent => DownloadSourceKind.torrent,
      _SourceMode.link =>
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
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await pickFileWithBytes(
        type: isMobile ? FileType.any : FileType.custom,
        allowedExtensions: isMobile ? null : const <String>['torrent'],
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
      presentation: AppPlatformScope.maybeOf(context) == AppPlatform.mobile
          ? CollectionEditorPresentation.bottomFormSheet
          : CollectionEditorPresentation.dialog,
    );
    if (created == null || !mounted) return;
    setState(() => _collectionId = created.id);
    await ref.read(videoCollectionsOverviewProvider.notifier).refresh();
  }

  void _goConfigureClients() {
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    if (!isMobile) {
      ref
          .read(configurationTabRequestProvider.notifier)
          .request('configuration-tab-downloads');
    }
    Navigator.of(context).pop();
    if (!widget.hostContext.mounted) return;
    if (isMobile) {
      MobileRoutes.settingsDownloaders().push(widget.hostContext);
    } else {
      DesktopRoutes.configuration().go(widget.hostContext);
    }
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
    if (source.mode == _SourceMode.torrent && _torrentFile == null) {
      setState(() => _fileError = l10n.downloadTorrentFileRequired);
      return;
    }
    if (!formValid) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
      _fileError = null;
    });

    final movieNumber = _mediaKind == ManualDownloadMediaKind.jav
        ? _movieResolver.resolvedMovieNumber
        : null;
    final collectionId = _mediaKind == ManualDownloadMediaKind.video
        ? _collectionId
        : null;
    final displayName = _displayNameController.text.trim();

    try {
      final api = ref.read(downloadsApiProvider);
      final response = source.mode == _SourceMode.link
          ? await api.createManualDownloadRequest(
              clientId: client.id,
              mediaKind: _mediaKind,
              sourceUri: _sourceController.text.trim(),
              sourceKind: _detectedLink!.kind.apiValue,
              movieNumber: movieNumber,
              collectionId: collectionId,
              displayName: displayName,
              deleteSourceAfterImport: _deleteSourceAfterImport,
            )
          : await api.createManualTorrentDownloadRequest(
              clientId: client.id,
              mediaKind: _mediaKind,
              torrentBytes: _torrentFile!.bytes,
              fileName: _torrentFile!.fileName,
              movieNumber: movieNumber,
              collectionId: collectionId,
              displayName: displayName,
              deleteSourceAfterImport: _deleteSourceAfterImport,
            );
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isCompact
                            ? l10n.downloadLinkDialogTitle
                            : l10n.downloadManualAddTitle,
                        style: context.appText.subtitle,
                      ),
                      if (_isCompact) ...[
                        SizedBox(height: spacing.xs),
                        Text(
                          l10n.downloadSourcePrefilledDescription,
                          style: context.appText.caption,
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(width: spacing.sm),
                AppIconButton(
                  key: const Key('manual-download-close-button'),
                  tooltip: l10n.downloadClose,
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            SizedBox(height: spacing.lg),
            Flexible(
              child: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...(_isCompact
                          ? _buildCompactFormChildren(
                              clientsAsync,
                              selectedClient,
                              source,
                            )
                          : _buildFullFormChildren(
                              clientsAsync,
                              selectedClient,
                              source,
                            )),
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
              submitKey: const Key('manual-download-submit-button'),
              submitLabel: l10n.downloadSubmit,
              showCancel: false,
              equalWidth: isDrawer,
              onSubmit: () => unawaited(_submit()),
              isSubmitting: _isSubmitting,
              submitDisabled: !canSubmit,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFullFormChildren(
    AsyncValue<List<DownloadClientDto>> clientsAsync,
    DownloadClientDto? selectedClient,
    _ResolvedSource source,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final availableModes = _availableModes(selectedClient);
    final canQueryMovie =
        !_isSubmitting &&
        !_movieResolver.isResolving &&
        _movieNumberController.text.trim().isNotEmpty;

    return <Widget>[
      Text(l10n.downloadSectionSettings, style: context.appText.captionMid),
      SizedBox(height: spacing.sm),
      ManualDownloadClientField(
        clientsAsync: clientsAsync,
        selectedClient: selectedClient,
        isSubmitting: _isSubmitting,
        onClientChanged: _onClientChanged,
        onConfigureClients: _goConfigureClients,
      ),
      SizedBox(height: spacing.xl),
      if (selectedClient != null) ...[
        Row(
          children: [
            Text(l10n.downloadSectionSource, style: context.appText.captionMid),
            if (availableModes.length > 1) ...[
              const Spacer(),
              _buildSourceModeControl(availableModes, source.mode!),
            ],
          ],
        ),
        SizedBox(height: spacing.sm),
        if (source.mode == null)
          _unsupportedBanner(const Key('manual-download-source-unsupported'))
        else ...[
          if (source.mode == _SourceMode.torrent)
            ManualDownloadTorrentField(
              file: _torrentFile,
              fileError: _fileError,
              enabled: !_isSubmitting,
              onPick: () => unawaited(_pickTorrentFile()),
            )
          else
            ManualDownloadLinkField(
              controller: _sourceController,
              detectedLink: _detectedLink,
              enabled: !_isSubmitting,
              onChanged: _onLinkChanged,
              validator: _validateLink,
            ),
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
      Row(
        children: [
          for (final (kind, label) in <(ManualDownloadMediaKind, String)>[
            (ManualDownloadMediaKind.jav, l10n.downloadMediaKindJav),
            (ManualDownloadMediaKind.video, 'PornBox'),
          ]) ...[
            if (kind == ManualDownloadMediaKind.video)
              SizedBox(width: spacing.sm),
            Expanded(
              child: AppButton(
                key: Key('manual-download-kind-${kind.apiValue}'),
                label: label,
                size: AppButtonSize.small,
                variant: AppButtonVariant.secondary,
                isSelected: _mediaKind == kind,
                onPressed: _isSubmitting
                    ? null
                    : () {
                        if (kind == _mediaKind) return;
                        _movieResolver.reset();
                        setState(() => _mediaKind = kind);
                      },
              ),
            ),
          ],
        ],
      ),
      SizedBox(height: spacing.md),
      if (_mediaKind == ManualDownloadMediaKind.jav) ...[
        AppTextField(
          fieldKey: const Key('manual-download-movie-number-field'),
          controller: _movieNumberController,
          label: l10n.downloadMovieNumberLabel,
          hintText: l10n.downloadMovieNumberHint,
          helperText: l10n.downloadMovieNumberHelper,
          enabled: !_isSubmitting,
          textInputAction: TextInputAction.search,
          onFieldSubmitted: (_) => unawaited(_resolveMovieNumber()),
          onChanged: _movieResolver.onInputChanged,
          validator: (value) => _movieResolver.validate(value, l10n),
          tightSuffix: true,
          suffix: Padding(
            padding: EdgeInsetsDirectional.only(
              start: spacing.xs,
              end: spacing.sm,
            ),
            child: AppTextButton(
              key: const Key('manual-download-movie-number-query-button'),
              label: _movieResolver.isResolving
                  ? l10n.downloadQuerying
                  : l10n.downloadQuery,
              icon: const Icon(Icons.search_rounded),
              size: AppTextButtonSize.small,
              emphasis: AppTextButtonEmphasis.accent,
              isLoading: _movieResolver.isResolving,
              onPressed: canQueryMovie
                  ? () => unawaited(_resolveMovieNumber())
                  : null,
            ),
          ),
        ),
        ManualDownloadMovieResolutionView(
          resolution: _movieResolver.resolution,
        ),
      ] else
        ManualDownloadVideoCollectionField(
          collectionId: _collectionId,
          onTap: () => unawaited(_pickCollection()),
          onCreate: () => unawaited(_createCollection()),
          enabled: !_isSubmitting,
        ),
      SizedBox(height: spacing.md),
      AppTextField(
        fieldKey: const Key('manual-download-display-name-field'),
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

  List<Widget> _buildCompactFormChildren(
    AsyncValue<List<DownloadClientDto>> clientsAsync,
    DownloadClientDto? selectedClient,
    _ResolvedSource source,
  ) {
    return <Widget>[
      ManualDownloadClientField(
        clientsAsync: clientsAsync,
        selectedClient: selectedClient,
        isSubmitting: _isSubmitting,
        onClientChanged: _onClientChanged,
        onConfigureClients: _goConfigureClients,
        showLabel: false,
      ),
      SizedBox(height: context.appSpacing.md),
      if (selectedClient != null && !source.supported)
        _unsupportedBanner(
          const Key('manual-download-source-selected-unsupported'),
        )
      else if (selectedClient != null && source.mode == _SourceMode.torrent)
        ManualDownloadTorrentField(
          file: _torrentFile,
          fileError: _fileError,
          enabled: !_isSubmitting,
          onPick: () => unawaited(_pickTorrentFile()),
        )
      else if (selectedClient != null)
        ManualDownloadLinkField(
          controller: _sourceController,
          detectedLink: _detectedLink,
          enabled: !_isSubmitting,
          onChanged: _onLinkChanged,
          validator: _validateLink,
          compact: true,
        ),
      ManualDownloadMovieResolutionView(resolution: _movieResolver.resolution),
    ];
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

  Widget _buildSourceModeControl(
    Set<_SourceMode> available,
    _SourceMode selected,
  ) {
    final l10n = AppLocalizations.of(context);
    return IgnorePointer(
      ignoring: _isSubmitting,
      child: Opacity(
        opacity: _isSubmitting ? 0.5 : 1,
        child: AppSegmentedControl<_SourceMode>(
          key: const Key('manual-download-source-mode'),
          items: [
            for (final mode in _SourceMode.values)
              if (available.contains(mode))
                AppSegmentedItem<_SourceMode>(
                  key: Key('manual-download-source-mode-${mode.name}'),
                  value: mode,
                  label: mode == _SourceMode.link
                      ? l10n.downloadLinkModeLabel
                      : l10n.downloadTorrentLabel,
                ),
          ],
          selected: selected,
          size: AppSegmentedSize.compact,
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
      ),
    );
  }
}
