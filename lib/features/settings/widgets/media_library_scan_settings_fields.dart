import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

/// 外部扫描媒体库的单个扫描根目录项。
class MediaLibraryScanRootItem {
  const MediaLibraryScanRootItem({
    this.rootKey,
    required this.rootRef,
    required this.displayPath,
  });

  final String? rootKey;
  final Map<String, dynamic> rootRef;
  final String displayPath;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (rootKey != null && rootKey!.isNotEmpty) 'root_key': rootKey,
    'root_ref': rootRef,
    'display_path': displayPath,
  };
}

/// 外部扫描媒体库向导里的扫描参数与侧车选项区块。
class MediaLibraryScanSettingsFields extends StatelessWidget {
  const MediaLibraryScanSettingsFields({
    super.key,
    required this.isEdit,
    required this.isSubmitting,
    required this.isCloudProvider,
    required this.supportsSidecars,
    required this.contentKind,
    required this.defaultViewMode,
    required this.scanRoots,
    required this.autoScanEnabled,
    required this.intervalController,
    required this.preferLocalNfo,
    required this.fallbackOnlineScrape,
    required this.lockNfoMetadata,
    required this.importExtrafanart,
    required this.importSubtitles,
    required this.onContentKindChanged,
    required this.onDefaultViewModeChanged,
    required this.onAddScanRoot,
    required this.onRemoveScanRoot,
    required this.onAutoScanChanged,
    required this.onIntervalChanged,
    required this.onPreferLocalNfoChanged,
    required this.onFallbackOnlineScrapeChanged,
    required this.onLockNfoMetadataChanged,
    required this.onImportExtrafanartChanged,
    required this.onImportSubtitlesChanged,
    this.autovalidateMode,
  });

  final bool isEdit;
  final bool isSubmitting;
  final bool isCloudProvider;
  final bool supportsSidecars;
  final String contentKind;
  final String defaultViewMode;
  final List<MediaLibraryScanRootItem> scanRoots;
  final bool autoScanEnabled;
  final TextEditingController intervalController;
  final bool preferLocalNfo;
  final bool fallbackOnlineScrape;
  final bool lockNfoMetadata;
  final bool importExtrafanart;
  final bool importSubtitles;
  final ValueChanged<String> onContentKindChanged;
  final ValueChanged<String> onDefaultViewModeChanged;
  final VoidCallback onAddScanRoot;
  final ValueChanged<int> onRemoveScanRoot;
  final ValueChanged<bool> onAutoScanChanged;
  final VoidCallback onIntervalChanged;
  final ValueChanged<bool> onPreferLocalNfoChanged;
  final ValueChanged<bool> onFallbackOnlineScrapeChanged;
  final ValueChanged<bool> onLockNfoMetadataChanged;
  final ValueChanged<bool> onImportExtrafanartChanged;
  final ValueChanged<bool> onImportSubtitlesChanged;
  final AutovalidateMode? autovalidateMode;

