import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/validation/url_validators.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

const _cronPartCount = 5;
const _workerConcurrencyMin = 1;
const _workerConcurrencyMax = 32;

/// 根据 `PATCH /config` 响应里的 `restart_required` 列表拼保存成功后的 toast 文案。
String buildAdvancedConfigSaveSuccessMessage(
  List<String> restartRequired,
  AppLocalizations l10n,
) {
  final saved = l10n.commonSaved;
  return restartRequired.isEmpty ? saved : l10n.restartRequiredMessage(saved);
}

/// 高级设置通用卡片外壳：重启/未保存徽章、提示横幅、表单容器与保存按钮。
class AdvancedSettingsCard extends StatelessWidget {
  const AdvancedSettingsCard({
    super.key,
    required this.formKey,
    required this.title,
    required this.tipIcon,
    required this.tipMessage,
    required this.isDirty,
    required this.isSaving,
    required this.onSave,
    required this.children,
    this.tipBottomSpacing,
  });

  final GlobalKey<FormState> formKey;
  final String title;
  final IconData tipIcon;
  final String tipMessage;
  final bool isDirty;
  final bool isSaving;
  final VoidCallback onSave;
  final List<Widget> children;
  final double? tipBottomSpacing;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return AppContentCard(
      title: title,
      padding: EdgeInsets.all(spacing.lg),
      headerBottomSpacing: spacing.md,
      headerTrailing: Wrap(
        spacing: spacing.sm,
        runSpacing: spacing.xs,
        alignment: WrapAlignment.end,
        children: [
          AppBadge(
            label: l10n.configRestartRequiredBadge,
            tone: AppBadgeTone.warning,
          ),
          if (isDirty)
            AppBadge(
              label: l10n.configUnsavedBadge,
              tone: AppBadgeTone.warning,
            ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: context.appColors.noticeSurface,
                borderRadius: context.appRadius.mdBorder,
                border: Border.all(color: context.appColors.borderSubtle),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    tipIcon,
                    size: context.appComponentTokens.iconSizeSm,
                    color: context.appTextPalette.muted,
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(tipMessage, style: context.appText.caption),
                  ),
                ],
              ),
            ),
            SizedBox(height: tipBottomSpacing ?? spacing.lg),
            ...children,
            SizedBox(height: spacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: context.appLayoutTokens.filterFieldWidthMd,
                child: AppButton(
                  label: l10n.commonSave,
                  variant: AppButtonVariant.primary,
                  isLoading: isSaving,
                  onPressed: onSave,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdvancedSettingsFieldGrid extends StatelessWidget {
  const AdvancedSettingsFieldGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = context.appSpacing;
        final minTwoColumnWidth =
            context.appLayoutTokens.filterFieldWidthXl * 2 + spacing.md;
        final fieldWidth = constraints.maxWidth >= minTwoColumnWidth
            ? (constraints.maxWidth - spacing.md) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: spacing.md,
          runSpacing: spacing.md,
          children: [
            for (final child in children)
              SizedBox(width: fieldWidth, child: child),
          ],
        );
      },
    );
  }
}

Widget advancedUnitSuffix(BuildContext context, String label) {
  return Align(
    widthFactor: 1,
    heightFactor: 1,
    alignment: Alignment.centerRight,
    child: Padding(
      padding: EdgeInsets.only(right: context.appSpacing.md),
      child: Text(label, style: context.appText.captionMuted),
    ),
  );
}

/// 可选外部服务（Qdrant 向量库 + 以图搜图推理服务）配置项列表。
class AdvancedOptionalServicesFields extends StatelessWidget {
  const AdvancedOptionalServicesFields({
    super.key,
    required this.qdrantEnabled,
    required this.imageSearchEnabled,
    required this.saving,
    required this.qdrantUrl,
    required this.qdrantKey,
    required this.inferenceUrl,
    required this.inferenceKey,
    required this.onQdrantToggle,
    required this.onImageSearchToggle,
    required this.onChanged,
  });

