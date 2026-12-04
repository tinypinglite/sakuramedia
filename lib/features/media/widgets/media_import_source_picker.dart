import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/media/data/media_import_api.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_bordered_clip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';

typedef _BrowseSegment = ({String name, Map<String, dynamic> parentRef});

/// Provider-neutral source browser used by the media import dialogs.
///
/// The provider owns the meaning of every source reference. The host only
/// forwards the selected opaque object to `POST /imports`.
class MediaImportSourcePicker extends ConsumerStatefulWidget {
  const MediaImportSourcePicker({
    super.key,
    required this.selectedLibrary,
    required this.sourceDisposition,
    required this.onSourceChanged,
    required this.onSourceDispositionChanged,
    this.allowFileSource = false,
    this.browserHeight,
  });

  final MediaLibraryDto? selectedLibrary;
  final SourceDisposition sourceDisposition;
  final ValueChanged<MediaImportSource?> onSourceChanged;
  final ValueChanged<SourceDisposition> onSourceDispositionChanged;
  final bool allowFileSource;
  final double? browserHeight;

  @override
  ConsumerState<MediaImportSourcePicker> createState() =>
      _MediaImportSourcePickerState();
}

class _MediaImportSourcePickerState
    extends ConsumerState<MediaImportSourcePicker> {
  static const int _pageSize = 50;

  late final MediaImportApi _mediaImportApi;
  ImportBrowseResponseDto? _page;
  List<ImportBrowseEntryDto> _entries = const <ImportBrowseEntryDto>[];
  List<_BrowseSegment> _path = const <_BrowseSegment>[];
  Map<String, dynamic>? _parentRef;
  ImportBrowseEntryDto? _selectedEntry;
  bool _isCurrentDirectorySelected = false;
  bool _isBrowsing = false;
  bool _isLoadingMore = false;
  String? _browseError;
  String? _loadMoreError;
  int _browseGeneration = 0;

  @override
  void initState() {
    super.initState();
    _mediaImportApi = ref.read(mediaImportApiProvider);
    if (widget.selectedLibrary case final library?) {
      _navigateTo(
        libraryId: library.id,
        path: const <_BrowseSegment>[],
        parentRef: null,
        deferClearSelection: true,
      );
    }
    _clampSourceDispositionIfUnsupported();
  }

  @override
  void didUpdateWidget(covariant MediaImportSourcePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedLibrary?.id != widget.selectedLibrary?.id &&
        widget.selectedLibrary != null) {
      _navigateTo(
        libraryId: widget.selectedLibrary!.id,
        path: const <_BrowseSegment>[],
        parentRef: null,
        deferClearSelection: true,
      );
    }
    _clampSourceDispositionIfUnsupported();
  }

  @override
  void dispose() {
    _browseGeneration += 1;
    super.dispose();
  }

  List<SourceDisposition> get _supportedDispositions => [
    for (final disposition in SourceDisposition.values)
      if (disposition != SourceDisposition.inPlace ||
          (widget.selectedLibrary?.supportsInPlaceImport ?? false))
        disposition,
  ];

  void _clampSourceDispositionIfUnsupported() {
    if (_supportedDispositions.contains(widget.sourceDisposition)) return;
    scheduleMicrotask(() {
      if (mounted) widget.onSourceDispositionChanged(SourceDisposition.keep);
    });
  }

  Future<void> _navigateTo({
    required int libraryId,
    required List<_BrowseSegment> path,
    required Map<String, dynamic>? parentRef,
    bool deferClearSelection = false,
  }) async {
    final generation = ++_browseGeneration;
    if (deferClearSelection) {
      scheduleMicrotask(() {
        if (mounted) widget.onSourceChanged(null);
      });
    } else {
      widget.onSourceChanged(null);
    }
    setState(() {
      _page = null;
      _entries = const <ImportBrowseEntryDto>[];
      _path = path;
      _parentRef = parentRef;
      _selectedEntry = null;
      _isCurrentDirectorySelected = false;
      _browseError = null;
      _loadMoreError = null;
      _isLoadingMore = false;
      _isBrowsing = true;
    });
    await _fetchPage(
      generation: generation,
      libraryId: libraryId,
      parentRef: parentRef,
    );
  }

  Future<void> _browseFolder(ImportBrowseEntryDto entry) {
    final library = widget.selectedLibrary;
    if (library == null || !entry.isDirectory) return Future<void>.value();
    return _navigateTo(
      libraryId: library.id,
      path: <_BrowseSegment>[
        ..._path,
        (name: entry.name, parentRef: entry.sourceRef),
      ],
      parentRef: entry.sourceRef,
    );
  }

  Future<void> _browseParent() {
    final library = widget.selectedLibrary;
    if (library == null || _path.isEmpty) return Future<void>.value();
    final nextPath = _path.sublist(0, _path.length - 1);
    return _navigateTo(
      libraryId: library.id,
      path: nextPath,
      parentRef: nextPath.isEmpty ? null : nextPath.last.parentRef,
    );
  }

  Future<void> _fetchPage({
    required int generation,
    required int libraryId,
    Map<String, dynamic>? parentRef,
    String? cursor,
  }) async {
    final isLoadMore = cursor != null;
    try {
      final page = await _mediaImportApi.browseSources(
        libraryId: libraryId,
        parentRef: parentRef,
        cursor: cursor,
        limit: _pageSize,
      );
      if (!mounted || generation != _browseGeneration) return;
      setState(() {
        _page = page;
        _entries = isLoadMore
            ? <ImportBrowseEntryDto>[..._entries, ...page.entries]
            : page.entries;
        _isBrowsing = false;
        _isLoadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _browseGeneration) return;
      final message = apiErrorMessage(
        error,
        fallback: AppLocalizations.of(context).widgetMediaImportBrowseFailed,
        l10n: AppLocalizations.of(context),
      );
      setState(() {
        _isBrowsing = false;
        _isLoadingMore = false;
        if (isLoadMore) {
          _loadMoreError = message;
        } else {
          _browseError = message;
        }
      });
    }
  }

  Future<void> _loadMore() async {
    final library = widget.selectedLibrary;
    final cursor = _page?.nextCursor;
    if (library == null || cursor == null || _isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });
    await _fetchPage(
      generation: _browseGeneration,
      libraryId: library.id,
      parentRef: _parentRef,
      cursor: cursor,
    );
  }

  String _buildSourceLabel({String? fileName}) {
    final segments = <String>[
      for (final segment in _path) segment.name,
      if (fileName != null && fileName.isNotEmpty) fileName,
    ];
    return segments.join(' / ');
  }

  void _selectFile(ImportBrowseEntryDto entry) {
    if (entry.isDirectory || !widget.allowFileSource) return;
    setState(() {
      _selectedEntry = entry;
      _isCurrentDirectorySelected = false;
    });
    widget.onSourceChanged(
      MediaImportSource(
        sourceRef: entry.sourceRef,
        label: _buildSourceLabel(fileName: entry.name),
      ),
    );
  }

  void _selectCurrentDirectory() {
    final parentRef = _parentRef;
    if (parentRef == null) return;
    setState(() {
      _selectedEntry = null;
      _isCurrentDirectorySelected = true;
    });
    widget.onSourceChanged(
      MediaImportSource(sourceRef: parentRef, label: _buildSourceLabel()),
    );
  }

  void _retryBrowse() {
    final library = widget.selectedLibrary;
    if (library == null) return;
    final generation = ++_browseGeneration;
    setState(() {
      _browseError = null;
      _isBrowsing = true;
    });
    _fetchPage(
      generation: generation,
      libraryId: library.id,
      parentRef: _parentRef,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.selectedLibrary == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPathBar(context, l10n),
        SizedBox(height: context.appSpacing.sm),
        AppBorderedClip(
          height:
              widget.browserHeight ??
              context.appLayoutTokens.directoryBrowserHeight,
          borderRadius: context.appRadius.mdBorder,
          backgroundColor: context.appColors.surfaceMuted,
          borderColor: context.appColors.borderSubtle,
          child: _buildBrowserBody(context, l10n),
        ),
        SizedBox(height: context.appSpacing.lg),
        _buildSourceDispositionSelector(context, l10n),
        if (widget.sourceDisposition ==
            SourceDisposition.deleteAfterCommit) ...[
          SizedBox(height: context.appSpacing.md),
          AppNoticeCard(
            key: const Key('media-import-source-disposition-warning'),
            leadingIcon: Icons.warning_amber_rounded,
            title: l10n.widgetMediaImportDeleteAfterCommitTitle,
            description: l10n.widgetMediaImportDeleteAfterCommitDescription,
          ),
        ],
      ],
    );
  }

  Widget _buildPathBar(BuildContext context, AppLocalizations l10n) {
    final canGoUp = !_isBrowsing && _path.isNotEmpty;
    final pathText = _path.isEmpty
        ? l10n.widgetMediaImportSelectSource
        : _path.map((segment) => segment.name).join(' / ');
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    final selectButton = AppButton(
      key: const Key('media-import-picker-select-current-directory-button'),
      label: _isCurrentDirectorySelected
          ? l10n.widgetMediaImportCurrentDirectorySelected
          : l10n.widgetMediaImportSelectCurrentDirectory,
      size: isMobile ? AppButtonSize.medium : AppButtonSize.small,
      isSelected: _isCurrentDirectorySelected,
      onPressed: !_isBrowsing && _parentRef != null
          ? _selectCurrentDirectory
          : null,
    );
    final path = Row(
      children: [
        AppIconButton(
          key: const Key('media-import-picker-up-button'),
          icon: const Icon(Icons.arrow_upward_rounded),
          tooltip: l10n.widgetMediaImportGoUp,
          onPressed: canGoUp ? _browseParent : null,
        ),
        SizedBox(width: context.appSpacing.sm),
        Expanded(
          child: Text(
            pathText,
            key: const Key('media-import-picker-current-path'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appText.caption,
          ),
        ),
        if (!isMobile) ...[
          SizedBox(width: context.appSpacing.sm),
          selectButton,
        ],
      ],
    );
    if (!isMobile) return path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        path,
        SizedBox(height: context.appSpacing.sm),
        selectButton,
      ],
    );
  }

  Widget _buildBrowserBody(BuildContext context, AppLocalizations l10n) {
    if (_isBrowsing) return const Center(child: AppInlineSpinner());
    if (_browseError != null) {
      return SingleChildScrollView(
        child: AppErrorState(
          title: l10n.widgetMediaImportBrowseFailed,
          message: _browseError!,
          variant: AppStatePanelVariant.section,
          retryKey: const Key('media-import-picker-browse-retry-button'),
          onRetry: _retryBrowse,
        ),
      );
    }
    if (_entries.isEmpty) {
      return AppEmptyState(message: l10n.widgetMediaImportEmptySource);
    }
    final showFooter =
        _page?.nextCursor != null || _loadMoreError != null || _isLoadingMore;
    return ListView.separated(
      padding: EdgeInsets.symmetric(vertical: context.appSpacing.xs),
      itemCount: _entries.length + (showFooter ? 1 : 0),
      separatorBuilder: (_, _) =>
          Divider(height: 1, color: context.appColors.divider),
      itemBuilder: (context, index) {
        if (index == _entries.length) {
          return _buildLoadMoreFooter(context, l10n);
        }
        final entry = _entries[index];
        return _ImportEntryRow(
          key: Key('media-import-entry-$index'),
          entry: entry,
          selected: identical(entry, _selectedEntry),
          canSelect: !entry.isDirectory && widget.allowFileSource,
          onTap: entry.isDirectory
              ? () => _browseFolder(entry)
              : () => _selectFile(entry),
        );
      },
    );
  }

  Widget _buildLoadMoreFooter(BuildContext context, AppLocalizations l10n) {
    if (_isLoadingMore) {
      return Padding(
        padding: EdgeInsets.all(context.appSpacing.md),
        child: const Center(child: AppInlineSpinner()),
      );
    }
    return Padding(
      padding: EdgeInsets.all(context.appSpacing.sm),
      child: Column(
        children: [
          if (_loadMoreError != null)
            Text(_loadMoreError!, style: context.appText.captionError),
          AppButton(
            key: const Key('media-import-picker-load-more-button'),
            label: _loadMoreError == null
                ? l10n.widgetMediaImportLoadMore
                : l10n.widgetMediaImportRetryLoad,
            size: AppButtonSize.small,
            onPressed: _loadMore,
          ),
        ],
      ),
    );
  }

  Widget _buildSourceDispositionSelector(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final dispositions = _supportedDispositions;
    final selectedDisposition = dispositions.contains(widget.sourceDisposition)
        ? widget.sourceDisposition
        : SourceDisposition.keep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSelectField<SourceDisposition>(
          key: const Key('media-import-picker-source-disposition-select'),
          label: l10n.widgetMediaImportDispositionLabel,
          value: selectedDisposition,
          items: [
            for (final disposition in dispositions)
              DropdownMenuItem<SourceDisposition>(
                value: disposition,
                child: Text(disposition.labelWith(l10n: l10n)),
              ),
          ],
          onChanged: (value) {
            if (value != null) widget.onSourceDispositionChanged(value);
          },
        ),
        SizedBox(height: context.appSpacing.xs),
        Text(
          selectedDisposition.descriptionWith(l10n: l10n),
          style: context.appText.captionMuted,
        ),
        if (selectedDisposition == SourceDisposition.inPlace) ...[
          SizedBox(height: context.appSpacing.md),
          AppNoticeCard(
            key: const Key('media-import-source-disposition-in-place-warning'),
            leadingIcon: Icons.info_outline_rounded,
            title: l10n.widgetMediaImportKeepInPlaceTitle,
            description: l10n.widgetMediaImportKeepInPlaceDescription,
          ),
        ],
      ],
    );
  }
}

