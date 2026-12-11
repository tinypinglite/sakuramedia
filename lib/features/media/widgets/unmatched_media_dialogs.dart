import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/metadata/metadata_source_error_dto.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';
import 'package:sakuramedia/features/media/data/media_library_browse_api.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

/// 打开「未匹配文件搜索匹配」弹窗/抽屉，返回匹配成功的番号。
Future<String?> showUnmatchedSearchMatchDialog(
  BuildContext context, {
  required int libraryId,
  required UnmatchedMediaDto item,
  required bool mobile,
}) {
  return showAppAdaptiveModal<String>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) =>
        _UnmatchedSearchMatchDialog(libraryId: libraryId, item: item),
  );
}

/// 打开「未匹配文件手动建片」弹窗/抽屉，返回新建并绑定的番号。
Future<String?> showUnmatchedCreateMovieDialog(
  BuildContext context, {
  required int libraryId,
  required UnmatchedMediaDto item,
  required bool mobile,
}) {
  final dismissController = AppModalDismissController();
  return showAppAdaptiveModal<String>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    mobileHeightFactor: 0.85,
    dismissController: dismissController,
    builder: (_) => _UnmatchedCreateMovieDialog(
      libraryId: libraryId,
      item: item,
      mobile: mobile,
      dismissController: dismissController,
    ),
  );
}

class _UnmatchedSearchMatchDialog extends ConsumerStatefulWidget {
  const _UnmatchedSearchMatchDialog({
    required this.libraryId,
    required this.item,
  });

  final int libraryId;
  final UnmatchedMediaDto item;

  @override
  ConsumerState<_UnmatchedSearchMatchDialog> createState() =>
      _UnmatchedSearchMatchDialogState();
}

