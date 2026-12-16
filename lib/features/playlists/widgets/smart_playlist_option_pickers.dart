import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/data/tags_api.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

const double _pickerBodyHeight = 380;

class _PickerOptionItem<T> {
  const _PickerOptionItem({
    required this.value,
    required this.label,
    required this.movieCount,
    this.disabled = false,
  });

  final T value;
  final String label;
  final int movieCount;
  final bool disabled;
}

typedef _OptionLoader<T> =
    Future<List<_PickerOptionItem<T>>> Function(String query);

/// 弹出排除标签多选弹窗（排除已选中的包含标签和已排除标签）。
Future<List<TagListItemDto>?> showSmartExcludeTagPickerSheet(
  BuildContext context, {
  required TagsApi tagsApi,
  required Set<int> existingExcludeTagIds,
  required Set<int> includedTagIds,
}) async {
  final l10n = AppLocalizations.of(context);
  List<TagListItemDto>? cachedTags;
  final picked = await _showOptionPickerSheet<TagListItemDto>(
    context,
    title: l10n.smartPlaylistExcludeTagsTitle,
    searchHint: l10n.widgetTagSearchHint,
    emptyMessage: l10n.widgetTagEmpty,
    clientSideFilter: true,
    idOf: (tag) => tag.tagId,
    labelOf: (tag) => tag.name,
    loadOptions: (query) async {
      cachedTags ??= await tagsApi.getTags();
      final keyword = query.trim().toLowerCase();
      return [
        for (final tag in cachedTags!)
          if (!includedTagIds.contains(tag.tagId) &&
              (keyword.isEmpty || tag.name.toLowerCase().contains(keyword)))
            _PickerOptionItem<TagListItemDto>(
              value: tag,
              label: tag.name,
              movieCount: tag.movieCount,
              disabled: existingExcludeTagIds.contains(tag.tagId),
            ),
      ];
    },
  );
  return picked;
}

/// 弹出厂商多选弹窗。
Future<List<String>?> showSmartMakerPickerSheet(
  BuildContext context, {
  required MoviesApi moviesApi,
  required Set<String> existingMakerNames,
}) async {
  final l10n = AppLocalizations.of(context);
  final picked = await _showOptionPickerSheet<MovieMakerOptionDto>(
    context,
    title: l10n.smartPlaylistMakersTitle,
    searchHint: l10n.smartPlaylistMakerSearchHint,
    emptyMessage: l10n.smartPlaylistMakerEmpty,
    clientSideFilter: false,
    idOf: (item) => item.name,
    labelOf: (item) => item.name,
    loadOptions: (query) async {
      final makers = await moviesApi.getMovieMakers(query: query);
      return [
        for (final maker in makers)
          _PickerOptionItem<MovieMakerOptionDto>(
            value: maker,
            label: maker.name,
            movieCount: maker.movieCount,
            disabled: existingMakerNames.contains(maker.name),
          ),
      ];
    },
  );
  return picked?.map((item) => item.name).toList();
}

/// 弹出系列多选弹窗。
Future<List<MovieSeriesOptionDto>?> showSmartSeriesPickerSheet(
  BuildContext context, {
  required MoviesApi moviesApi,
  required Set<int> existingSeriesIds,
}) async {
  final l10n = AppLocalizations.of(context);
  return _showOptionPickerSheet<MovieSeriesOptionDto>(
    context,
    title: l10n.smartPlaylistSeriesTitle,
    searchHint: l10n.smartPlaylistSeriesSearchHint,
    emptyMessage: l10n.smartPlaylistSeriesEmpty,
    clientSideFilter: false,
    idOf: (item) => item.seriesId,
    labelOf: (item) => item.name,
    loadOptions: (query) async {
      final seriesList = await moviesApi.getMovieSeries(query: query);
      return [
        for (final series in seriesList)
          _PickerOptionItem<MovieSeriesOptionDto>(
            value: series,
            label: series.name,
            movieCount: series.movieCount,
            disabled: existingSeriesIds.contains(series.seriesId),
          ),
      ];
    },
  );
}

