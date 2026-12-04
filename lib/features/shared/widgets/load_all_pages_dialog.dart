import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';

typedef LoadAllPagesRunner =
    Future<LoadAllPagesResult> Function({
      required void Function(LoadAllPagesProgress progress) onProgress,
      required bool Function() isCancelled,
    });

/// 打开「加载全部」进度弹窗：逐页显示加载进度与日志，支持停止后保留已加载数据、
/// 断点继续及失败重试。
Future<LoadAllPagesResult?> showLoadAllPagesDialog(
  BuildContext context, {
  required String title,
  required int initialLoadedCount,
  required int initialTotal,
  required LoadAllPagesRunner run,
}) {
  return showAppDialog<LoadAllPagesResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _LoadAllPagesDialog(
      title: title,
      initialLoadedCount: initialLoadedCount,
      initialTotal: initialTotal,
      run: run,
    ),
  );
}

enum _LoadAllPhase { running, cancelling, completed, stopped, failed }

class _LoadAllPagesDialog extends StatefulWidget {
  const _LoadAllPagesDialog({
    required this.title,
    required this.initialLoadedCount,
    required this.initialTotal,
    required this.run,
  });

  final String title;
  final int initialLoadedCount;
  final int initialTotal;
  final LoadAllPagesRunner run;

  @override
  State<_LoadAllPagesDialog> createState() => _LoadAllPagesDialogState();
}

class _LoadAllPagesDialogState extends State<_LoadAllPagesDialog> {
  final ScrollController _logScrollController = ScrollController();
  final List<({String message, bool isError})> _logs = [];

  _LoadAllPhase _phase = _LoadAllPhase.running;
  late int _loadedCount = widget.initialLoadedCount;
  late int _total = widget.initialTotal;
  int _currentPage = 0;
  int _totalPages = 0;
  bool _cancelRequested = false;
  bool _hasStartedOnce = false;
  LoadAllPagesResult? _lastResult;