class _UnmatchedSearchMatchDialogState
    extends ConsumerState<_UnmatchedSearchMatchDialog> {
  late final TextEditingController _controller;
  List<MovieListItemDto> _localMovies = const <MovieListItemDto>[];
  List<ImportMetadataCandidateDto> _candidates =
      const <ImportMetadataCandidateDto>[];
  List<MetadataSourceErrorDto> _sourceErrors = const <MetadataSourceErrorDto>[];
  String? _selectedKey; // 'local:<movieNumber>' 或 'ext:<candidateId>'
  bool _hasSearched = false;
  bool _searching = false;
  bool _matching = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.item.parsedMovieNumber ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final number = _controller.text.trim();
    if (number.isEmpty || _searching) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _searching = true;
      _hasSearched = true;
      _selectedKey = null;
    });
    List<MovieListItemDto> localResults = const <MovieListItemDto>[];
    List<ImportMetadataCandidateDto> externalResults =
        const <ImportMetadataCandidateDto>[];
    List<MetadataSourceErrorDto> sourceErrors =
        const <MetadataSourceErrorDto>[];
    Object? externalError;
    try {
      final localPage = await ref
          .read(moviesApiProvider)
          .getMovies(query: number, pageSize: 10);
      localResults = localPage.items;
    } catch (_) {
      // 本地查库失败不阻断外部候选检索
    }
    try {
      final extRes = await ref
          .read(mediaLibraryBrowseApiProvider)
          .searchUnmatchedMetadata(
            libraryId: widget.libraryId,
            mediaId: widget.item.mediaId,
            movieNumber: number,
          );
      externalResults = extRes.candidates;
      sourceErrors = extRes.sourceErrors;
    } catch (error) {
      externalError = error;
    }
    if (!mounted) return;
    setState(() {
      _localMovies = localResults;
      _candidates = externalResults;
      _sourceErrors = sourceErrors;
      _searching = false;
    });
    if (localResults.isEmpty &&
        externalResults.isEmpty &&
        externalError != null) {
      showToast(
        apiErrorMessage(
          externalError,
          fallback: l10n.mediaImportMetadataSearchFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _confirmMatch() async {
    final selectedKey = _selectedKey;
    if (selectedKey == null || _matching) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _matching = true);
    try {
      final isLocal = selectedKey.startsWith('local:');
      final value = selectedKey.substring(selectedKey.indexOf(':') + 1);
      final matched = await ref
          .read(mediaLibraryBrowseApiProvider)
          .matchUnmatched(
            libraryId: widget.libraryId,
            mediaId: widget.item.mediaId,
            movieNumber: isLocal ? value : null,
            candidateId: isLocal ? null : value,
          );
      if (!mounted) return;
      Navigator.of(context).pop(matched.movieNumber);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaImportSubmitFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _matching = false);
    }
  }

  Widget _buildSourceErrorsBanner(AppLocalizations l10n) {
    final names = _sourceErrors.map((e) => e.sourceName).join(', ');
    return AppNoticeCard(
      leadingIcon: Icons.warning_amber_rounded,
      description: l10n.widgetMediaImportSourceErrors(names),
    );
  }

  Widget _buildResults(BuildContext context, bool isDrawer) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    if (_searching) {
      return const AppPickerIosState(loading: true);
    }
    if (_localMovies.isEmpty && _candidates.isEmpty) {
      final state = AppPickerIosState(
        message: _hasSearched
            ? l10n.unmatchedSearchNoResults
            : l10n.unmatchedSearchPrompt,
      );
      if (_sourceErrors.isEmpty) {
        return state;
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_buildSourceErrorsBanner(l10n), state],
      );
    }

    Widget buildList(BuildContext context, ScrollController? controller) {
      return ListView(
        controller: controller,
        shrinkWrap: !isDrawer,
        children: [
          if (_sourceErrors.isNotEmpty) ...[
            _buildSourceErrorsBanner(l10n),
            SizedBox(height: spacing.md),
          ],
          if (_localMovies.isNotEmpty) ...[
            AppPickerIosSection(
              header: Text(l10n.unmatchedSearchLocalSection),
              children: [
                for (final movie in _localMovies)
                  AppPickerIosRow(
                    leading: AppPickerIosCover(url: movie.coverImage?.origin),
                    title: '${movie.movieNumber} · ${movie.title}',
                    subtitle: l10n.unmatchedSearchLocalSection,
                    showCheckmark: true,
                    selected: _selectedKey == 'local:${movie.movieNumber}',
                    onTap: () => setState(
                      () => _selectedKey = 'local:${movie.movieNumber}',
                    ),
                  ),
              ],
            ),
            if (_candidates.isNotEmpty) SizedBox(height: spacing.md),
          ],
          if (_candidates.isNotEmpty)
            AppPickerIosSection(
              header: Text(l10n.unmatchedSearchExternalSection),
              children: [
                for (final c in _candidates)
                  AppPickerIosRow(
                    leading: AppPickerIosCover(url: c.coverUrl),
                    title: '${c.movieNumber} · ${c.title}',
                    subtitle: c.sourceName,
                    showCheckmark: true,
                    selected: _selectedKey == 'ext:${c.candidateId}',
                    onTap: () =>
                        setState(() => _selectedKey = 'ext:${c.candidateId}'),
                  ),
              ],
            ),
        ],
      );
    }

    if (!isDrawer) {
      return buildList(context, null);
    }
    return AppBottomDrawerScrollRegion(builder: buildList);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);

    return Column(
      mainAxisSize: isDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.unmatchedSearchDialogTitle, style: context.appText.title),
        SizedBox(height: spacing.xs),
        Text(
          widget.item.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.md),
        CatalogSearchField(
          controller: _controller,
          hintText: l10n.unmatchedCreateMovieNumberLabel,
          searchButtonTooltip: l10n.unmatchedActionSearchMatch,
          isSearching: _searching,
          onSubmitted: (_) => _search(),
          onSearchTap: _search,
        ),
        SizedBox(height: spacing.md),
        AppPickerListFrame(
          isDrawer: isDrawer,
          child: _buildResults(context, isDrawer),
        ),
        SizedBox(height: spacing.md),
        AppModalActionRow(
          showCancel: false,
          equalWidth: isDrawer,
          submitLabel: l10n.commonSave,
          isSubmitting: _matching,
          submitDisabled: _selectedKey == null || _matching,
          onSubmit: _confirmMatch,
        ),
      ],
    );
  }
}

class _UnmatchedCreateMovieDialog extends ConsumerStatefulWidget {
  const _UnmatchedCreateMovieDialog({
    required this.libraryId,
    required this.item,
    required this.mobile,
    required this.dismissController,
  });

  final int libraryId;
  final UnmatchedMediaDto item;
  final bool mobile;
  final AppModalDismissController dismissController;

  @override
  ConsumerState<_UnmatchedCreateMovieDialog> createState() =>
      _UnmatchedCreateMovieDialogState();
}