  final bool qdrantEnabled;
  final bool imageSearchEnabled;
  final bool saving;
  final TextEditingController qdrantUrl;
  final TextEditingController qdrantKey;
  final TextEditingController inferenceUrl;
  final TextEditingController inferenceKey;
  final ValueChanged<bool> onQdrantToggle;
  final ValueChanged<bool> onImageSearchToggle;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    List<Widget> serviceBlock({
      required String title,
      required String subtitle,
      required bool enabled,
      required ValueChanged<bool>? onToggle,
      required TextEditingController urlController,
      required String urlLabel,
      required String urlHint,
      required TextEditingController keyController,
      required String keyLabel,
    }) => [
      AppSettingCell(
        padding: EdgeInsets.symmetric(vertical: spacing.md),
        title: title,
        subtitle: subtitle,
        onTap: onToggle == null ? null : () => onToggle(!enabled),
        trailing: AppSwitch(value: enabled, onChanged: onToggle),
      ),
      if (enabled)
        AdvancedSettingsFieldGrid(
          children: [
            AppTextField(
              controller: urlController,
              label: urlLabel,
              hintText: urlHint,
              helperText: l10n.configComposeDefaultHelper,
              enabled: !saving,
              validator: (value) => isValidHttpUrl(value ?? '')
                  ? null
                  : l10n.configInvalidHttpUrl,
              onChanged: (_) => onChanged(),
            ),
            AppPasswordField(
              controller: keyController,
              label: keyLabel,
              enabled: !saving,
              onChanged: (_) => onChanged(),
            ),
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...serviceBlock(
          title: l10n.configQdrantEnabledTitle,
          subtitle: l10n.configQdrantEnabledSubtitle,
          enabled: qdrantEnabled,
          onToggle: saving ? null : onQdrantToggle,
          urlController: qdrantUrl,
          urlLabel: l10n.configQdrantUrlLabel,
          urlHint: 'http://qdrant:6333',
          keyController: qdrantKey,
          keyLabel: l10n.configQdrantApiKeyLabel,
        ),
        SizedBox(height: spacing.md),
        ...serviceBlock(
          title: l10n.configImageSearchEnabledTitle,
          subtitle: qdrantEnabled
              ? l10n.configImageSearchEnabledSubtitle
              : l10n.configImageSearchRequiresQdrant,
          enabled: imageSearchEnabled,
          onToggle: saving || !qdrantEnabled ? null : onImageSearchToggle,
          urlController: inferenceUrl,
          urlLabel: l10n.configEmbeddingUrlLabel,
          urlHint: 'http://siglip2-embed:8080',
          keyController: inferenceKey,
          keyLabel: l10n.configEmbeddingApiKeyLabel,
        ),
      ],
    );
  }
}

/// 调度配置字段区（默认并发数 + 分组 Cron 表达式）。
class AdvancedSchedulerFields extends StatelessWidget {
  const AdvancedSchedulerFields({
    super.key,
    required this.workerConcurrencyController,
    required this.cronControllers,
    required this.onChanged,
    this.optionalEmptyCronKeys = const <String>{},
  });

  final TextEditingController workerConcurrencyController;
  final Map<String, TextEditingController> cronControllers;
  final VoidCallback onChanged;

  /// 旧版后端未下发的新增 Cron 键；留空时不触发必填校验，避免阻塞保存其他字段。
  final Set<String> optionalEmptyCronKeys;

