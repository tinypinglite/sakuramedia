import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/media/providers/media_import_providers.dart';
import 'package:sakuramedia/features/media/widgets/directory_picker_dialog.dart';
import 'package:sakuramedia/features/media/widgets/import_task_sections.dart';
import 'package:sakuramedia/features/videos/widgets/video_import_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 媒体导入入口：创建手动导入任务，并在下方展示设计理念与进行中/历史导入记录。
class MediaImportPage extends ConsumerStatefulWidget {
  const MediaImportPage({
    super.key,
    this.scrollController,
    this.registerPageRefresh = true,
  });

  final ScrollController? scrollController;
  final bool registerPageRefresh;

  @override
  ConsumerState<MediaImportPage> createState() => _MediaImportPageState();
}

enum _ImportTab { javMovie, video }

class _MediaImportPageState extends ConsumerState<MediaImportPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isCreating = false;
  _ImportTab? _submittingKind;
  bool _philosophyExpanded = false;
  bool? _isPageVisible;

  MediaImportHistory get _historyNotifier =>
      ref.read(mediaImportHistoryProvider.notifier);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _ImportTab.values.length,
      vsync: this,
    )..addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.valuesOf(context).enabled;
    if (_isPageVisible == isVisible) return;
    _isPageVisible = isVisible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isPageVisible != isVisible) return;
      if (isVisible) {
        unawaited(_historyNotifier.resumePolling());
      } else {
        _historyNotifier.pausePolling();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  _ImportTab get _activeTab => _ImportTab.values[_tabController.index];

  Future<void> _createImportFor(_ImportTab kind) async {
    if (_isCreating) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isCreating = true);
    try {
      final int taskRunId;
      final String toastMessage;
      switch (kind) {
        case _ImportTab.javMovie:
          final request = await showDirectoryPickerDialog(context);
          if (request == null || !mounted) return;
          setState(() => _submittingKind = _ImportTab.javMovie);
          final accepted = await ref
              .read(mediaImportApiProvider)
              .createImport(
                mediaKind: 'jav',
                libraryId: request.libraryId,
                source: request.source,
                sourceDisposition: request.sourceDisposition,
              );
          taskRunId = accepted.taskRunId;
          toastMessage = l10n.mediaImportTaskSubmitted(taskRunId);
        case _ImportTab.video:
          final request = await showVideoImportDialog(context);
          if (request == null || !mounted) return;
          setState(() => _submittingKind = _ImportTab.video);
          final accepted = await ref
              .read(mediaImportApiProvider)
              .createImport(
                mediaKind: 'video',
                libraryId: request.libraryId,
                source: request.source,
                sourceDisposition: request.sourceDisposition,
                collectionId: request.collectionId,
              );
          taskRunId = accepted.taskRunId;
          toastMessage = l10n.mediaImportVideoTaskSubmitted(taskRunId);
      }
      if (!mounted) return;
      showToast(toastMessage, tone: AppToastTone.success);
      await _historyNotifier.refresh();
    } catch (error) {
      if (mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.mediaImportSubmitFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
          _submittingKind = null;
        });
      }
    }
  }

  String _title(AppLocalizations l10n) => switch (_activeTab) {
    _ImportTab.javMovie => l10n.mediaImportTitleJav,
    _ImportTab.video => l10n.mediaImportTitleVideo,
  };

  String _description(AppLocalizations l10n) => switch (_activeTab) {
    _ImportTab.javMovie => l10n.mediaImportDescriptionJav,
    _ImportTab.video => l10n.mediaImportDescriptionVideo,
  };

  Widget _buildMobileCreateButton(AppLocalizations l10n) => AppButton(
    key: const Key('media-import-create-button'),
    label: l10n.mediaImportCreateAction,
    variant: AppButtonVariant.primary,
    isLoading: _submittingKind != null,
    icon: const Icon(Icons.drive_folder_upload_outlined),
    onPressed: _isCreating ? null : () => _createImportFor(_activeTab),
  );

  Widget _buildDesktopImportCards(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final spacing = context.appSpacing;
    final javCard = _DesktopImportEntryCard(
      title: l10n.mediaImportTitleJav,
      description: l10n.mediaImportDescriptionJav,
      buttonKey: const Key('media-import-create-jav-button'),
      buttonLabel: l10n.mediaImportJavAction,
      buttonIcon: Icons.drive_folder_upload_outlined,
      variant: AppButtonVariant.primary,
      isLoading: _submittingKind == _ImportTab.javMovie,
      enabled: !_isCreating,
      onPressed: () => _createImportFor(_ImportTab.javMovie),
    );
    final videoCard = _DesktopImportEntryCard(
      title: l10n.mediaImportTitleVideo,
      description: l10n.mediaImportDescriptionVideo,
      buttonKey: const Key('media-import-create-video-button'),
      buttonLabel: l10n.mediaImportVideoAction,
      buttonIcon: Icons.video_call_outlined,
      variant: AppButtonVariant.secondary,
      isLoading: _submittingKind == _ImportTab.video,
      enabled: !_isCreating,
      onPressed: () => _createImportFor(_ImportTab.video),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 640) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              javCard,
              SizedBox(height: spacing.md),
              videoCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: javCard),
              SizedBox(width: spacing.lg),
              Expanded(child: videoCard),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDesktopPhilosophyNotice(AppLocalizations l10n, {bool collapsible = false}) =>
      AppNoticeCard(
        key: const Key('media-import-philosophy-notice'),
        leadingIcon: Icons.lightbulb_outline_rounded,
        title: l10n.mediaImportPhilosophyTitle,
        description: l10n.mediaImportPhilosophyDescription,
        actions: collapsible
            ? <Widget>[
                AppTextButton(
                  key: const Key('media-import-philosophy-toggle'),
                  label: l10n.mediaImportPhilosophyCollapse,
                  size: AppTextButtonSize.xSmall,
                  trailingIcon: const Icon(Icons.expand_less_rounded),
                  onPressed: () => setState(() => _philosophyExpanded = false),
                ),
              ]
            : const <Widget>[],
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final hasImportRecords =
        !isMobile &&
        ref.watch(
          mediaImportHistoryProvider.select(
            (async) => async.value?.paged.items.isNotEmpty ?? false,
          ),
        );

    final slivers = isMobile
        ? <Widget>[
            SliverToBoxAdapter(
              child: AppTabBar(
                controller: _tabController,
                tabs: [
                  Tab(
                    key: const Key('media-import-tab-jav'),
                    text: l10n.mediaImportTabJav,
                  ),
                  Tab(
                    key: const Key('media-import-tab-video'),
                    text: l10n.mediaImportTabVideo,
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
            SliverToBoxAdapter(
              child: AppContentCard(
                title: _title(l10n),
                titleStyle: context.appText.subtitle,
                child: Text(
                  _description(l10n),
                  style: context.appText.bodySoft,
                ),
              ),
            ),
            const SliverToBoxAdapter(child: ImportActiveTasksSection()),
            SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
            SliverToBoxAdapter(
              child: AppNoticeCard(
                key: const Key('media-import-philosophy-notice'),
                leadingIcon: Icons.lightbulb_outline_rounded,
                title: l10n.mediaImportPhilosophyTitle,
                description: l10n.mediaImportPhilosophyDescription,
              ),
            ),
            const SliverToBoxAdapter(child: ImportHistorySection(isMobile: true)),
            SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
          ]
        : <Widget>[
            SliverToBoxAdapter(
              child: _buildDesktopImportCards(context, l10n),
            ),
            const SliverToBoxAdapter(child: ImportActiveTasksSection()),
            if (!hasImportRecords) ...[
              SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
              SliverToBoxAdapter(
                child: _buildDesktopPhilosophyNotice(l10n),
              ),
            ],
            const SliverToBoxAdapter(
              child: ImportHistorySection(isMobile: false),
            ),
            if (hasImportRecords) ...[
              SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
              SliverToBoxAdapter(
                child: _philosophyExpanded
                    ? _buildDesktopPhilosophyNotice(l10n, collapsible: true)
                    : _DesktopCollapsedPhilosophyBar(
                        title: l10n.mediaImportPhilosophyTitle,
                        expandLabel: l10n.mediaImportPhilosophyExpand,
                        onExpand: () =>
                            setState(() => _philosophyExpanded = true),
                      ),
              ),
            ],
            SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
          ];

    final pagedScroll = AppPagedLoadMoreScope(
      canLoadMore: () =>
          ref.read(mediaImportHistoryProvider).value?.canAutoLoadMore ?? false,
      onLoadMore: _historyNotifier.loadMore,
      child: isMobile
          ? AppAdaptiveRefreshScrollView(
              key: const Key('media-import-page'),
              onRefresh: _historyNotifier.refresh,
              slivers: slivers,
            )
          : CustomScrollView(
              key: const Key('media-import-page'),
              controller: widget.scrollController,
              slivers: <Widget>[...slivers, ...bottomSafeAreaSliver(context)],
            ),
    );

    final body = widget.registerPageRefresh
        ? AppPageRefreshScope(
            onRefresh: _historyNotifier.refresh,
            child: pagedScroll,
          )
        : pagedScroll;

    if (!isMobile) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: body,
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(top: spacing.lg),
            child: _buildMobileCreateButton(l10n),
          ),
        ),
      ],
    );
  }
}