class _ImportEntryRow extends StatelessWidget {
  const _ImportEntryRow({
    super.key,
    required this.entry,
    required this.selected,
    required this.canSelect,
    required this.onTap,
  });

  final ImportBrowseEntryDto entry;
  final bool selected;
  final bool canSelect;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final muted = !entry.isDirectory && !canSelect;
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    return AppInteractiveSurface(
      onTap: entry.isDirectory || canSelect ? onTap : null,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: isMobile ? spacing.md : spacing.sm,
        ),
        child: Row(
          children: [
            Icon(
              entry.isDirectory ? Icons.folder_rounded : Icons.movie_outlined,
              size: context.appComponentTokens.iconSizeSm,
              color: selected || (entry.isDirectory && !muted)
                  ? context.appTextPalette.accent
                  : context.appTextPalette.muted,
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Text(
                entry.name,
                maxLines: isMobile ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style:
                    (isMobile ? context.appText.body : context.appText.caption)
                        .copyWith(
                          color: muted
                              ? context.appTextPalette.muted
                              : context.appTextPalette.primary,
                        ),
              ),
            ),
            if (selected)
              Padding(
                padding: EdgeInsets.only(left: spacing.sm),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: context.appComponentTokens.iconSizeSm,
                  color: context.appTextPalette.accent,
                ),
              ),
            if (entry.isDirectory)
              Icon(
                Icons.chevron_right_rounded,
                size: context.appComponentTokens.iconSizeSm,
                color: context.appTextPalette.muted,
              )
            else if (entry.sizeBytes != null) ...[
              SizedBox(width: spacing.sm),
              Text(
                formatFileSize(entry.sizeBytes!),
                style: context.appText.captionMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