  bool get _isBusy =>
      _phase == _LoadAllPhase.running || _phase == _LoadAllPhase.cancelling;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    _logScrollController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _phase = _LoadAllPhase.running;
      _cancelRequested = false;
      _logs.add((
        message: _hasStartedOnce
            ? l10n.sharedLoadAllLogResume(_loadedCount, _total)
            : l10n.sharedLoadAllLogStart(_loadedCount, _total),
        isError: false,
      ));
      _hasStartedOnce = true;
    });
    _scrollLogsToBottom();

    late final LoadAllPagesResult result;
    try {
      result = await widget.run(
        onProgress: _handleProgress,
        isCancelled: () => _cancelRequested || !mounted,
      );
    } catch (error) {
      result = LoadAllPagesResult(
        status: LoadAllPagesStatus.failed,
        loadedCount: _loadedCount,
        total: _total,
        failedPage: _currentPage + 1,
        error: error,
      );
    }

    if (!mounted) return;
    switch (result.status) {
      case LoadAllPagesStatus.superseded:
        Navigator.of(context).pop(result);
        return;
      case LoadAllPagesStatus.completed:
        setState(() {
          _lastResult = result;
          _loadedCount = result.loadedCount;
          _total = result.total;
          _phase = _LoadAllPhase.completed;
          _logs.add((
            message: l10n.sharedLoadAllLogCompleted(result.loadedCount),
            isError: false,
          ));
        });
      case LoadAllPagesStatus.cancelled:
        setState(() {
          _lastResult = result;
          _loadedCount = result.loadedCount;
          _total = result.total;
          _phase = _LoadAllPhase.stopped;
          _logs.add((
            message: l10n.sharedLoadAllLogStopped(
              result.loadedCount,
              result.total,
            ),
            isError: false,
          ));
        });
      case LoadAllPagesStatus.failed:
        final errorText = apiErrorMessage(
          result.error ?? StateError('load_all_failed'),
          fallback: l10n.errorLoadMoreFailed,
          l10n: l10n,
        );
        setState(() {
          _lastResult = result;
          _loadedCount = result.loadedCount;
          _total = result.total;
          _phase = _LoadAllPhase.failed;
          _logs.add((
            message: l10n.sharedLoadAllLogFailed(
              result.failedPage ?? (_currentPage + 1),
              errorText,
            ),
            isError: true,
          ));
        });
    }
    _scrollLogsToBottom();
  }

  void _handleProgress(LoadAllPagesProgress progress) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = progress.skippedDuplicates > 0
        ? l10n.sharedLoadAllLogPageWithDedup(
            progress.page,
            progress.totalPages,
            progress.addedCount,
            progress.skippedDuplicates,
            progress.loadedCount,
            progress.total,
          )
        : l10n.sharedLoadAllLogPage(
            progress.page,
            progress.totalPages,
            progress.addedCount,
            progress.loadedCount,
            progress.total,
          );
    setState(() {
      _currentPage = progress.page;
      _totalPages = progress.totalPages;
      _loadedCount = progress.loadedCount;
      _total = progress.total;
      _logs.add((message: message, isError: false));
    });
    _scrollLogsToBottom();
  }

  void _scrollLogsToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_logScrollController.hasClients) return;
      _logScrollController.jumpTo(
        _logScrollController.position.maxScrollExtent,
      );
    });
  }

  void _requestCancel() {
    if (_phase != _LoadAllPhase.running) return;
    setState(() {
      _cancelRequested = true;
      _phase = _LoadAllPhase.cancelling;
    });
  }

  void _close() {
    Navigator.of(context).pop(_lastResult);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final progressValue = _total > 0
        ? (_loadedCount / _total).clamp(0.0, 1.0)
        : (_phase == _LoadAllPhase.completed ? 1.0 : null);
    final summary = _totalPages > 0
        ? l10n.sharedLoadAllProgressSummary(
            _loadedCount,
            _total,
            _currentPage,
            _totalPages,
          )
        : l10n.sharedLoadAllProgressCountOnly(_loadedCount, _total);

    return PopScope(
      canPop: !_isBusy,
      child: AppDesktopDialog(
        constraints: BoxConstraints(
          maxWidth: context.appLayoutTokens.dialogWidthSm,
        ),
        showCloseButton: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: context.appText.subtitle),
            SizedBox(height: spacing.md),
            ClipRRect(
              borderRadius: context.appRadius.smBorder,
              child: LinearProgressIndicator(
                value: progressValue,
                minHeight: 6,
                backgroundColor: colors.surfaceMuted,
              ),
            ),
            SizedBox(height: spacing.sm),
            Text(summary, style: context.appText.captionMuted),
            SizedBox(height: spacing.md),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: context.appRadius.smBorder,
                border: Border.all(color: colors.borderSubtle),
              ),
              child: SizedBox(
                height: 168,
                child: ListView.separated(
                  controller: _logScrollController,
                  padding: EdgeInsets.all(spacing.sm),
                  itemCount: _logs.length,
                  separatorBuilder: (_, _) => SizedBox(height: spacing.xs),
                  itemBuilder: (context, index) {
                    final entry = _logs[index];
                    return Text(
                      entry.message,
                      style: entry.isError
                          ? context.appText.captionError
                          : context.appText.caption,
                    );
                  },
                ),
              ),
            ),
            SizedBox(height: spacing.lg),
            _buildActions(l10n, spacing),
          ],
        ),
      ),
    );
  }

  Widget _buildActions(AppLocalizations l10n, AppSpacing spacing) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: switch (_phase) {
        _LoadAllPhase.running => [
          AppButton(
            label: l10n.sharedLoadAllStop,
            size: AppButtonSize.small,
            onPressed: _requestCancel,
          ),
        ],
        _LoadAllPhase.cancelling => [
          AppButton(
            label: l10n.sharedLoadAllStopping,
            size: AppButtonSize.small,
            isLoading: true,
            onPressed: null,
          ),
        ],
        _LoadAllPhase.completed => [
          AppButton(
            label: l10n.commonDone,
            size: AppButtonSize.small,
            variant: AppButtonVariant.primary,
            onPressed: _close,
          ),
        ],
        _LoadAllPhase.stopped => [
          AppButton(
            label: l10n.baseClose,
            size: AppButtonSize.small,
            onPressed: _close,
          ),
          SizedBox(width: spacing.sm),
          AppButton(
            label: l10n.sharedLoadAllContinue,
            size: AppButtonSize.small,
            variant: AppButtonVariant.primary,
            onPressed: _start,
          ),
        ],
        _LoadAllPhase.failed => [
          AppButton(
            label: l10n.baseClose,
            size: AppButtonSize.small,
            onPressed: _close,
          ),
          SizedBox(width: spacing.sm),
          AppButton(
            label: l10n.sharedLoadAllRetryContinue,
            size: AppButtonSize.small,
            variant: AppButtonVariant.primary,
            onPressed: _start,
          ),
        ],
      },
    );
  }
}