  Widget _buildSwitchCell({
    required BuildContext context,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool enabled = true,
  }) {
    final spacing = context.appSpacing;
    final disabled = isSubmitting || !enabled;
    return AppSettingCell(
      title: title,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      onTap: disabled ? null : () => onChanged(!value),
      trailing: AppSwitch(value: value, onChanged: disabled ? null : onChanged),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final parsedInterval = int.tryParse(intervalController.text.trim()) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSelectField<String>(
          label: l10n.mediaLibraryWizardContentKindLabel,
          value: contentKind,
          items: [
            DropdownMenuItem<String>(
              value: 'jav',
              child: Text(l10n.mediaLibraryContentKindJav),
            ),
            DropdownMenuItem<String>(
              value: 'video',
              child: Text(l10n.mediaLibraryContentKindVideo),
            ),
          ],
          onChanged: (!isEdit && !isSubmitting)
              ? (next) {
                  if (next != null) onContentKindChanged(next);
                }
              : null,
        ),
        SizedBox(height: spacing.xs),
        Text(
          contentKind == 'jav'
              ? (supportsSidecars
                    ? l10n.mediaLibraryContentKindJavDesc
                    : l10n.mediaLibraryContentKindJavOnlineOnlyDesc)
              : l10n.mediaLibraryContentKindVideoDesc,
          style: context.appText.caption,
        ),
        SizedBox(height: spacing.md),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.mediaLibraryScanRootsLabel,
                style: context.appText.bodyBold,
              ),
            ),
            AppButton(
              label: l10n.mediaLibraryScanRootsAddAction,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.small,
              onPressed: isSubmitting ? null : onAddScanRoot,
            ),
          ],
        ),
        SizedBox(height: spacing.sm),
        if (scanRoots.isEmpty)
          Text(
            l10n.mediaLibraryScanRootsEmpty,
            style: context.appText.captionMuted,
          )
        else
          AppSettingsGroup(
            children: [
              for (var i = 0; i < scanRoots.length; i++)
                AppSettingCell(
                  icon: Icons.folder_outlined,
                  title: scanRoots[i].displayPath,
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.md,
                    vertical: spacing.sm,
                  ),
                  trailing: AppIconButton(
                    tooltip: l10n.commonDelete,
                    size: AppIconButtonSize.inline,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: isSubmitting ? null : () => onRemoveScanRoot(i),
                  ),
                ),
            ],
          ),
        SizedBox(height: spacing.md),
        AppSettingsGroup(
          children: [
            _buildSwitchCell(
              context: context,
              title: l10n.mediaLibraryScanAutoEnabled,
              value: autoScanEnabled,
              onChanged: onAutoScanChanged,
            ),
          ],
        ),
        if (autoScanEnabled) ...[
          SizedBox(height: spacing.md),
          AppTextField(
            controller: intervalController,
            label: l10n.mediaLibraryScanIntervalLabel,
            keyboardType: TextInputType.number,
            enabled: !isSubmitting,
            autovalidateMode: autovalidateMode,
            validator: (value) {
              final parsed = int.tryParse(value?.trim() ?? '');
              if (parsed == null || parsed < 5 || parsed > 43200) {
                return l10n.mediaLibraryScanIntervalInvalid;
              }
              return null;
            },
            onChanged: (_) => onIntervalChanged(),
          ),
          if (isCloudProvider && parsedInterval > 0 && parsedInterval < 60)
            Padding(
              padding: EdgeInsets.only(top: spacing.sm),
              child: AppNoticeCard(
                leadingIcon: Icons.warning_amber_rounded,
                description: l10n.mediaLibraryScanCloudRateWarning,
              ),
            ),
        ],
        if (contentKind == 'jav') ...[
          SizedBox(height: spacing.md),
          AppSettingsGroup(
            children: [
              if (supportsSidecars)
                _buildSwitchCell(
                  context: context,
                  title: l10n.mediaLibraryScanPreferNfo,
                  value: preferLocalNfo,
                  onChanged: onPreferLocalNfoChanged,
                ),
              _buildSwitchCell(
                context: context,
                title: supportsSidecars
                    ? l10n.mediaLibraryScanFallbackOnline
                    : l10n.mediaLibraryScanOnlineScrape,
                value: fallbackOnlineScrape,
                onChanged: onFallbackOnlineScrapeChanged,
              ),
              if (supportsSidecars) ...[
                _buildSwitchCell(
                  context: context,
                  title: l10n.mediaLibraryScanLockNfo,
                  value: preferLocalNfo && lockNfoMetadata,
                  enabled: preferLocalNfo,
                  onChanged: onLockNfoMetadataChanged,
                ),
                _buildSwitchCell(
                  context: context,
                  title: l10n.mediaLibraryScanImportExtrafanart,
                  value: importExtrafanart,
                  onChanged: onImportExtrafanartChanged,
                ),
                _buildSwitchCell(
                  context: context,
                  title: l10n.mediaLibraryScanImportSubtitles,
                  value: importSubtitles,
                  onChanged: onImportSubtitlesChanged,
                ),
              ],
            ],
          ),
        ] else ...[
          SizedBox(height: spacing.md),
          AppSelectField<String>(
            label: l10n.mediaLibraryDefaultViewLabel,
            value: defaultViewMode == 'flat' ? 'flat' : 'folder_collection',
            items: [
              DropdownMenuItem<String>(
                value: 'folder_collection',
                child: Text(l10n.mediaLibraryViewFolderCollection),
              ),
              DropdownMenuItem<String>(
                value: 'flat',
                child: Text(l10n.mediaLibraryViewFlat),
              ),
            ],
            onChanged: isSubmitting
                ? null
                : (next) {
                    if (next != null) onDefaultViewModeChanged(next);
                  },
          ),
        ],
      ],
    );
  }
}
