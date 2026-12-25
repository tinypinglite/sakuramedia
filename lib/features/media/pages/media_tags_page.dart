import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_tag_dto.dart';
import 'package:sakuramedia/features/media/providers/media_tags_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_retag_card.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_rule_editor.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_rule_tester.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

const _placeholderTags = <MediaTagDto>[
  MediaTagDto(
    id: 1,
    name: 'Media tag',
    includeTerms: ['4k'],
    excludeTerms: [],
    enabled: true,
    mediaCount: 12,
  ),
  MediaTagDto(
    id: 2,
    name: 'Media tag',
    includeTerms: ['hdr'],
    excludeTerms: [],
    enabled: true,
    mediaCount: 8,
  ),
  MediaTagDto(
    id: 3,
    name: 'Media tag',
    includeTerms: ['sub'],
    excludeTerms: [],
    enabled: true,
    mediaCount: 5,
  ),
];

/// 媒体标签设置页：桌面分类页与移动子页共用数据、删除和编辑器。
class MediaTagsPage extends ConsumerWidget {
  const MediaTagsPage({super.key, required this.mobile, this.active = true});

  final bool mobile;
  final bool active;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final message = await ref.read(mediaTagsProvider.notifier).refresh();
    if (message != null && context.mounted) showToast(message);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!active) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(mediaTagsProvider);
    final Widget content;
    if (async.hasError && async.value == null) {
      final message = apiErrorMessage(
        async.error!,
        fallback: l10n.mediaTagsLoadFailedFallback,
        l10n: l10n,
      );
      Future<void> retry() => ref.read(mediaTagsProvider.notifier).reload();
      content = mobile
          ? AppMobileSectionError(
              key: const Key('mobile-media-tags-error'),
              title: l10n.mediaTagsLoadFailedTitle,
              message: message,
              onRetry: retry,
              retryButtonKey: const Key('mobile-media-tags-retry'),
            )
          : AppSectionError(
              key: const Key('media-tags-error-state'),
              title: l10n.mediaTagsLoadFailedTitle,
              message: message,
              onRetry: retry,
            );
    } else {
      final spacing = context.appSpacing;
      final isLoading = async.isLoading && async.value == null;
      final tags = isLoading
          ? _placeholderTags
          : (async.value ?? const <MediaTagDto>[]);
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSkeletonizer(
            enabled: isLoading,
            child: _buildContent(context, ref, tags, isLoading: isLoading),
          ),
          SizedBox(height: mobile ? spacing.lg : spacing.xl),
          const MediaTagRuleTester(),
          SizedBox(height: mobile ? spacing.md : spacing.lg),
          const MediaTagRetagCard(),
        ],
      );
    }

    if (mobile) {
      return MobileConfigRefreshBody(
        key: const Key('mobile-settings-media-tags'),
        onRefresh: () => _refresh(context, ref),
        child: content,
      );
    }
    return AppPageRefreshScope(
      onRefresh: () => _refresh(context, ref),
      child: content,
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    List<MediaTagDto> tags, {
    required bool isLoading,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppNoticeCard(
          leadingIcon: Icons.sell_outlined,
          title: l10n.mediaTagsManagementNoticeTitle,
          description: l10n.mediaTagsManagementNoticeDescription,
        ),
        SizedBox(height: mobile ? spacing.md : spacing.lg),
        if (tags.isEmpty)
          AppEmptyState(
            key: Key(mobile ? 'mobile-media-tags-empty' : 'media-tags-empty'),
            message: l10n.mediaTagsEmpty,
          )
        else
          AppSettingsGroup(
            dividerIndent: AppSettingCell.iconDividerIndent(context),
            children: [
              for (final tag in tags)
                AppSettingCell(
                  key: Key('media-tag-rule-${tag.id}'),
                  icon: Icons.sell_outlined,
                  title: tag.name,
                  subtitle: _ruleSummary(l10n, tag),
                  onTap: isLoading
                      ? null
                      : () => showMediaTagRuleEditor(
                          context,
                          mobile: mobile,
                          initialTag: tag,
                        ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!tag.enabled) ...[
                        AppBadge(
                          label: l10n.mediaTagsDisabledBadge,
                          tone: AppBadgeTone.neutral,
                          size: AppBadgeSize.compact,
                        ),
                        SizedBox(width: spacing.xs),
                      ],
                      Text(
                        l10n.mediaTagsMediaCount(tag.mediaCount),
                        style: context.appText.captionMuted,
                      ),
                      SizedBox(width: spacing.xs),
                      AppIconButton(
                        key: Key('media-tag-delete-${tag.id}'),
                        tooltip: l10n.commonDelete,
                        size: AppIconButtonSize.inline,
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: isLoading
                            ? null
                            : () => _deleteTag(context, ref, tag),
                      ),
                      SizedBox(width: spacing.xs),
                      const AppSettingCellChevron(),
                    ],
                  ),
                ),
            ],
          ),
        SizedBox(height: spacing.lg),
        AppSettingsGroup(
          children: [
            AppSettingCreateCell(
              key: const Key('media-tag-create-button'),
              title: l10n.mediaTagsAdd,
              enabled: !isLoading,
              onTap: isLoading
                  ? null
                  : () => showMediaTagRuleEditor(context, mobile: mobile),
            ),
          ],
        ),
      ],
    );
  }

  static String _ruleSummary(AppLocalizations l10n, MediaTagDto tag) {
    final include = tag.includeTerms.join(' / ');
    if (tag.excludeTerms.isEmpty) return include;
    return '$include · ${l10n.mediaTagsExcludeSummary(tag.excludeTerms.length)}: '
        '${tag.excludeTerms.join(' / ')}';
  }

  Future<void> _deleteTag(
    BuildContext context,
    WidgetRef ref,
    MediaTagDto tag,
  ) async {
    final l10n = AppLocalizations.of(context);
    final prefix = mobile ? 'mobile-media-tag-delete' : 'media-tag-delete';
    await showAppConfigDeleteConfirm(
      context: context,
      title: l10n.mediaTagsDeleteTitle,
      message: l10n.mediaTagsDeleteMessage(tag.name),
      dialogKey: Key('$prefix-dialog-${tag.id}'),
      onDelete: () => ref.read(mediaTagsProvider.notifier).delete(tag.id),
      successToast: l10n.mediaTagsDeleted,
      failureFallback: l10n.mediaTagsDeleteFailed,
    );
  }
}
