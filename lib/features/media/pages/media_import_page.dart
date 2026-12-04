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
  const MediaImportPage({super.key});

  @override
  ConsumerState<MediaImportPage> createState() => _MediaImportPageState();
}

enum _ImportTab { javMovie, video }

class _MediaImportPageState extends ConsumerState<MediaImportPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isCreating = false;
  bool _isSubmitting = false;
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

  Future<void> _createImport() async {
    if (_isCreating) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isCreating = true);
    try {
      final int taskRunId;
      final String toastMessage;
      switch (_activeTab) {
        case _ImportTab.javMovie:
          final request = await showDirectoryPickerDialog(context);
          if (request == null || !mounted) return;
          setState(() => _isSubmitting = true);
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
          setState(() => _isSubmitting = true);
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
          _isSubmitting = false;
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

  Widget _buildCreateButton(AppLocalizations l10n) => AppButton(
    key: const Key('media-import-create-button'),
    label: l10n.mediaImportCreateAction,
    variant: AppButtonVariant.primary,
    isLoading: _isSubmitting,
    icon: const Icon(Icons.drive_folder_upload_outlined),
    onPressed: _isCreating ? null : _createImport,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final description = Text(
      _description(l10n),
      style: isMobile ? context.appText.bodySoft : context.appText.caption,
    );

    final slivers = <Widget>[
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
          titleStyle: isMobile
              ? context.appText.subtitle
              : context.appText.bodyBold,
          child: isMobile
              ? description
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: description),
                    SizedBox(width: spacing.lg),
                    _buildCreateButton(l10n),
                  ],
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
      SliverToBoxAdapter(child: ImportHistorySection(isMobile: isMobile)),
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
              slivers: <Widget>[...slivers, ...bottomSafeAreaSliver(context)],
            ),
    );

    final body = AppPageRefreshScope(
      onRefresh: _historyNotifier.refresh,
      child: pagedScroll,
    );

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
            child: _buildCreateButton(l10n),
          ),
        ),
      ],
    );
  }
}