Future<List<T>?> _showOptionPickerSheet<T>(
  BuildContext context, {
  required String title,
  required String searchHint,
  required String emptyMessage,
  required bool clientSideFilter,
  required Object Function(T item) idOf,
  required String Function(T item) labelOf,
  required _OptionLoader<T> loadOptions,
}) async {
  final dismissController = AppModalDismissController();
  try {
    return await showAppAdaptiveModal<List<T>>(
      context: context,
      desktopWidth: context.appLayoutTokens.dialogWidthMd,
      dismissController: dismissController,
      builder: (_) => _SmartOptionPickerSheet<T>(
        title: title,
        searchHint: searchHint,
        emptyMessage: emptyMessage,
        clientSideFilter: clientSideFilter,
        idOf: idOf,
        labelOf: labelOf,
        loadOptions: loadOptions,
        dismissController: dismissController,
      ),
    );
  } finally {
    dismissController.dispose();
  }
}

class _SmartOptionPickerSheet<T> extends StatefulWidget {
  const _SmartOptionPickerSheet({
    required this.title,
    required this.searchHint,
    required this.emptyMessage,
    required this.clientSideFilter,
    required this.idOf,
    required this.labelOf,
    required this.loadOptions,
    required this.dismissController,
  });

  final String title;
  final String searchHint;
  final String emptyMessage;
  final bool clientSideFilter;
  final Object Function(T item) idOf;
  final String Function(T item) labelOf;
  final _OptionLoader<T> loadOptions;
  final AppModalDismissController dismissController;

  @override
  State<_SmartOptionPickerSheet<T>> createState() =>
      _SmartOptionPickerSheetState<T>();
}

class _SmartOptionPickerSheetState<T>
    extends State<_SmartOptionPickerSheet<T>> {
  static const Duration _debounceDuration = Duration(milliseconds: 300);

  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final Map<Object, T> _selectedById = <Object, T>{};

  Timer? _debounce;
  int _requestId = 0;
  List<_PickerOptionItem<T>> _items = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _requestId++;
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (widget.clientSideFilter) {
      _fetch(value);
      return;
    }
    _debounce = Timer(_debounceDuration, () => _fetch(value));
  }

  Future<void> _fetch(String query) async {
    final requestId = ++_requestId;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await widget.loadOptions(query);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isLoading = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.smartPlaylistPickerLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  void _toggle(T value) {
    final key = widget.idOf(value);
    setState(() {
      if (_selectedById.remove(key) == null) {
        _selectedById[key] = value;
      }
    });
  }

  void _submit() {
    if (_selectedById.isEmpty) return;
    Navigator.of(context).pop(_selectedById.values.toList());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final selectedCount = _selectedById.length;
    final summaryNames = _selectedById.values
        .map(widget.labelOf)
        .join(l10n.movieWidgetActorNameSeparator);

    return AppBottomFormSheet(
      formKey: _formKey,
      title: widget.title,
      submitLabel: selectedCount == 0
          ? widget.title
          : l10n.smartPlaylistAddSelectedCount(selectedCount),
      submitDisabled: selectedCount == 0,
      dismissController: widget.dismissController,
      onSubmit: _submit,
      body: SizedBox(
        height: _pickerBodyHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _searchController,
              hintText: widget.searchHint,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onFieldSubmitted: (value) {
                _debounce?.cancel();
                _fetch(value);
              },
            ),
            SizedBox(height: spacing.md),
            Expanded(child: _buildBody(context, l10n)),
            if (selectedCount > 0) ...[
              SizedBox(height: spacing.sm),
              Text(
                l10n.smartPlaylistSelectedOptionsSummary(
                  selectedCount,
                  summaryNames,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.appText.caption,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    if (_isLoading) {
      return const Center(child: AppPickerIosState(loading: true));
    }
    if (_errorMessage != null) {
      return AppPickerIosState(
        message: _errorMessage,
        onRetry: () => _fetch(_searchController.text),
      );
    }
    if (_items.isEmpty) {
      final isSearching = _searchController.text.trim().isNotEmpty;
      return AppPickerIosState(
        message: isSearching
            ? l10n.smartPlaylistPickerNoMatch
            : widget.emptyMessage,
      );
    }
    return SingleChildScrollView(
      child: AppPickerIosSection(
        children: [
          for (final item in _items)
            AppPickerIosRow(
              title: item.label,
              trailingText: l10n.smartPlaylistOptionMovieCount(item.movieCount),
              selected:
                  item.disabled ||
                  _selectedById.containsKey(widget.idOf(item.value)),
              showCheckmark: true,
              enabled: !item.disabled,
              onTap: () => _toggle(item.value),
            ),
        ],
      ),
    );
  }
}
