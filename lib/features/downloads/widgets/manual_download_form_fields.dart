import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/providers/download_clients_provider.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_picker_field.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';

/// 下载器选择器（含加载态、错误重试、无下载器空态引导）。
class ManualDownloadClientField extends ConsumerWidget {
  const ManualDownloadClientField({
    super.key,
    required this.clientsAsync,
    required this.selectedClient,
    required this.isSubmitting,
    required this.onClientChanged,
    required this.onConfigureClients,
    this.showLabel = true,
  });

  final AsyncValue<List<DownloadClientDto>> clientsAsync;
  final DownloadClientDto? selectedClient;
  final bool isSubmitting;
  final void Function(int? clientId, List<DownloadClientDto> clients)
  onClientChanged;
  final VoidCallback onConfigureClients;
  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    if (clientsAsync.isLoading && !clientsAsync.hasValue) {
      return Row(
        children: [
          const AppInlineSpinner(),
          SizedBox(width: spacing.sm),
          Text(
            l10n.downloadLoadingClients,
            style: context.appText.captionMuted,
          ),
        ],
      );
    }
    if (clientsAsync.hasError && !clientsAsync.hasValue) {
      return AppInlineErrorBanner(
        message: apiErrorMessage(
          clientsAsync.error!,
          fallback: l10n.downloadClientsLoadFailed,
          l10n: l10n,
        ),
        retryKey: const Key('manual-download-clients-retry'),
        onRetry: () => ref.read(downloadClientsProvider.notifier).reload(),
      );
    }

    final clients = clientsAsync.value ?? const <DownloadClientDto>[];
    if (clients.isEmpty) {
      return Container(
        key: const Key('manual-download-no-clients'),
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: context.appColors.surfaceMuted,
          borderRadius: context.appRadius.mdBorder,
          border: Border.all(color: context.appColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.downloadClientsEmpty, style: context.appText.body),
            SizedBox(height: spacing.xs),
            Text(
              l10n.downloadClientsEmptyHint,
              style: context.appText.captionMuted,
            ),
            SizedBox(height: spacing.sm),
            AppButton(
              key: const Key('manual-download-configure-clients-button'),
              label: l10n.downloadConfigureClients,
              size: AppButtonSize.xSmall,
              onPressed: isSubmitting ? null : onConfigureClients,
            ),
          ],
        ),
      );
    }

    return AppSelectField<int?>(
      key: const Key('manual-download-client-field'),
      label: showLabel ? l10n.downloadClientLabel : null,
      value: selectedClient?.id,
      placeholder: l10n.downloadSelectClient,
      items: [
        for (final client in clients)
          DropdownMenuItem<int?>(
            value: client.id,
            child: Text(client.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: isSubmitting
          ? null
          : (value) => onClientChanged(value, clients),
    );
  }
}

/// 链接输入框（自动识别 magnet / ed2k / http 协议徽标）。
class ManualDownloadLinkField extends StatelessWidget {
  const ManualDownloadLinkField({
    super.key,
    required this.controller,
    required this.detectedLink,
    required this.enabled,
    required this.onChanged,
    required this.validator,
    this.compact = false,
  });

  final TextEditingController controller;
  final DownloadSourceLink? detectedLink;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final FormFieldValidator<String> validator;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final link = detectedLink;
    return AppTextField(
      controller: controller,
      hintText: compact
          ? l10n.downloadSourceCompactHelper
          : l10n.downloadLinkHelper,
      suffix: link == null
          ? null
          : Padding(
              padding: EdgeInsets.only(right: context.appSpacing.md),
              child: AppBadge(
                key: const Key('manual-download-detected-source-kind'),
                label: switch (link.kind) {
                  DownloadSourceKind.magnet => l10n.downloadMagnetLabel,
                  DownloadSourceKind.ed2k => l10n.downloadEd2kLabel,
                  DownloadSourceKind.http => l10n.downloadHttpLabel,
                  DownloadSourceKind.torrent => l10n.downloadTorrentLabel,
                },
                tone: AppBadgeTone.neutral,
                size: AppBadgeSize.compact,
              ),
            ),
      tightSuffix: true,
      minLines: 3,
      maxLines: 3,
      keyboardType: TextInputType.url,
      enabled: enabled,
      onChanged: onChanged,
      validator: validator,
    );
  }
}

/// `.torrent` 种子文件选择块。
class ManualDownloadTorrentField extends StatelessWidget {
  const ManualDownloadTorrentField({
    super.key,
    required this.file,
    required this.fileError,
    required this.enabled,
    required this.onPick,
  });

