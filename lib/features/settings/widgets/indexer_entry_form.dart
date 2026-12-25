import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

String? validateIndexerNameField(
  String? value, {
  required AppLocalizations l10n,
  List<IndexerEntryDto> existingEntries = const <IndexerEntryDto>[],
  int? editingEntryId,
  int? editingIndex,
}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return l10n.indexerNameRequired;
  }
  final normalized = trimmed.toLowerCase();
  for (var index = 0; index < existingEntries.length; index++) {
    if (editingIndex != null) {
      if (index == editingIndex) continue;
    } else if (editingEntryId != null &&
        existingEntries[index].id == editingEntryId) {
      continue;
    }
    if (existingEntries[index].name.trim().toLowerCase() == normalized) {
      return l10n.indexerNameDuplicate;
    }
  }
  return null;
}

String? validateIndexerUrlField(
  String? value, {
  required AppLocalizations l10n,
}) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return l10n.indexerUrlRequired;
  }
  if (!isValidIndexerHttpUrl(trimmed)) {
    return l10n.indexerUrlInvalid;
  }
  return null;
}

String? validateIndexerDownloadClientsField(
  List<int>? value, {
  required AppLocalizations l10n,
}) {
  return value == null || value.isEmpty
      ? l10n.indexerDownloadClientRequired
      : null;
}

bool isValidIndexerHttpUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      (uri.host.isNotEmpty || uri.hasAuthority);
}

bool isSupportedIndexerKind(String value) {
  return value == 'pt' || value == 'bt';
}

Set<String> findDuplicateIndexerNames(List<IndexerEntryDto> items) {
  final seen = <String>{};
  final duplicates = <String>{};
  for (final item in items) {
    final normalized = item.name.trim().toLowerCase();
    if (normalized.isEmpty) {
      continue;
    }
    if (!seen.add(normalized)) {
      duplicates.add(item.name.trim());
    }
  }
  return duplicates;
}

typedef IndexerFormControllers = ({
  TextEditingController name,
  TextEditingController url,
  TextEditingController apiKey,
  FocusNode? nameFocusNode,
  FocusNode? urlFocusNode,
});

class IndexerEntryFormFields extends StatelessWidget {
  const IndexerEntryFormFields({
    super.key,
    required this.controllers,
    required this.kind,
    required this.onKindChanged,
    this.existingEntries = const <IndexerEntryDto>[],
    this.editingEntryId,
    this.editingIndex,
    this.enabled = true,
    this.autovalidateMode,
    this.onSubmitted,
  });