class _UnmatchedCreateMovieDialogState
    extends ConsumerState<_UnmatchedCreateMovieDialog>
    with FormSubmitState<_UnmatchedCreateMovieDialog> {
  late final TextEditingController _numberController;
  late final TextEditingController _titleController;
  final TextEditingController _summaryController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _makerController = TextEditingController();
  final TextEditingController _actorsController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();

  @override
  bool get usesMobileFormValidation => widget.mobile;

  @override
  void initState() {
    super.initState();
    _numberController = TextEditingController(
      text: widget.item.parsedMovieNumber ?? '',
    );
    final rawName = widget.item.fileName.trim();
    final dotIndex = rawName.lastIndexOf('.');
    final strippedTitle = dotIndex > 0
        ? rawName.substring(0, dotIndex)
        : rawName;
    _titleController = TextEditingController(text: strippedTitle);
  }

  @override
  void dispose() {
    _numberController.dispose();
    _titleController.dispose();
    _summaryController.dispose();
    _dateController.dispose();
    _makerController.dispose();
    _actorsController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  List<String> _splitCsv(String raw) => raw
      .split(RegExp(r'[,，]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> _submit() async {
    if (isSubmitting || !validateForm()) return;
    final l10n = AppLocalizations.of(context);
    final number = _numberController.text.trim();
    final title = _titleController.text.trim();

    setSubmitting(true);
    try {
      final result = await ref
          .read(mediaLibraryBrowseApiProvider)
          .createMovieForUnmatched(
            libraryId: widget.libraryId,
            mediaId: widget.item.mediaId,
            movieNumber: number,
            title: title,
            summary: _summaryController.text.trim(),
            releaseDate: _dateController.text.trim(),
            makerName: _makerController.text.trim(),
            actorNames: _splitCsv(_actorsController.text),
            tagNames: _splitCsv(_tagsController.text),
          );
      if (!mounted) return;
      Navigator.of(context).pop(result.movieNumber);
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.error?.code == 'movie_number_already_exists') {
        final existingNumber =
            (error.error?.details?['movie_number'] as String?)?.trim();
        final targetNumber =
            (existingNumber != null && existingNumber.isNotEmpty)
            ? existingNumber
            : number;
        final confirmed = await showAppConfirmDialog(
          context,
          title: l10n.unmatchedCreateMovieExistsTitle,
          message: l10n.unmatchedCreateMovieExistsMessage(targetNumber),
          confirmLabel: l10n.unmatchedCreateMovieLinkExistingAction,
        );
        if (!mounted || confirmed != true) return;
        try {
          final matched = await ref
              .read(mediaLibraryBrowseApiProvider)
              .matchUnmatched(
                libraryId: widget.libraryId,
                mediaId: widget.item.mediaId,
                movieNumber: targetNumber,
              );
          if (!mounted) return;
          Navigator.of(context).pop(matched.movieNumber);
          return;
        } catch (linkError) {
          if (!mounted) return;
          showToast(
            apiErrorMessage(
              linkError,
              fallback: l10n.mediaImportSubmitFailed,
              l10n: l10n,
            ),
            tone: AppToastTone.error,
          );
          return;
        }
      }
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaImportSubmitFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaImportSubmitFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setSubmitting(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _numberController,
          label: l10n.unmatchedCreateMovieNumberLabel,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          validator: (value) => value == null || value.trim().isEmpty
              ? l10n.unmatchedCreateMovieRequiredFields
              : null,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _titleController,
          label: l10n.unmatchedCreateMovieTitleLabel,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          validator: (value) => value == null || value.trim().isEmpty
              ? l10n.unmatchedCreateMovieRequiredFields
              : null,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _summaryController,
          label: l10n.unmatchedCreateMovieSummaryLabel,
          maxLines: 3,
          enabled: !isSubmitting,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _dateController,
          label: l10n.unmatchedCreateMovieReleaseDateLabel,
          enabled: !isSubmitting,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _makerController,
          label: l10n.unmatchedCreateMovieMakerLabel,
          enabled: !isSubmitting,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _actorsController,
          label: l10n.unmatchedCreateMovieActorsLabel,
          enabled: !isSubmitting,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _tagsController,
          label: l10n.unmatchedCreateMovieTagsLabel,
          enabled: !isSubmitting,
        ),
      ],
    );

    if (widget.mobile) {
      return AppBottomFormSheet(
        formKey: formKey,
        title: l10n.unmatchedCreateMovieDialogTitle,
        submitLabel: l10n.commonSave,
        isSubmitting: isSubmitting,
        dismissController: widget.dismissController,
        onSubmit: _submit,
        body: body,
      );
    }
    return AppBottomFormSheet.desktop(
      formKey: formKey,
      title: l10n.unmatchedCreateMovieDialogTitle,
      submitLabel: l10n.commonSave,
      isSubmitting: isSubmitting,
      dismissController: widget.dismissController,
      onSubmit: _submit,
      body: body,
    );
  }
}
