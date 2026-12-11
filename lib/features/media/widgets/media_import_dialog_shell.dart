import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/features/media/widgets/media_import_source_picker.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';

/// 导入弹窗共享表单结果：媒体库 + 选中的不透明来源 + 源文件处置方式。
class MediaImportFormSubmission {
  const MediaImportFormSubmission({
    required this.library,
    required this.source,
    required this.disposition,
  });

  final MediaLibraryDto library;
  final MediaImportSource source;
  final SourceDisposition disposition;
}

/// 导入弹窗共享表单壳：JAV 目录导入与视频导入的公共结构。
class MediaImportDialogShell extends ConsumerStatefulWidget {
  const MediaImportDialogShell({
    super.key,
    required this.title,
    required this.submitLabel,
    required this.onSubmit,
    this.extraFieldBuilder,
    this.allowFileSource = false,
    this.browserHeight,
  });

  final String title;
  final String submitLabel;
  final ValueChanged<MediaImportFormSubmission> onSubmit;
  final Widget Function(BuildContext context, MediaLibraryDto library)?
  extraFieldBuilder;
  final bool allowFileSource;
  final double? browserHeight;

  @override
  ConsumerState<MediaImportDialogShell> createState() =>
      _MediaImportDialogShellState();
}

class _MediaImportDialogShellState
    extends ConsumerState<MediaImportDialogShell> {
  MediaLibraryDto? _selectedLibrary;
  MediaImportSource? _source;
  SourceDisposition _sourceDisposition = SourceDisposition.keep;

  bool get _canSubmit => _selectedLibrary != null && _source != null;

  void _handleLibraryChanged(MediaLibraryDto? library) {
    setState(() {
      _selectedLibrary = library;
      _source = null;
      _sourceDisposition = SourceDisposition.keep;
    });
  }

  void _submit() {
    final library = _selectedLibrary;
    final source = _source;
    if (library == null || source == null) return;
    widget.onSubmit(
      MediaImportFormSubmission(
        library: library,
        source: source,
        disposition: _sourceDisposition,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final librariesAsync = ref.watch(mediaLibrariesProvider);
    final isInitialLoading =
        librariesAsync.isLoading && !librariesAsync.hasValue;
    final selectedLibrary = _selectedLibrary;
    final extraFieldBuilder = widget.extraFieldBuilder;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: context.appText.subtitle),
          SizedBox(height: spacing.lg),
          Expanded(
            child: isInitialLoading
                ? const Center(child: AppPickerIosState(loading: true))
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MediaLibrarySelectorField(
                          selectedLibraryId: selectedLibrary?.id,
                          onLibraryChanged: _handleLibraryChanged,
                        ),
                        if (selectedLibrary != null) ...[
                          if (extraFieldBuilder != null) ...[
                            SizedBox(height: spacing.md),
                            extraFieldBuilder(context, selectedLibrary),
                          ],
                          SizedBox(height: spacing.md),
                          MediaImportSourcePicker(
                            selectedLibrary: selectedLibrary,
                            sourceDisposition: _sourceDisposition,
                            allowFileSource: widget.allowFileSource,
                            browserHeight: widget.browserHeight,
                            onSourceChanged: (source) {
                              if (source != _source) {
                                setState(() => _source = source);
                              }
                            },
                            onSourceDispositionChanged: (disposition) {
                              if (disposition != _sourceDisposition) {
                                setState(
                                  () => _sourceDisposition = disposition,
                                );
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
          SizedBox(height: spacing.xl),
          AppModalActionRow(
            submitLabel: widget.submitLabel,
            showCancel: false,
            equalWidth: AppAdaptiveModalShellScope.maybeIsDrawer(context),
            submitDisabled: !_canSubmit,
            onSubmit: _submit,
          ),
        ],
      ),
    );
  }
}

/// 媒体导入弹窗顶部的媒体库选择器：直接订阅 [mediaLibrariesProvider]，
/// 首次成功加载或已选库消失时自动对齐到首项。
class MediaLibrarySelectorField extends ConsumerStatefulWidget {
  const MediaLibrarySelectorField({
    super.key,
    required this.selectedLibraryId,
    required this.onLibraryChanged,
  });

  final int? selectedLibraryId;
  final ValueChanged<MediaLibraryDto?> onLibraryChanged;

  @override
  ConsumerState<MediaLibrarySelectorField> createState() =>
      _MediaLibrarySelectorFieldState();
}

class _MediaLibrarySelectorFieldState
    extends ConsumerState<MediaLibrarySelectorField> {
  @override
  void initState() {
    super.initState();
    final cached = ref.read(mediaLibrariesProvider);
    if (cached.hasValue) {
      _syncSelection(cached.requireValue);
    }
  }

  void _syncSelection(List<MediaLibraryDto> libraries) {
    final managedLibraries = libraries
        .where((library) => library.isManaged)
        .toList();
    final currentId = widget.selectedLibraryId;
    if (managedLibraries.any((library) => library.id == currentId)) return;
    if (currentId == null && managedLibraries.isEmpty) return;
    scheduleMicrotask(() {
      if (mounted) {
        widget.onLibraryChanged(
          managedLibraries.isEmpty ? null : managedLibraries.first,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen<AsyncValue<List<MediaLibraryDto>>>(mediaLibrariesProvider, (
      _,
      next,
    ) {
      if (next.hasValue) _syncSelection(next.requireValue);
    });
    final librariesAsync = ref.watch(mediaLibrariesProvider);
    if (librariesAsync.isLoading && !librariesAsync.hasValue) {
      return const Center(child: AppInlineSpinner());
    }
    if (librariesAsync.hasError && !librariesAsync.hasValue) {
      return AppErrorState(
        title: l10n.widgetMediaImportLibraryLoadFailed,
        message: apiErrorMessage(
          librariesAsync.error!,
          fallback: l10n.widgetMediaImportLibraryLoadFailed,
          l10n: l10n,
        ),
        variant: AppStatePanelVariant.section,
        retryKey: const Key('media-import-library-retry-button'),
        onRetry: () => ref.read(mediaLibrariesProvider.notifier).reload(),
      );
    }
    final libraries = (librariesAsync.value ?? const <MediaLibraryDto>[])
        .where((library) => library.isManaged)
        .toList();
    if (libraries.isEmpty) {
      return AppEmptyState(message: l10n.widgetMediaImportNoLibraries);
    }
    final selectedId = libraries.any(
      (library) => library.id == widget.selectedLibraryId,
    )
        ? widget.selectedLibraryId
        : null;
    return AppSelectField<int>(
      key: const Key('media-import-library-select'),
      label: l10n.widgetMediaImportLibraryLabel,
      value: selectedId,
      items: libraries
          .map(
            (library) => DropdownMenuItem<int>(
              value: library.id,
              child: Text('${library.name} · ${library.providerKey}'),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value == null || value == widget.selectedLibraryId) return;
        widget.onLibraryChanged(
          libraries.where((library) => library.id == value).firstOrNull,
        );
      },
    );
  }
}