  final IndexerFormControllers controllers;
  final String kind;
  final ValueChanged<String> onKindChanged;
  final List<IndexerEntryDto> existingEntries;
  final int? editingEntryId;
  final int? editingIndex;
  final bool enabled;
  final AutovalidateMode? autovalidateMode;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IndexerFormFieldLabel(label: l10n.indexerNameFieldLabel),
        SizedBox(height: spacing.sm),
        AppTextField(
          controller: controllers.name,
          focusNode: controllers.nameFocusNode,
          hintText: l10n.indexerNameHint,
          enabled: enabled,
          autovalidateMode: autovalidateMode,
          textInputAction: TextInputAction.next,
          validator: (value) => validateIndexerNameField(
            value,
            l10n: l10n,
            existingEntries: existingEntries,
            editingEntryId: editingEntryId,
            editingIndex: editingIndex,
          ),
        ),
        SizedBox(height: spacing.lg),
        IndexerFormFieldLabel(label: l10n.indexerUrlFieldLabel),
        SizedBox(height: spacing.sm),
        AppTextField(
          controller: controllers.url,
          focusNode: controllers.urlFocusNode,
          hintText: l10n.indexerUrlHint,
          enabled: enabled,
          autovalidateMode: autovalidateMode,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => onSubmitted?.call(),
          validator: (value) => validateIndexerUrlField(value, l10n: l10n),
        ),
        SizedBox(height: spacing.lg),
        IndexerFormFieldLabel(label: l10n.indexerApiKeyFieldLabel),
        SizedBox(height: spacing.sm),
        AppPasswordField(
          controller: controllers.apiKey,
          hintText: l10n.indexerApiKeyHint,
          enabled: enabled,
          autovalidateMode: autovalidateMode,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => onSubmitted?.call(),
          showLabel: l10n.indexerShowApiKey,
          hideLabel: l10n.indexerHideApiKey,
        ),
        SizedBox(height: spacing.lg),
        IndexerFormFieldLabel(label: l10n.indexerKindFieldLabel),
        SizedBox(height: spacing.sm),
        Row(
          children: [
            Expanded(
              child: IndexerKindOptionButton(
                label: l10n.indexerKindPt,
                selected: kind == 'pt',
                enabled: enabled,
                onTap: () => onKindChanged('pt'),
              ),
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: IndexerKindOptionButton(
                label: l10n.indexerKindBt,
                selected: kind == 'bt',
                enabled: enabled,
                onTap: () => onKindChanged('bt'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class IndexerDownloadClientBindingField extends StatelessWidget {
  const IndexerDownloadClientBindingField({
    super.key,
    required this.kind,
    required this.downloadClients,
    required this.selectedDownloadClientIds,
    required this.onDownloadClientsChanged,
    this.enabled = true,
  });

  final String kind;
  final List<DownloadClientDto> downloadClients;
  final List<int> selectedDownloadClientIds;
  final ValueChanged<List<int>> onDownloadClientsChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return FormField<List<int>>(
      key: ValueKey<String>('$kind:${selectedDownloadClientIds.join(',')}'),
      initialValue: selectedDownloadClientIds,
      validator: (value) =>
          validateIndexerDownloadClientsField(value, l10n: l10n),
      builder: (field) {
        final clientsById = <int, DownloadClientDto>{
          for (final client in downloadClients) client.id: client,
        };
        final selectedClients = selectedDownloadClientIds
            .map((id) => clientsById[id])
            .whereType<DownloadClientDto>()
            .toList();
        final selectedClientIds = selectedDownloadClientIds.toSet();
        final unboundClients = downloadClients
            .where((client) => !selectedClientIds.contains(client.id))
            .toList();

        void updateSelection(List<int> next) {
          field.didChange(next);
          onDownloadClientsChanged(next);
        }

        void add(DownloadClientDto client) {
          if (!enabled) return;
          final next = List<int>.of(selectedDownloadClientIds);
          next.add(client.id);
          updateSelection(next);
        }

        void remove(DownloadClientDto client) {
          if (!enabled) return;
          final next = List<int>.of(selectedDownloadClientIds)
            ..remove(client.id);
          updateSelection(next);
        }

        void move(int index, int offset) {
          if (!enabled) return;
          final nextIndex = index + offset;
          if (nextIndex < 0 || nextIndex >= selectedDownloadClientIds.length) {
            return;
          }
          final next = List<int>.of(selectedDownloadClientIds);
          final clientId = next.removeAt(index);
          next.insert(nextIndex, clientId);
          updateSelection(next);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IndexerFormFieldLabel(label: l10n.indexerDownloadClientPriority),
            SizedBox(height: spacing.sm),
            Text(
              l10n.indexerDownloadClientPriorityHint,
              style: context.appText.captionMuted,
            ),
            SizedBox(height: spacing.sm),
            if (downloadClients.isEmpty)
              AppSettingsGroup(
                children: [
                  AppSettingCell(title: l10n.indexerGuideCreateDownloaderTitle),
                ],
              )
            else ...[
              if (selectedClients.isEmpty)
                AppSettingsGroup(
                  header: l10n.indexerBoundDownloadClientsLabel,
                  children: [
                    AppSettingCell(
                      icon: Icons.download_outlined,
                      title: l10n.indexerNoBoundDownloaderTitle,
                      subtitle: l10n.indexerNoBoundDownloaderSubtitle,
                    ),
                  ],
                )
              else
                AppSettingsGroup(
                  header: l10n.indexerBoundDownloadClientsLabel,
                  children: [
                    for (var index = 0; index < selectedClients.length; index++)
                      AppSettingCell(
                        icon: index == 0
                            ? Icons.download_done_rounded
                            : Icons.download_rounded,
                        iconColor: index == 0
                            ? Theme.of(context).colorScheme.primary
                            : null,
                        title: selectedClients[index].name,
                        subtitle: index == 0
                            ? l10n.indexerDefaultDownloader
                            : l10n.indexerPriority(index + 1),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIconButton(
                              icon: const Icon(Icons.arrow_upward_rounded),
                              onPressed: !enabled || index == 0
                                  ? null
                                  : () => move(index, -1),
                              tooltip: l10n.indexerMoveUp,
                              semanticLabel: l10n.indexerMoveUpName(
                                selectedClients[index].name,
                              ),
                            ),
                            AppIconButton(
                              icon: const Icon(Icons.arrow_downward_rounded),
                              onPressed:
                                  !enabled ||
                                      index == selectedClients.length - 1
                                  ? null
                                  : () => move(index, 1),
                              tooltip: l10n.indexerMoveDown,
                              semanticLabel: l10n.indexerMoveDownName(
                                selectedClients[index].name,
                              ),
                            ),
                            AppTextButton(
                              onPressed: enabled
                                  ? () => remove(selectedClients[index])
                                  : null,
                              label: l10n.indexerRemove,
                              size: AppTextButtonSize.xSmall,
                              backgroundStyle:
                                  AppTextButtonBackgroundStyle.muted,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              if (unboundClients.isNotEmpty) ...[
                SizedBox(height: spacing.md),
                AppSettingsGroup(
                  header: l10n.indexerAddDownloaderGroup,
                  children: [
                    for (final client in unboundClients)
                      AppSettingCell(
                        icon: Icons.download_outlined,
                        title: client.name,
                        subtitle: l10n.indexerUnbound,
                        trailing: AppTextButton(
                          onPressed: enabled ? () => add(client) : null,
                          label: l10n.indexerAddAction,
                          size: AppTextButtonSize.xSmall,
                          emphasis: AppTextButtonEmphasis.accent,
                        ),
                      ),
                  ],
                ),
              ],
            ],
            if (field.hasError) ...[
              SizedBox(height: spacing.xs),
              Text(field.errorText!, style: context.appText.captionError),
            ],
          ],
        );
      },
    );
  }
}

class IndexerSourceAvatar extends StatelessWidget {
  const IndexerSourceAvatar({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final layoutTokens = context.appLayoutTokens;
    final backgroundColor = kind == 'bt'
        ? colors.selectionSurface
        : colors.errorSurface;
    final foregroundColor = kind == 'bt'
        ? context.appTextPalette.accent
        : colors.errorAccentForeground;
    final icon = kind == 'bt'
        ? Icons.language_rounded
        : Icons.cloud_download_outlined;

    return Container(
      width: layoutTokens.panelIconContainerSize,
      height: layoutTokens.panelIconContainerSize,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: context.appRadius.mdBorder,
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: context.appComponentTokens.iconSizeLg,
        color: foregroundColor,
      ),
    );
  }
}

class IndexerKindBadge extends StatelessWidget {
  const IndexerKindBadge({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      label: kind == 'bt' ? 'BT' : 'PT',
      tone: kind == 'bt' ? AppBadgeTone.primary : AppBadgeTone.error,
      size: AppBadgeSize.compact,
    );
  }
}

class IndexerKindOptionButton extends StatelessWidget {
  const IndexerKindOptionButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final layoutTokens = context.appLayoutTokens;
    final backgroundColor = selected
        ? colors.selectionSurface
        : colors.surfaceMuted;
    final borderColor = selected ? colors.selectionBorder : colors.borderSubtle;
    final foregroundColor = selected
        ? context.appTextPalette.accent
        : context.appTextPalette.secondary;

    return AppInteractiveSurface(
      enabled: enabled,
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: layoutTokens.segmentedControlHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? backgroundColor : colors.surfaceMuted,
          borderRadius: context.appRadius.mdBorder,
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: context.appText.caption.copyWith(
            color: enabled ? foregroundColor : context.appTextPalette.muted,
          ),
        ),
      ),
    );
  }
}

class IndexerFormFieldLabel extends StatelessWidget {
  const IndexerFormFieldLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(label, style: context.appText.caption);
  }
}
