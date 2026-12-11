import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';

class PickedConnectionDirectory {
  const PickedConnectionDirectory({
    required this.rootRef,
    required this.displayPath,
  });

  final Map<String, dynamic> rootRef;
  final String displayPath;
}

Future<PickedConnectionDirectory?> showConnectionDirectoryPicker(
  BuildContext context, {
  required int connectionId,
  required String connectionName,
  String? rootDisplayPath,
}) {
  return showAppAdaptiveModal<PickedConnectionDirectory>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) => _ConnectionDirectoryPicker(
      connectionId: connectionId,
      connectionName: connectionName,
      rootDisplayPath: rootDisplayPath,
    ),
  );
}

class _PathNode {
  const _PathNode({required this.label, required this.parentRef});

  final String label;
  final Map<String, dynamic>? parentRef;
}

class _ConnectionDirectoryPicker extends ConsumerStatefulWidget {
  const _ConnectionDirectoryPicker({
    required this.connectionId,
    required this.connectionName,
    this.rootDisplayPath,
  });

  final int connectionId;
  final String connectionName;
  final String? rootDisplayPath;

  @override
  ConsumerState<_ConnectionDirectoryPicker> createState() =>
      _ConnectionDirectoryPickerState();
}

class _ConnectionDirectoryPickerState
    extends ConsumerState<_ConnectionDirectoryPicker> {
  final List<_PathNode> _stack = <_PathNode>[];
  List<ImportBrowseEntryDto> _entries = const <ImportBrowseEntryDto>[];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _loadMoreError;
  int _browseGeneration = 0;

  @override
  void initState() {
    super.initState();
    _stack.add(_PathNode(label: widget.connectionName, parentRef: null));
    _loadCurrent();
  }

  @override
  void dispose() {
    _browseGeneration += 1;
    super.dispose();
  }

  bool get _hasExplicitRootPath =>
      widget.rootDisplayPath != null &&
      widget.rootDisplayPath!.trim().isNotEmpty;

  String get _currentDisplayPath {
    if (_stack.length <= 1) {
      return _hasExplicitRootPath ? widget.rootDisplayPath!.trim() : '/';
    }
    final lastPath = _stack.last.parentRef?['path'];
    if (lastPath is String && lastPath.isNotEmpty) return lastPath;
    final segments = _stack.skip(1).map((n) => n.label).join('/');
    return '/$segments';
  }

  Future<void> _loadCurrent() async {
    final generation = ++_browseGeneration;
    final parentRef = _stack.last.parentRef;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _loadMoreError = null;
      _entries = const <ImportBrowseEntryDto>[];
      _nextCursor = null;
    });
    try {
      final collected = <ImportBrowseEntryDto>[];
      String? cursor;
      var pageCount = 0;
      do {
        final res = await ref
            .read(storageConnectionsApiProvider)
            .browseConnection(
              connectionId: widget.connectionId,
              parentRef: parentRef,
              cursor: cursor,
            );
        if (!mounted || generation != _browseGeneration) return;
        collected.addAll(
          res.entries.where(
            (entry) => entry.entryType == ImportBrowseEntryType.directory,
          ),
        );
        cursor = res.nextCursor;
        pageCount += 1;
      } while (collected.isEmpty && cursor != null && pageCount < 10);
      if (!mounted || generation != _browseGeneration) return;
      setState(() {
        _entries = collected;
        _nextCursor = cursor;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _browseGeneration) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _error = apiErrorMessage(
          error,
          fallback: l10n.storageConnectionLoadFailed,
          l10n: l10n,
        );
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _nextCursor == null) return;
    final generation = _browseGeneration;
    final parentRef = _stack.last.parentRef;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final added = <ImportBrowseEntryDto>[];
      String? cursor = _nextCursor;
      var pageCount = 0;
      do {
        final res = await ref
            .read(storageConnectionsApiProvider)
            .browseConnection(
              connectionId: widget.connectionId,
              parentRef: parentRef,
              cursor: cursor,
            );
        if (!mounted || generation != _browseGeneration) return;
        added.addAll(
          res.entries.where(
            (entry) => entry.entryType == ImportBrowseEntryType.directory,
          ),
        );
        cursor = res.nextCursor;
        pageCount += 1;
      } while (added.isEmpty && cursor != null && pageCount < 10);
      if (!mounted || generation != _browseGeneration) return;
      setState(() {
        _entries = <ImportBrowseEntryDto>[..._entries, ...added];
        _nextCursor = cursor;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _browseGeneration) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _loadMoreError = apiErrorMessage(
          error,
          fallback: l10n.storageConnectionLoadFailed,
          l10n: l10n,
        );
        _loadingMore = false;
      });
    }
  }

  void _enter(ImportBrowseEntryDto dir) {
    _stack.add(_PathNode(label: dir.name, parentRef: dir.sourceRef));
    _loadCurrent();
  }

  void _popTo(int index) {
    if (index >= _stack.length - 1) return;
    _stack.removeRange(index + 1, _stack.length);
    _loadCurrent();
  }

  void _selectDirectory(ImportBrowseEntryDto dir) {
    final explicitPath = dir.sourceRef['path'];
    final prefix = _stack.length <= 1 ? '' : _currentDisplayPath;
    Navigator.of(context).pop(
      PickedConnectionDirectory(
        rootRef: dir.sourceRef,
        displayPath: explicitPath is String && explicitPath.isNotEmpty
            ? explicitPath
            : '$prefix/${dir.name}',
      ),
    );
  }

  void _selectCurrent() {
    final currentRef = _stack.last.parentRef;
    if (currentRef != null) {
      Navigator.of(context).pop(
        PickedConnectionDirectory(
          rootRef: currentRef,
          displayPath: _currentDisplayPath,
        ),
      );
      return;
    }
    if (_hasExplicitRootPath) {
      final rootPath = widget.rootDisplayPath!.trim();
      Navigator.of(context).pop(
        PickedConnectionDirectory(
          rootRef: <String, dynamic>{
            'version': 1,
            'kind': 'local_scan_root',
            'path': rootPath,
          },
          displayPath: rootPath,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final canSelectCurrent =
        _stack.last.parentRef != null || _hasExplicitRootPath;

    return Column(
      mainAxisSize: isDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.directoryPickerTitle, style: context.appText.title),
        SizedBox(height: spacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < _stack.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: spacing.xs),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: tokens.iconSizeSm,
                      color: context.appTextPalette.muted,
                    ),
                  ),
                AppInteractiveSurface(
                  onTap: () => _popTo(i),
                  focusRingRadius: context.appRadius.smBorder,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.xs,
                      vertical: spacing.xs,
                    ),
                    child: Text(
                      _stack[i].label,
                      style: i == _stack.length - 1
                          ? context.appText.bodyBold
                          : context.appText.bodySoft,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: spacing.sm),
        AppPickerListFrame(
          isDrawer: isDrawer,
          child: _buildListBody(context, l10n, isDrawer: isDrawer),
        ),
        if (!canSelectCurrent) ...[
          SizedBox(height: spacing.sm),
          Text(
            l10n.connectionDirectoryPickerRootNotSelectable,
            style: context.appText.captionMuted,
          ),
        ],
        SizedBox(height: spacing.md),
        AppModalActionRow(
          showCancel: false,
          equalWidth: isDrawer,
          submitLabel: l10n.directoryPickerSelectCurrent,
          submitDisabled: !canSelectCurrent,
          onSubmit: _selectCurrent,
        ),
      ],
    );
  }

  Widget _buildListBody(
    BuildContext context,
    AppLocalizations l10n, {
    required bool isDrawer,
  }) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    if (_loading) {
      return const AppPickerIosState(loading: true);
    }
    if (_error != null) {
      return AppPickerIosState(
        title: l10n.storageConnectionLoadFailed,
        message: _error,
        onRetry: _loadCurrent,
      );
    }
    if (_entries.isEmpty) {
      return AppPickerIosState(
        message: l10n.connectionDirectoryPickerEmptySubfolders,
      );
    }
    final showFooter =
        _nextCursor != null || _loadMoreError != null || _loadingMore;

    Widget buildList(BuildContext context, ScrollController? controller) {
      return ListView(
        controller: controller,
        shrinkWrap: !isDrawer,
        children: [
          AppPickerIosSection(
            children: [
              for (final dir in _entries)
                AppPickerIosRow(
                  leading: Icon(
                    Icons.folder_rounded,
                    size: tokens.iconSizeSm,
                    color: context.appTextPalette.accent,
                  ),
                  title: dir.name,
                  trailingIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIconButton(
                        tooltip: l10n.connectionDirectoryPickerPickThisFolder,
                        size: AppIconButtonSize.inline,
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        onPressed: () => _selectDirectory(dir),
                      ),
                      SizedBox(width: spacing.xs),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: tokens.iconSizeSm,
                        color: context.appTextPalette.muted,
                      ),
                    ],
                  ),
                  onTap: () => _enter(dir),
                ),
            ],
          ),
          if (showFooter)
            Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_loadMoreError != null) ...[
                    Text(
                      _loadMoreError!,
                      textAlign: TextAlign.center,
                      style: context.appText.captionError,
                    ),
                    SizedBox(height: spacing.xs),
                  ],
                  if (_loadingMore)
                    const AppInlineSpinner()
                  else
                    AppButton(
                      label: _loadMoreError == null
                          ? l10n.connectionDirectoryLoadMore
                          : l10n.commonRetry,
                      variant: AppButtonVariant.secondary,
                      size: AppButtonSize.small,
                      onPressed: _loadMore,
                    ),
                ],
              ),
            ),
        ],
      );
    }

    if (!isDrawer) {
      return buildList(context, null);
    }
    return AppBottomDrawerScrollRegion(builder: buildList);
  }
}
