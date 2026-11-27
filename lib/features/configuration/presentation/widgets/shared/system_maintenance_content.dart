import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/mobile/mobile_config_widgets.dart';
import 'package:sakuramedia/features/configuration/presentation/widgets/shared/system_log_export_card.dart';
import 'package:sakuramedia/features/status/data/status_dto.dart';
import 'package:sakuramedia/features/status/presentation/status_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

enum SystemMaintenanceContentVariant { desktop, mobile }

class SystemMaintenanceContent extends ConsumerStatefulWidget {
  const SystemMaintenanceContent({
    super.key,
    required this.active,
    this.variant = SystemMaintenanceContentVariant.desktop,
  });

  final bool active;
  final SystemMaintenanceContentVariant variant;

  @override
  ConsumerState<SystemMaintenanceContent> createState() =>
      _SystemMaintenanceContentState();
}

class _SystemMaintenanceContentState
    extends ConsumerState<SystemMaintenanceContent> {
  StatusImageSearchDto? _imageSearchStatus;
  String? _errorMessage;
  bool _isLoading = false;
  String? _submittingTaskKey;

  bool get _isMobile =>
      widget.variant == SystemMaintenanceContentVariant.mobile;

  String get _platformPrefix => _isMobile ? 'mobile' : 'configuration';

  @override
  void initState() {
    super.initState();
    if (widget.active) unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant SystemMaintenanceContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) unawaited(_load());
  }

  Future<void> _load() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final status = await ref.read(statusApiProvider).getImageSearchStatus();
      if (!mounted) return;
      setState(() => _imageSearchStatus = status);
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.systemMaintenanceImageSearchLoadFailedFallback,
          l10n: l10n,
        );
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final content = _buildContent(context);
    if (_isMobile) {
      return ColoredBox(
        key: const Key('mobile-settings-system-maintenance'),
        color: context.appColors.surfaceCard,
        child: MobileConfigRefreshBody(onRefresh: _load, child: content),
      );
    }
    return AppPageRefreshScope(onRefresh: _load, child: content);
  }

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tasks = <_MaintenanceTaskSpec>[
      (
        taskKey: 'tag_name_normalize',
        title: l10n.systemMaintenanceTagNameNormalizeTitle,
        description: l10n.systemMaintenanceTagNameNormalizeDescription,
        successMessage: l10n.systemMaintenanceTagNameNormalizeSuccess,
        confirmTitle: l10n.systemMaintenanceTagNameNormalizeConfirmTitle,
        confirmMessage: l10n.systemMaintenanceTagNameNormalizeConfirmMessage,
      ),
      (
        taskKey: 'media_video_info_backfill',
        title: l10n.systemMaintenanceMediaInfoBackfillTitle,
        description: l10n.systemMaintenanceMediaInfoBackfillDescription,
        successMessage: l10n.systemMaintenanceMediaInfoBackfillSuccess,
        confirmTitle: null,
        confirmMessage: null,
      ),
      (
        taskKey: 'media_file_hash_backfill',
        title: l10n.systemMaintenanceFileHashBackfillTitle,
        description: l10n.systemMaintenanceFileHashBackfillDescription,
        successMessage: l10n.systemMaintenanceFileHashBackfillSuccess,
        confirmTitle: null,
        confirmMessage: null,
      ),
      (
        taskKey: 'media_thumbnail_pack_backfill',
        title: l10n.systemMaintenanceThumbnailPackTitle,
        description: l10n.systemMaintenanceThumbnailPackDescription,
        successMessage: l10n.systemMaintenanceThumbnailPackSuccess,
        confirmTitle: null,
        confirmMessage: null,
      ),
      (
        taskKey: 'movie_asset_pack_backfill',
        title: l10n.systemMaintenanceMovieAssetPackTitle,
        description: l10n.systemMaintenanceMovieAssetPackDescription,
        successMessage: l10n.systemMaintenanceMovieAssetPackSuccess,
        confirmTitle: null,
        confirmMessage: null,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SystemLogExportCard(isMobile: _isMobile),
        SizedBox(height: spacing.xl),
        _buildImageSearchSection(context),
        for (final task in tasks) ...[
          SizedBox(height: spacing.xl),
          _buildMaintenanceTaskCard(context, task),
        ],
      ],
    );
  }

  Widget _buildImageSearchSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = _imageSearchStatus;
    if (status == null && _errorMessage != null) {
      if (_isMobile) {
        return AppMobileSectionError(
          key: const Key('mobile-system-maintenance-error-state'),
          title: l10n.systemMaintenanceImageSearchLoadFailed,
          message: _errorMessage!,
          onRetry: _load,
          retryButtonKey: const Key('mobile-system-maintenance-retry-button'),
        );
      }
      return AppSectionError(
        title: l10n.systemMaintenanceImageSearchLoadFailed,
        message: _errorMessage!,
        onRetry: _load,
      );
    }

    final isLoading = status == null;
    final displayStatus = status ?? imageSearchStatusPlaceholder();
    final card = AppContentCard(
      key: isLoading
          ? null
          : Key('$_platformPrefix-system-maintenance-image-search-card'),
      title: l10n.systemMaintenanceImageSearchTitle,
      child: _buildImageSearchCardBody(context, displayStatus),
    );
    if (!isLoading) return card;
    return AppSkeletonizer(
      key: _isMobile
          ? const Key('mobile-system-maintenance-loading-state')
          : null,
      enabled: true,
      child: card,
    );
  }

  Widget _buildImageSearchCardBody(
    BuildContext context,
    StatusImageSearchDto status,
  ) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final requiresRebuild = status.indexSpace.requiresRebuild;
    final isRebuilding = status.indexSpace.isRebuilding;
    final showWarning = requiresRebuild && !isRebuilding;
    final messageText = Text(
      _buildImageSearchMessage(l10n, status),
      style: showWarning
          ? context.appText.body.copyWith(color: context.appTextPalette.warning)
          : context.appText.bodySoft,
    );
    final actionLabel = _imageSearchStatus?.enabled == false
        ? l10n.systemMaintenanceDisabled
        : isRebuilding
        ? l10n.systemMaintenanceRebuilding
        : requiresRebuild
        ? l10n.systemMaintenanceRebuildNow
        : l10n.systemMaintenanceRebuildIndex;
    final button = AppButton(
      key: Key('$_platformPrefix-system-maintenance-image-search-reset'),
      label: actionLabel,
      variant: _isMobile ? AppButtonVariant.danger : AppButtonVariant.primary,
      onPressed: isRebuilding || _imageSearchStatus?.enabled != true
          ? null
          : _confirmImageSearchReset,
    );

    if (_isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          messageText,
          SizedBox(height: spacing.lg),
          if (showWarning) ...[
            Container(
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: context.appColors.warningSurface,
                borderRadius: context.appRadius.mdBorder,
              ),
              child: Text(
                l10n.systemMaintenanceRebuildNotice,
                style: context.appText.captionWarning,
              ),
            ),
            SizedBox(height: spacing.md),
          ],
          SizedBox(width: double.infinity, child: button),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: messageText),
        SizedBox(width: spacing.lg),
        button,
      ],
    );
  }

  Widget _buildMaintenanceTaskCard(
    BuildContext context,
    _MaintenanceTaskSpec task,
  ) {
    final l10n = AppLocalizations.of(context);
    final isSubmitting = _submittingTaskKey == task.taskKey;
    final button = AppButton(
      key: Key('$_platformPrefix-system-maintenance-${task.taskKey}-run'),
      label: isSubmitting
          ? l10n.systemMaintenanceSubmit
          : l10n.systemMaintenanceRunNow,
      variant: AppButtonVariant.primary,
      size: _isMobile ? AppButtonSize.medium : AppButtonSize.small,
      isLoading: isSubmitting,
      onPressed: _submittingTaskKey != null
          ? null
          : () => unawaited(_triggerTask(task)),
    );
    final descriptionText = Text(
      task.description,
      style: context.appText.bodySoft,
    );

    return AppContentCard(
      key: Key('$_platformPrefix-system-maintenance-${task.taskKey}-card'),
      title: task.title,
      child: _isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                descriptionText,
                SizedBox(height: context.appSpacing.lg),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(child: descriptionText),
                SizedBox(width: context.appSpacing.lg),
                button,
              ],
            ),
    );
  }

  Future<void> _triggerTask(_MaintenanceTaskSpec task) async {
    if (task.confirmTitle != null && task.confirmMessage != null) {
      final confirmed = await showAppConfirmDialog(
        context,
        title: task.confirmTitle!,
        message: task.confirmMessage!,
        danger: true,
      );
      if (!confirmed || !mounted) return;
    }
    if (_submittingTaskKey != null) return;
    setState(() => _submittingTaskKey = task.taskKey);
    try {
      await ref.read(activityApiProvider).triggerJob(taskKey: task.taskKey);
      if (mounted) {
        showToast(task.successMessage, tone: AppToastTone.success);
      }
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException &&
          error.statusCode == 409 &&
          error.error?.code == 'task_conflict') {
        showToast(
          AppLocalizations.of(context).systemMaintenanceTaskRunning,
          tone: AppToastTone.info,
        );
      } else {
        final l10n = AppLocalizations.of(context);
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.systemMaintenanceSubmitFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted && _submittingTaskKey == task.taskKey) {
        setState(() => _submittingTaskKey = null);
      }
    }
  }

  String _buildImageSearchMessage(
    AppLocalizations l10n,
    StatusImageSearchDto status,
  ) {
    if (!status.enabled) {
      return l10n.systemMaintenanceImageSearchDisabledMessage;
    }
    final indexSpace = status.indexSpace;
    if (indexSpace.isRebuilding) {
      return l10n.systemMaintenanceImageSearchRebuildingMessage;
    }
    if (indexSpace.requiresRebuild) {
      if (indexSpace.indexedSpaceId == null) {
        return l10n.systemMaintenanceImageSearchSpaceUnknownMessage;
      }
      return l10n.systemMaintenanceImageSearchSpaceChangedMessage(
        indexSpace.indexedSpaceId!,
        indexSpace.currentSpaceId ?? l10n.commonUnknown,
      );
    }
    return l10n.systemMaintenanceImageSearchRebuildHint;
  }

  Future<void> _confirmImageSearchReset() async {
    final status = _imageSearchStatus;
    if (status == null || !status.enabled || status.indexSpace.isRebuilding) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final dialogPrefix = _isMobile
        ? 'mobile-system-maintenance-image-search-reset-confirm'
        : 'configuration-image-search-reset-confirm';
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.systemMaintenanceRebuildDialogTitle,
      message: l10n.systemMaintenanceRebuildDialogMessage(
        _buildImageSearchMessage(l10n, status),
      ),
      confirmLabel: l10n.systemMaintenanceRebuildIndex,
      danger: true,
      dialogKey: Key('$dialogPrefix-dialog'),
      confirmKey: Key(dialogPrefix),
      cancelKey: Key(
        _isMobile
            ? 'mobile-system-maintenance-image-search-reset-cancel'
            : 'configuration-image-search-reset-cancel',
      ),
      onConfirm: () => ref.read(statusApiProvider).resetImageSearch(),
      failureFallback: l10n.systemMaintenanceRebuildFailed,
    );
    if (!confirmed || !mounted) return;
    await _load();
    if (mounted) {
      showToast(l10n.systemMaintenanceRebuildStarted, tone: AppToastTone.info);
    }
  }
}

typedef _MaintenanceTaskSpec = ({
  String taskKey,
  String title,
  String description,
  String successMessage,
  String? confirmTitle,
  String? confirmMessage,
});