  final PickedFileWithBytes? file;
  final String? fileError;
  final bool enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final blockHeight =
        context.appFormTokens.fieldVerticalPadding * 2 +
        context.appText.body.fontSize! * 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: blockHeight,
          child: Container(
            key: const Key('manual-download-torrent-dropzone'),
            width: double.infinity,
            padding: EdgeInsets.all(spacing.sm),
            decoration: BoxDecoration(
              color: context.appColors.surfaceMuted,
              borderRadius: context.appRadius.mdBorder,
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.description_outlined,
                  size: context.appComponentTokens.iconSizeMd,
                  color: context.appTextPalette.secondary,
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file?.fileName ?? l10n.downloadTorrentNotSelected,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: file == null
                            ? context.appText.bodyMuted
                            : context.appText.body,
                      ),
                      SizedBox(height: spacing.xs / 2),
                      Text(
                        file == null
                            ? l10n.downloadTorrentSelectHint
                            : formatFileSize(file!.bytes.length),
                        style: context.appText.captionMuted,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: spacing.sm),
                AppButton(
                  key: const Key('manual-download-pick-torrent-button'),
                  label: file == null
                      ? l10n.downloadChooseFile
                      : l10n.downloadChooseFileAgain,
                  size: AppButtonSize.xSmall,
                  onPressed: enabled ? onPick : null,
                ),
              ],
            ),
          ),
        ),
        if (fileError != null) ...[
          SizedBox(height: spacing.xs),
          AppInlineErrorBanner(
            key: const Key('manual-download-file-error'),
            message: fileError!,
            tone: AppInlineErrorTone.error,
          ),
        ],
      ],
    );
  }
}

/// 导入后删除源文件开关行。
class ManualDownloadDeleteSourceRow extends StatelessWidget {
  const ManualDownloadDeleteSourceRow({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return AppInteractiveSurface(
      key: const Key('manual-download-delete-source-row'),
      onTap: enabled ? () => onChanged(!value) : null,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.downloadDeleteSourceAfterImport,
                    style: context.appText.body,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    l10n.downloadDeleteSourceAfterImportHint,
                    style: context.appText.captionMuted,
                  ),
                ],
              ),
            ),
            SizedBox(width: spacing.md),
            AppSwitch(
              key: const Key('manual-download-delete-source-switch'),
              value: value,
              onChanged: enabled ? onChanged : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// 视频合集只读触发条。
class ManualDownloadVideoCollectionField extends ConsumerWidget {
  const ManualDownloadVideoCollectionField({
    super.key,
    required this.collectionId,
    required this.onTap,
    required this.onCreate,
    required this.enabled,
  });

  final int? collectionId;
  final VoidCallback onTap;
  final VoidCallback onCreate;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections =
        ref.watch(videoCollectionsOverviewProvider).value ??
        const <VideoCollectionDto>[];
    final name = collectionId == null
        ? null
        : collections
              .where((collection) => collection.id == collectionId)
              .firstOrNull
              ?.name;
    return VideoCollectionPickerField(
      valueLabel: name,
      onTap: onTap,
      onCreate: onCreate,
      enabled: enabled,
    );
  }
}

/// 手动下载弹窗顶部标题栏。
class ManualDownloadDialogHeader extends StatelessWidget {
  const ManualDownloadDialogHeader({
    super.key,
    required this.compact,
    required this.isSubmitting,
    required this.onClose,
  });

  final bool compact;
  final bool isSubmitting;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                compact
                    ? l10n.downloadLinkDialogTitle
                    : l10n.downloadManualAddTitle,
                style: context.appText.subtitle,
              ),
              if (compact) ...[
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
          onPressed: isSubmitting ? null : onClose,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}

/// 媒体类型切换条（JAV / PornBox）。
class ManualDownloadMediaKindSelector extends StatelessWidget {
  const ManualDownloadMediaKindSelector({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final ManualDownloadMediaKind selected;
  final bool enabled;
  final ValueChanged<ManualDownloadMediaKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        for (final (kind, label) in <(ManualDownloadMediaKind, String)>[
          (ManualDownloadMediaKind.jav, l10n.downloadMediaKindJav),
          (ManualDownloadMediaKind.video, 'PornBox'),
        ]) ...[
          if (kind == ManualDownloadMediaKind.video)
            SizedBox(width: context.appSpacing.sm),
          Expanded(
            child: AppButton(
              key: Key('manual-download-kind-${kind.apiValue}'),
              label: label,
              size: AppButtonSize.small,
              variant: AppButtonVariant.secondary,
              isSelected: selected == kind,
              onPressed: enabled ? () => onChanged(kind) : null,
            ),
          ),
        ],
      ],
    );
  }
}

enum ManualDownloadSourceMode { link, torrent }

/// 来源模式切换（链接 / 种子）。
class ManualDownloadSourceModeControl extends StatelessWidget {
  const ManualDownloadSourceModeControl({
    super.key,
    required this.available,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final Set<ManualDownloadSourceMode> available;
  final ManualDownloadSourceMode selected;
  final bool enabled;
  final ValueChanged<ManualDownloadSourceMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IgnorePointer(
      ignoring: !enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: AppSegmentedControl<ManualDownloadSourceMode>(
          key: const Key('manual-download-source-mode'),
          items: [
            for (final mode in ManualDownloadSourceMode.values)
              if (available.contains(mode))
                AppSegmentedItem<ManualDownloadSourceMode>(
                  key: Key('manual-download-source-mode-${mode.name}'),
                  value: mode,
                  label: mode == ManualDownloadSourceMode.link
                      ? l10n.downloadLinkModeLabel
                      : l10n.downloadTorrentLabel,
                ),
          ],
          selected: selected,
          size: AppSegmentedSize.compact,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
