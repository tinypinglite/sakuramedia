import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_tag_dto.dart';
import 'package:sakuramedia/features/media/providers/media_tags_provider.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_retag_card.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_rule_editor.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_rule_tester.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';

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
    return mobile ? _buildMobile(context, ref) : _buildDesktop(context, ref);
  }

  Widget _buildDesktop(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(mediaTagsProvider);
    final content = async.hasError
        ? AppSectionError(
            key: const Key('media-tags-error-state'),
            title: l10n.mediaTagsLoadFailedTitle,
            message: apiErrorMessage(
              async.error!,
              fallback: l10n.mediaTagsLoadFailedFallback,
              l10n: l10n,
            ),
            onRetry: () => ref.read(mediaTagsProvider.notifier).reload(),
          )
        : AppSkeletonizer(
            enabled: async.isLoading && async.value == null,
            child: _buildDesktopContent(
              context,
              ref,
              async.value ?? const <MediaTagDto>[],
            ),
          );
    return AppPageRefreshScope(
      onRefresh: () => _refresh(context, ref),
      child: content,
    );
  }

  Widget _buildDesktopContent(
    BuildContext context,
    WidgetRef ref,
    List<MediaTagDto> tags,
  ) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppNoticeCard(
          leadingIcon: Icons.sell_outlined,
          title: l10n.mediaTagsManagementNoticeTitle,
          description: l10n.mediaTagsManagementNoticeDescription,
        ),
        SizedBox(height: spacing.lg),
        if (tags.isEmpty)
          AppEmptyState(message: l10n.mediaTagsEmpty)
        else
          AppSettingsGroup(
            dividerIndent: spacing.lg + spacing.xxl + spacing.md,
            children: [
              for (final tag in tags)
                AppSettingCell(
                  key: Key('media-tag-rule-${tag.id}'),
                  icon: Icons.sell_outlined,
                  title: tag.name,
                  subtitle: _ruleSummary(l10n, tag),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!tag.enabled) ...[
                        AppBadge(
                          label: l10n.mediaTagsDisabledBadge,
                          tone: AppBadgeTone.neutral,
                          size: AppBadgeSize.compact,
                        ),
                        SizedBox(width: spacing.sm),
                      ],
                      Text(
                        l10n.mediaTagsMediaCount(tag.mediaCount),
                        style: context.appText.captionMuted,
                      ),
                      SizedBox(width: spacing.sm),
                      AppSettingInlineActions(
                        editKey: Key('media-tag-edit-${tag.id}'),
                        deleteKey: Key('media-tag-delete-${tag.id}'),
                        onEdit: () => unawaited(
                          showMediaTagRuleEditor(
                            context,
                            mobile: false,
                            initialTag: tag,
                          ),
                        ),
                        onDelete: () => _deleteTag(context, ref, tag),
                      ),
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
              onTap: () =>
                  unawaited(showMediaTagRuleEditor(context, mobile: false)),
            ),
          ],
        ),
        SizedBox(height: spacing.xl),
        const MediaTagRuleTester(),
        SizedBox(height: spacing.lg),
        const MediaTagRetagCard(),
      ],
    );
  }

  Widget _buildMobile(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final async = ref.watch(mediaTagsProvider);
    return ColoredBox(
      key: const Key('mobile-settings-media-tags'),
      color: colors.surfaceCard,
      child: Column(
        children: [
          Expanded(
            child: AppAdaptiveRefreshScrollView(
              onRefresh: () => _refresh(context, ref),
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(top: spacing.md, bottom: spacing.lg),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppNoticeCard(
                          leadingIcon: Icons.sell_outlined,
                          title: l10n.mediaTagsManagementNoticeTitle,
                          description:
                              l10n.mediaTagsManagementNoticeDescription,
                        ),
                        SizedBox(height: spacing.md),
                        _buildMobileList(context, ref, async),
                        SizedBox(height: spacing.lg),
                        const MediaTagRuleTester(),
                        SizedBox(height: spacing.md),
                        const MediaTagRetagCard(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              border: Border(top: BorderSide(color: colors.divider)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: AppButton(
                key: const Key('mobile-media-tag-create-button'),
                label: l10n.mediaTagsAdd,
                variant: AppButtonVariant.primary,
                icon: const Icon(Icons.add_rounded),
                onPressed: () => showMediaTagRuleEditor(context, mobile: true),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileList(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<MediaTagDto>> async,
  ) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    if (async.isLoading && async.value == null) {
      return AppSkeletonizer(
        enabled: true,
        child: Column(
          children: [
            for (var index = 0; index < 3; index++) ...[
              if (index > 0) SizedBox(height: spacing.sm),
              _MobileMediaTagCard(
                tag: MediaTagDto(
                  id: index + 1,
                  name: 'Media tag',
                  includeTerms: const ['4k'],
                  excludeTerms: const [],
                  enabled: true,
                  mediaCount: 12,
                ),
                onTap: () {},
                onMore: () {},
              ),
            ],
          ],
        ),
      );
    }
    if (async.hasError) {
      return AppMobileSectionError(
        key: const Key('mobile-media-tags-error'),
        title: l10n.mediaTagsLoadFailedTitle,
        message: apiErrorMessage(
          async.error!,
          fallback: l10n.mediaTagsLoadFailedFallback,
          l10n: l10n,
        ),
        onRetry: () => ref.read(mediaTagsProvider.notifier).reload(),
        retryButtonKey: const Key('mobile-media-tags-retry'),
      );
    }
    final tags = async.value ?? const <MediaTagDto>[];
    if (tags.isEmpty) {
      return AppContentCard(
        key: const Key('mobile-media-tags-empty'),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xl,
        ),
        child: AppEmptyState(message: l10n.mediaTagsEmpty),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < tags.length; index++) ...[
          if (index > 0) SizedBox(height: spacing.sm),
          _MobileMediaTagCard(
            tag: tags[index],
            onTap: () => showMediaTagRuleEditor(
              context,
              mobile: true,
              initialTag: tags[index],
            ),
            onMore: () => _openMobileActions(context, ref, tags[index]),
          ),
        ],
      ],
    );
  }

  Future<void> _openMobileActions(
    BuildContext context,
    WidgetRef ref,
    MediaTagDto tag,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_MediaTagAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      drawerKey: Key('mobile-media-tag-actions-${tag.id}'),
      title: tag.name,
      items: [
        AppMenuItem(
          key: Key('mobile-media-tag-edit-${tag.id}'),
          value: _MediaTagAction.edit,
          label: l10n.mediaTagsEditTitle,
          icon: Icons.edit_outlined,
        ),
        AppMenuItem(
          key: Key('mobile-media-tag-delete-${tag.id}'),
          value: _MediaTagAction.delete,
          label: l10n.mediaTagsDeleteTitle,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
        ),
      ],
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case _MediaTagAction.edit:
        await showMediaTagRuleEditor(context, mobile: true, initialTag: tag);
      case _MediaTagAction.delete:
        await _deleteTag(context, ref, tag, mobile: true);
    }
  }

  static String _ruleSummary(AppLocalizations l10n, MediaTagDto tag) {
    final include = tag.includeTerms.join(' / ');
    if (tag.excludeTerms.isEmpty) return include;
    return '$include · ${l10n.mediaTagsExcludeSummary(tag.excludeTerms.length)}: '
        '${tag.excludeTerms.join(' / ')}';
  }

  static Future<void> _deleteTag(
    BuildContext context,
    WidgetRef ref,
    MediaTagDto tag, {
    bool mobile = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    final prefix = mobile ? 'mobile-media-tag-delete' : 'media-tag-delete';
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.mediaTagsDeleteTitle,
      message: l10n.mediaTagsDeleteMessage(tag.name),
      confirmLabel: l10n.commonDelete,
      danger: true,
      dialogKey: Key('$prefix-dialog-${tag.id}'),
      confirmKey: Key('$prefix-confirm-${tag.id}'),
      cancelKey: Key('$prefix-cancel-${tag.id}'),
      failureFallback: l10n.mediaTagsDeleteFailed,
      onConfirm: () => ref.read(mediaTagsProvider.notifier).delete(tag.id),
    );
    if (confirmed && context.mounted) {
      showToast(l10n.mediaTagsDeleted, tone: AppToastTone.success);
    }
  }
}

enum _MediaTagAction { edit, delete }

class _MobileMediaTagCard extends StatelessWidget {
  const _MobileMediaTagCard({
    required this.tag,
    required this.onTap,
    required this.onMore,
  });

  final MediaTagDto tag;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final badgeExtent = context.appComponentTokens.iconSizeXl + spacing.md;
    return AppContentCard(
      key: Key('mobile-media-tag-rule-${tag.id}'),
      title: null,
      padding: EdgeInsets.zero,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: AppInteractiveSurface(
                key: Key('mobile-media-tag-rule-body-${tag.id}'),
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.all(spacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: badgeExtent,
                        height: badgeExtent,
                        decoration: BoxDecoration(
                          color: colors.surfaceMuted,
                          borderRadius: context.appRadius.mdBorder,
                        ),
                        child: Icon(
                          Icons.sell_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    tag.name,
                                    style: context.appText.bodyBold,
                                  ),
                                ),
                                if (!tag.enabled) ...[
                                  SizedBox(width: spacing.sm),
                                  AppBadge(
                                    label: l10n.mediaTagsDisabledBadge,
                                    tone: AppBadgeTone.neutral,
                                    size: AppBadgeSize.compact,
                                  ),
                                ],
                              ],
                            ),
                            SizedBox(height: spacing.xs),
                            Text(
                              tag.includeTerms.join(' / '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.appText.caption,
                            ),
                            if (tag.excludeTerms.isNotEmpty) ...[
                              SizedBox(height: spacing.xs),
                              Text(
                                '${l10n.mediaTagsExcludeSummary(tag.excludeTerms.length)}: '
                                '${tag.excludeTerms.join(' / ')}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.appText.captionMuted,
                              ),
                            ],
                            SizedBox(height: spacing.sm),
                            Text(
                              l10n.mediaTagsMediaCount(tag.mediaCount),
                              style: context.appText.captionMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: spacing.sm, right: spacing.sm),
            child: AppIconButton(
              key: Key('mobile-media-tag-more-${tag.id}'),
              tooltip: l10n.mediaTagsMoreActions,
              backgroundColor: colors.surfaceMuted,
              borderColor: colors.borderSubtle,
              icon: const Icon(Icons.more_horiz_rounded),
              onPressed: onMore,
            ),
          ),
        ],
      ),
    );
  }
}