  String? _cronError(
    AppLocalizations l10n,
    String? value, {
    bool allowEmpty = false,
  }) {
    final trimmed = value?.trim() ?? '';
    if (allowEmpty && trimmed.isEmpty) return null;
    final count = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
    return count == _cronPartCount ? null : l10n.configCronRequired;
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final cronGroups = _buildCronGroups(l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.configWorkerSectionTitle, style: context.appText.bodyBold),
        SizedBox(height: spacing.md),
        AdvancedSettingsFieldGrid(
          children: [
            AppTextField(
              controller: workerConcurrencyController,
              label: l10n.configWorkerConcurrencyLabel,
              hintText: '4',
              helperText: l10n.configWorkerConcurrencyHelper,
              keyboardType: TextInputType.number,
              suffix: advancedUnitSuffix(
                context,
                l10n.configWorkerConcurrencyUnit,
              ),
              tightSuffix: true,
              validator: (value) {
                final parsed = int.tryParse(value?.trim() ?? '');
                return (parsed == null ||
                        parsed < _workerConcurrencyMin ||
                        parsed > _workerConcurrencyMax)
                    ? l10n.configWorkerConcurrencyRange(
                        _workerConcurrencyMin,
                        _workerConcurrencyMax,
                      )
                    : null;
              },
              onChanged: (_) => onChanged(),
            ),
          ],
        ),
        SizedBox(height: spacing.lg),
        for (var i = 0; i < cronGroups.length; i++) ...[
          if (i > 0) SizedBox(height: spacing.lg),
          Text(cronGroups[i].title, style: context.appText.bodyBold),
          SizedBox(height: spacing.md),
          AdvancedSettingsFieldGrid(
            children: [
              for (final field in cronGroups[i].fields)
                AppTextField(
                  controller: cronControllers[field.key],
                  label: field.label,
                  hintText: '0 2 * * *',
                  helperText: field.helper,
                  validator: (value) => _cronError(
                    l10n,
                    value,
                    allowEmpty: optionalEmptyCronKeys.contains(field.key),
                  ),
                  onChanged: (_) => onChanged(),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

List<({String title, List<({String key, String label, String helper})> fields})>
_buildCronGroups(AppLocalizations l10n) => [
  (
    title: l10n.configCronGroupDownloadImport,
    fields: [
      (
        key: 'download_task_sync',
        label: l10n.taskNameDownloadTaskSync,
        helper: l10n.taskHelpDownloadTaskSync,
      ),
      (
        key: 'download_task_auto_import',
        label: l10n.taskNameDownloadTaskAutoImport,
        helper: l10n.taskHelpDownloadTaskAutoImport,
      ),
      (
        key: 'subscribed_movie_auto_download',
        label: l10n.taskNameSubscribedMovieAutoDownload,
        helper: l10n.taskHelpSubscribedMovieAutoDownload,
      ),
    ],
  ),
  (
    title: l10n.configCronGroupScrapeBackfill,
    fields: [
      (
        key: 'actor_subscription_sync',
        label: l10n.taskNameActorSubscriptionSync,
        helper: l10n.taskHelpActorSubscriptionSync,
      ),
      (
        key: 'media_file_hash_backfill',
        label: l10n.taskNameMediaFileHashBackfill,
        helper: l10n.taskHelpMediaFileHashBackfill,
      ),
      (
        key: 'gfriends_filetree_refresh',
        label: l10n.taskNameGfriendsFiletreeRefresh,
        helper: l10n.taskHelpGfriendsFiletreeRefresh,
      ),
      (
        key: 'movie_summary_backfill',
        label: l10n.taskNameMovieSummaryBackfill,
        helper: l10n.taskHelpMovieSummaryBackfill,
      ),
      (
        key: 'movie_translation',
        label: l10n.taskNameMovieTranslationSync,
        helper: l10n.taskHelpMovieTranslationSync,
      ),
    ],
  ),
  (
    title: l10n.configOptionalServicesTitle,
    fields: [
      (
        key: 'image_search_index',
        label: l10n.taskNameImageSearchIndex,
        helper: l10n.taskHelpImageSearchIndex,
      ),
      (
        key: 'movie_similarity_recompute',
        label: l10n.taskNameMovieSimilarityRecompute,
        helper: l10n.taskHelpMovieSimilarityRecompute,
      ),
    ],
  ),
  (
    title: l10n.configCronGroupRecommendation,
    fields: [
      (
        key: 'moment_recommendation_generate',
        label: l10n.taskNameMomentRecommendationGenerate,
        helper: l10n.taskHelpMomentRecommendationGenerate,
      ),
      (
        key: 'daily_recommendation_generate',
        label: l10n.taskNameDailyRecommendationGenerate,
        helper: l10n.taskHelpDailyRecommendationGenerate,
      ),
    ],
  ),
  (
    title: l10n.configCronGroupMaintenance,
    fields: [
      (
        key: 'media_thumbnail',
        label: l10n.taskNameMediaThumbnailGeneration,
        helper: l10n.taskHelpMediaThumbnailGeneration,
      ),
      (
        key: 'movie_stats_sync',
        label: l10n.taskNameMovieStatsSync,
        helper: l10n.taskHelpMovieStatsSync,
      ),
      (
        key: 'media_file_scan',
        label: l10n.taskNameMediaFileScan,
        helper: l10n.taskHelpMediaFileScan,
      ),
      (
        key: 'activity_cleanup',
        label: l10n.taskNameActivityRecordCleanup,
        helper: l10n.taskHelpActivityRecordCleanup,
      ),
      (
        key: 'strm_export_sync',
        label: l10n.taskNameStrmExportSync,
        helper: l10n.taskHelpStrmExportSync,
      ),
    ],
  ),
];
