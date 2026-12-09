import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/clipboard_copy.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 完整资源链接查看弹窗，支持复制重投链接与原始链接。
Future<void> showDownloadResourceLinkDialog(
  BuildContext context, {
  required DownloadResourceItemDto resource,
}) {
  return showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('download-resource-link-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (modalContext) => _DownloadResourceLinkBody(resource: resource),
  );
}

class _DownloadResourceLinkBody extends StatelessWidget {
  const _DownloadResourceLinkBody({required this.resource});

  final DownloadResourceItemDto resource;

  Future<void> _copy(BuildContext context, String uri) async {
    final l10n = AppLocalizations.of(context);
    final copied = await copyTextToClipboard(uri);
    if (!context.mounted) return;
    showToast(
      copied
          ? l10n.downloadResourceLinkCopied
          : l10n.downloadResourceLinkCopyFailed,
      tone: copied ? AppToastTone.success : AppToastTone.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final showOriginal =
        resource.sourceUri.trim().isNotEmpty &&
        resource.sourceUri.trim() != resource.redownloadUri.trim();

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.downloadResourceLinkDialogTitle,
            style: context.appText.title,
          ),
          SizedBox(height: spacing.xs),
          Text(
            resource.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionMuted,
          ),
          SizedBox(height: spacing.md),
          Text(
            l10n.downloadResourceRedownloadUriLabel,
            style: context.appText.captionMid,
          ),
          SizedBox(height: spacing.xs),
          Container(
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceMuted,
              borderRadius: context.appRadius.smBorder,
              border: Border.all(color: colors.borderSubtle),
            ),
            child: SelectableText(
              resource.redownloadUri,
              style: context.appText.caption,
            ),
          ),
          if (showOriginal) ...[
            SizedBox(height: spacing.md),
            Text(
              l10n.downloadResourceOriginalUriLabel,
              style: context.appText.captionMid,
            ),
            SizedBox(height: spacing.xs),
            Container(
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: context.appRadius.smBorder,
                border: Border.all(color: colors.borderSubtle),
              ),
              child: SelectableText(
                resource.sourceUri,
                style: context.appText.captionMuted,
              ),
            ),
          ],
          SizedBox(height: spacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: l10n.commonClose,
                variant: AppButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
              SizedBox(width: spacing.sm),
              AppButton(
                label: l10n.downloadResourceCopyLink,
                icon: const Icon(Icons.copy_rounded),
                onPressed: () => _copy(context, resource.redownloadUri),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 单条资源重新提交下载结果。
class RedownloadResourceDialogResult {
  const RedownloadResourceDialogResult({
    required this.clientName,
    required this.response,
  });

  final String clientName;
  final DownloadRequestResponseDto response;
}

/// 打开单条资源重投选择下载器弹窗。
Future<RedownloadResourceDialogResult?> showRedownloadResourceDialog(
  BuildContext context, {
  required DownloadResourceItemDto resource,
  required List<DownloadResourceClientTarget> clients,
}) {
  return showAppAdaptiveModal<RedownloadResourceDialogResult>(
    context: context,
    modalKey: const Key('download-resource-redownload-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) =>
        _RedownloadResourceModalBody(resource: resource, clients: clients),
  );
}

class _RedownloadResourceModalBody extends ConsumerStatefulWidget {
  const _RedownloadResourceModalBody({
    required this.resource,
    required this.clients,
  });

  final DownloadResourceItemDto resource;
  final List<DownloadResourceClientTarget> clients;

  @override
  ConsumerState<_RedownloadResourceModalBody> createState() =>
      _RedownloadResourceModalBodyState();
}

class _RedownloadResourceModalBodyState
    extends ConsumerState<_RedownloadResourceModalBody> {
  int? _selectedClientId;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedClientId = _initialClientId(widget.clients);
  }

  int? _initialClientId(List<DownloadResourceClientTarget> clients) {
    final requiredKind = widget.resource.redownloadSourceKind;
    for (final client in clients) {
      if (client.id == widget.resource.latestClientId &&
          client.supportsSourceKind(requiredKind)) {
        return client.id;
      }
    }
    for (final client in clients) {
      if (client.supportsSourceKind(requiredKind)) {
        return client.id;
      }
    }
    return null;
  }

  DownloadResourceClientTarget? _findClient(
    List<DownloadResourceClientTarget> clients,
    int? id,
  ) {
    if (id == null) return null;
    for (final client in clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  Future<void> _submit(DownloadResourceClientTarget? selected) async {
    if (selected == null || _submitting) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      final response = await ref
          .read(downloadResourceLibraryProvider.notifier)
          .redownloadSingle(
            recordId: widget.resource.recordId,
            clientId: selected.id,
          );
      if (!mounted) return;
      Navigator.of(context).pop(
        RedownloadResourceDialogResult(
          clientName: selected.name,
          response: response,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _submitting = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.downloadResourceRedownloadFailed,
          l10n: l10n,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final liveClients = ref.watch(
      downloadResourceLibraryProvider.select((v) => v.value?.clients),
    );
    final clients = liveClients != null && liveClients.isNotEmpty
        ? liveClients
        : widget.clients;
    final requiredKind = widget.resource.redownloadSourceKind;
    final protocolLabel = widget.resource.protocol.label(l10n);
    final effectiveSelectedId = _selectedClientId ?? _initialClientId(clients);
    final selected = _findClient(clients, effectiveSelectedId);
    final isReusingOldClient =
        selected != null && widget.resource.clientIds.contains(selected.id);

    return SingleChildScrollView(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.downloadResourceRedownloadDialogTitle,
            style: context.appText.title,
          ),
          SizedBox(height: spacing.xs),
          Text(
            widget.resource.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appText.captionMuted,
          ),
          SizedBox(height: spacing.md),
          Text(
            l10n.downloadResourceSelectClientLabel,
            style: context.appText.captionMid,
          ),
          SizedBox(height: spacing.sm),
          if (clients.isEmpty)
            AppNoticeCard(
              leadingIcon: Icons.info_outline_rounded,
              description: l10n.downloadResourceNoClientsAvailable,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: spacing.sm,
              children: [
                for (final client in clients)
                  _ClientOptionTile(
                    client: client,
                    selected: effectiveSelectedId == client.id,
                    enabled:
                        !_submitting && client.supportsSourceKind(requiredKind),
                    unsupportedLabel: client.supportsSourceKind(requiredKind)
                        ? null
                        : l10n.downloadResourceClientUnsupportedProtocol(
                            protocolLabel,
                          ),
                    onTap: () => setState(() {
                      _selectedClientId = client.id;
                      _errorMessage = null;
                    }),
                  ),
              ],
            ),
          if (isReusingOldClient) ...[
            SizedBox(height: spacing.md),
            AppNoticeCard(
              leadingIcon: Icons.info_outline_rounded,
              description: l10n.downloadResourceReuseOldClientHint,
            ),
          ],
          if (_errorMessage != null) ...[
            SizedBox(height: spacing.md),
            AppNoticeCard(
              leadingIcon: Icons.error_outline_rounded,
              description: _errorMessage!,
            ),
          ],
          SizedBox(height: spacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: l10n.commonCancel,
                variant: AppButtonVariant.ghost,
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
              SizedBox(width: spacing.sm),
              AppButton(
                label: l10n.downloadResourceRedownloadSubmit,
                icon: const Icon(Icons.download_rounded),
                isLoading: _submitting,
                onPressed: selected == null || _submitting
                    ? null
                    : () => _submit(selected),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 打开批量重投配置弹窗（选下载器 + 填间隔秒数 + 跳过已有有效媒体 + 预检摘要）。
Future<DownloadResourceBatchRedownloadResultDto?>
showBatchRedownloadResourcesDialog(
  BuildContext context, {
  required List<DownloadResourceItemDto> resources,
  required List<DownloadResourceClientTarget> clients,
}) {
  return showAppAdaptiveModal<DownloadResourceBatchRedownloadResultDto>(
    context: context,
    modalKey: const Key('download-resource-batch-redownload-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) =>
        _BatchRedownloadModalBody(resources: resources, clients: clients),
  );
}

class _BatchRedownloadModalBody extends ConsumerStatefulWidget {
  const _BatchRedownloadModalBody({
    required this.resources,
    required this.clients,
  });

  final List<DownloadResourceItemDto> resources;
  final List<DownloadResourceClientTarget> clients;

  @override
  ConsumerState<_BatchRedownloadModalBody> createState() =>
      _BatchRedownloadModalBodyState();
}

class _BatchRedownloadModalBodyState
    extends ConsumerState<_BatchRedownloadModalBody> {
  static const int _defaultIntervalSeconds = 5;

  late final TextEditingController _intervalController;
  int? _selectedClientId;
  bool _skipExistingMedia = true;
  bool _submitting = false;
  String? _intervalError;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _intervalController = TextEditingController(
      text: '$_defaultIntervalSeconds',
    );
    _selectedClientId = _initialClientId(widget.clients);
  }

  @override
  void dispose() {
    _intervalController.dispose();
    super.dispose();
  }

  int? _initialClientId(List<DownloadResourceClientTarget> clients) {
    if (clients.isEmpty) return null;
    // 默认选支持最多选中项的下载器。
    DownloadResourceClientTarget? best;
    var bestCount = -1;
    for (final client in clients) {
      final supported = widget.resources
          .where(
            (item) =>
                !item.isBlacklisted &&
                client.supportsSourceKind(item.redownloadSourceKind),
          )
          .length;
      if (supported > bestCount) {
        bestCount = supported;
        best = client;
      }
    }
    return best?.id ?? clients.first.id;
  }

  DownloadResourceClientTarget? _findClient(
    List<DownloadResourceClientTarget> clients,
    int? id,
  ) {
    if (id == null) return null;
    for (final client in clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  int? _parseInterval() {
    final raw = _intervalController.text.trim();
    final value = int.tryParse(raw);
    if (value == null || value < 0 || value > 300) {
      return null;
    }
    return value;
  }

  ({int submittable, int unsupported, int existing, int blacklisted})
  _previewCounts(DownloadResourceClientTarget? client) {
    var submittable = 0;
    var unsupported = 0;
    var existing = 0;
    var blacklisted = 0;
    for (final item in widget.resources) {
      if (item.isBlacklisted) {
        blacklisted++;
      } else if (client != null &&
          !client.supportsSourceKind(item.redownloadSourceKind)) {
        unsupported++;
      } else if (_skipExistingMedia &&
          item.availability == DownloadResourceAvailability.available) {
        existing++;
      } else {
        submittable++;
      }
    }
    return (
      submittable: submittable,
      unsupported: unsupported,
      existing: existing,
      blacklisted: blacklisted,
    );
  }

  Future<void> _submit(DownloadResourceClientTarget? selected) async {
    final l10n = AppLocalizations.of(context);
    if (selected == null || _submitting) return;
    final interval = _parseInterval();
    if (interval == null) {
      setState(
        () => _intervalError = l10n.downloadResourceSubmitIntervalInvalid,
      );
      return;
    }
    setState(() {
      _submitting = true;
      _intervalError = null;
      _errorMessage = null;
    });
    try {
      final result = await ref
          .read(downloadResourceLibraryProvider.notifier)
          .redownloadBatch(
            recordIds: [for (final item in widget.resources) item.recordId],
            clientId: selected.id,
            submitIntervalSeconds: interval,
            skipExistingMedia: _skipExistingMedia,
          );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.downloadResourceBatchSubmitFailed,
          l10n: l10n,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final liveClients = ref.watch(
      downloadResourceLibraryProvider.select((v) => v.value?.clients),
    );
    final clients = liveClients != null && liveClients.isNotEmpty
        ? liveClients
        : widget.clients;
    final effectiveSelectedId = _selectedClientId ?? _initialClientId(clients);
    final selected = _findClient(clients, effectiveSelectedId);
    final counts = _previewCounts(selected);

    return SingleChildScrollView(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.downloadResourceBatchRedownloadTitle(widget.resources.length),
            style: context.appText.title,
          ),
          SizedBox(height: spacing.md),
          Text(
            l10n.downloadResourceSelectClientLabel,
            style: context.appText.captionMid,
          ),
          SizedBox(height: spacing.sm),
          if (clients.isEmpty)
            AppNoticeCard(
              leadingIcon: Icons.info_outline_rounded,
              description: l10n.downloadResourceNoClientsAvailable,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: spacing.sm,
              children: [
                for (final client in clients)
                  _ClientOptionTile(
                    client: client,
                    selected: effectiveSelectedId == client.id,
                    enabled: !_submitting,
                    onTap: () => setState(() {
                      _selectedClientId = client.id;
                      _errorMessage = null;
                    }),
                  ),
              ],
            ),
          SizedBox(height: spacing.md),
          AppTextField(
            controller: _intervalController,
            label: l10n.downloadResourceSubmitIntervalLabel,
            helperText: l10n.downloadResourceSubmitIntervalHint,
            keyboardType: TextInputType.number,
            enabled: !_submitting,
            onChanged: (_) {
              if (_intervalError != null) {
                setState(() => _intervalError = null);
              }
            },
          ),
          if (_intervalError != null) ...[
            SizedBox(height: spacing.xs),
            Text(
              _intervalError!,
              style: context.appText.micro.copyWith(
                color: context.appTextPalette.error,
              ),
            ),
          ],
          SizedBox(height: spacing.md),
          AppInteractiveSurface(
            onTap: _submitting
                ? null
                : () =>
                      setState(() => _skipExistingMedia = !_skipExistingMedia),
            focusRingRadius: context.appRadius.smBorder,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.xs),
              child: Row(
                children: [
                  Checkbox(
                    value: _skipExistingMedia,
                    onChanged: _submitting
                        ? null
                        : (value) => setState(
                            () => _skipExistingMedia = value ?? true,
                          ),
                  ),
                  SizedBox(width: spacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.downloadResourceSkipExistingLabel,
                          style: context.appText.caption,
                        ),
                        SizedBox(height: spacing.xs / 2),
                        Text(
                          l10n.downloadResourceSkipExistingHint,
                          style: context.appText.micro,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (selected != null) ...[
            SizedBox(height: spacing.md),
            AppNoticeCard(
              leadingIcon: Icons.analytics_outlined,
              description: l10n.downloadResourceBatchPreviewSummary(
                counts.submittable,
                widget.resources.length,
                counts.unsupported,
                counts.existing,
                counts.blacklisted,
              ),
            ),
          ],
          if (_errorMessage != null) ...[
            SizedBox(height: spacing.md),
            AppNoticeCard(
              leadingIcon: Icons.error_outline_rounded,
              description: _errorMessage!,
            ),
          ],
          SizedBox(height: spacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: l10n.commonCancel,
                variant: AppButtonVariant.ghost,
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
              SizedBox(width: spacing.sm),
              AppButton(
                label: l10n.downloadResourceRedownloadSubmit,
                icon: const Icon(Icons.download_rounded),
                isLoading: _submitting,
                onPressed:
                    selected == null || counts.submittable == 0 || _submitting
                    ? null
                    : () => _submit(selected),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClientOptionTile extends StatelessWidget {
  const _ClientOptionTile({
    required this.client,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.unsupportedLabel,
  });

  final DownloadResourceClientTarget client;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final String? unsupportedLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final colorScheme = Theme.of(context).colorScheme;

    return AppInteractiveSurface(
      onTap: enabled ? onTap : null,
      focusRingRadius: context.appRadius.smBorder,
      child: Container(
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.08)
              : colors.surfaceMuted,
          borderRadius: context.appRadius.smBorder,
          border: Border.all(
            color: selected ? colorScheme.primary : colors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: context.appComponentTokens.iconSizeSm,
              color: !enabled
                  ? context.appTextPalette.muted
                  : (selected
                        ? colorScheme.primary
                        : context.appTextPalette.secondary),
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    client.displayLabel(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.bodyMid.copyWith(
                      color: enabled
                          ? context.appTextPalette.primary
                          : context.appTextPalette.muted,
                    ),
                  ),
                  if (unsupportedLabel != null || client.isQuotaExhausted) ...[
                    SizedBox(height: spacing.xs),
                    Wrap(
                      spacing: spacing.xs,
                      runSpacing: spacing.xs,
                      children: [
                        if (unsupportedLabel != null)
                          AppBadge(
                            label: unsupportedLabel!,
                            tone: AppBadgeTone.error,
                            size: AppBadgeSize.compact,
                          ),
                        if (client.isQuotaExhausted)
                          AppBadge(
                            label: l10n.downloadResourceClientQuotaCooldown,
                            tone: AppBadgeTone.warning,
                            size: AppBadgeSize.compact,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