class _DesktopImportEntryCard extends StatelessWidget {
  const _DesktopImportEntryCard({
    required this.title,
    required this.description,
    required this.buttonKey,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.variant,
    required this.isLoading,
    required this.enabled,
    required this.onPressed,
  });

  final String title;
  final String description;
  final Key buttonKey;
  final String buttonLabel;
  final IconData buttonIcon;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppContentCard(
      title: title,
      titleStyle: context.appText.bodyBold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(description, style: context.appText.caption),
          SizedBox(height: context.appSpacing.lg),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              key: buttonKey,
              label: buttonLabel,
              variant: variant,
              size: AppButtonSize.small,
              isLoading: isLoading,
              icon: Icon(buttonIcon),
              onPressed: enabled ? onPressed : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopCollapsedPhilosophyBar extends StatelessWidget {
  const _DesktopCollapsedPhilosophyBar({
    required this.title,
    required this.expandLabel,
    required this.onExpand,
  });

  final String title;
  final String expandLabel;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.noticeSurface,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            size: context.appComponentTokens.iconSizeSm,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.caption,
            ),
          ),
          SizedBox(width: spacing.sm),
          AppTextButton(
            key: const Key('media-import-philosophy-toggle'),
            label: expandLabel,
            size: AppTextButtonSize.xSmall,
            emphasis: AppTextButtonEmphasis.secondary,
            trailingIcon: const Icon(Icons.expand_more_rounded),
            onPressed: onExpand,
          ),
        ],
      ),
    );
  }
}
