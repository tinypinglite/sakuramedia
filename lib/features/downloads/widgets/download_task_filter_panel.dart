import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 下载任务筛选内容：番号搜索（回车提交）+ 状态/客户端分段，桌面浮层与移动抽屉共用。
class DownloadTaskFilterSections extends StatefulWidget {
  const DownloadTaskFilterSections({
    super.key,
    required this.filter,
    required this.clientOptions,
    required this.onChanged,
    this.keyPrefix = 'download-filter',
    this.showTitle = false,
    this.searchLabel,
    this.searchToSectionSpacing,
  });

  final DownloadTaskFilterState filter;
  final List<DownloadClientOption> clientOptions;
  final ValueChanged<DownloadTaskFilterState> onChanged;
  final String keyPrefix;
  final bool showTitle;
  final String? searchLabel;
  final double? searchToSectionSpacing;

  @override
  State<DownloadTaskFilterSections> createState() =>
      _DownloadTaskFilterSectionsState();
}

class _DownloadTaskFilterSectionsState
    extends State<DownloadTaskFilterSections> {
  late final TextEditingController _searchController;
  late String _attachedSearch;

  @override
  void initState() {
    super.initState();
    _attachedSearch = widget.filter.search;
    _searchController = TextEditingController(text: widget.filter.search);
  }

  @override
  void didUpdateWidget(covariant DownloadTaskFilterSections oldWidget) {
    super.didUpdateWidget(oldWidget);
    final external = widget.filter.search;
    if (external != _attachedSearch && external != _searchController.text) {
      _searchController.text = external;
    }
    _attachedSearch = external;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch(String value) {
    final next = widget.filter.copyWith(search: value.trim());
    _attachedSearch = next.search;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final clientOptions = widget.clientOptions;
    final keyPrefix = widget.keyPrefix;
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final clientNames = <int, String>{
      for (final option in clientOptions) option.id: option.name,
    };
    final clientIds = <int?>{
      null,
      ...clientNames.keys,
      if (filter.clientId != null) filter.clientId,
    }.toList(growable: false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showTitle) ...[
          Text(l10n.downloadFilterTitle, style: context.appText.title),
          SizedBox(height: spacing.lg),
        ],
        AppTextField(
          fieldKey: Key('$keyPrefix-search'),
          controller: _searchController,
          label: widget.searchLabel,
          hintText: l10n.downloadSearchByMovieNumber,
          textInputAction: TextInputAction.search,
          onFieldSubmitted: _submitSearch,
        ),
        SizedBox(height: widget.searchToSectionSpacing ?? spacing.lg),
        AppFilterChoiceSection<DownloadTaskStateFilter>(
          title: l10n.downloadStateFilterLabel,
          controlKey: Key('$keyPrefix-state'),
          items: <AppSegmentedItem<DownloadTaskStateFilter>>[
            for (final value in DownloadTaskStateFilter.values)
              AppSegmentedItem(value: value, label: value.label(l10n)),
          ],
          selected: filter.stateFilter,
          onChanged: (value) =>
              widget.onChanged(filter.copyWith(stateFilter: value)),
        ),
        if (clientOptions.length >= 2) ...[
          SizedBox(height: spacing.lg),
          AppFilterChoiceSection<int?>(
            title: l10n.downloadClientFilterLabel,
            controlKey: Key('$keyPrefix-client'),
            items: <AppSegmentedItem<int?>>[
              for (final id in clientIds)
                AppSegmentedItem(
                  value: id,
                  label: id == null
                      ? l10n.downloadFilterAllClients
                      : clientNames[id] ?? l10n.downloadFilterClientSpecified,
                ),
            ],
            selected: filter.clientId,
            onChanged: (value) =>
                widget.onChanged(filter.copyWith(clientId: value)),
          ),
        ],
      ],
    );
  }
}

Future<void> showDownloadTaskFilterDrawer(
  BuildContext context, {
  required DownloadTaskFilterState current,
  required List<DownloadClientOption> clientOptions,
  required ValueChanged<DownloadTaskFilterState> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('mobile-download-filter-drawer'),
    maxHeightFactor: 0.6,
    builder: (_) => AppMobileFilterDrawer<DownloadTaskFilterState>(
      current: current,
      initial: DownloadTaskFilterState.initial,
      isDefault: (value) => value.isDefault,
      onChanged: onChanged,
      scrollViewKey: const Key('mobile-download-filter-scroll-view'),
      contentBuilder: (context, local, onApply) => DownloadTaskFilterSections(
        filter: local,
        clientOptions: clientOptions,
        onChanged: onApply,
        keyPrefix: 'mobile-download-filter',
        showTitle: true,
        searchLabel: AppLocalizations.of(context).downloadMovieNumberLabel,
        searchToSectionSpacing: context.appSpacing.md,
      ),
    ),
  );
}

String downloadTaskFilterSummary(
  DownloadTaskFilterState filter,
  List<DownloadClientOption> clientOptions,
  AppLocalizations l10n,
) {
  final values = <String>[filter.stateFilter.label(l10n)];
  if (filter.normalizedSearch.isNotEmpty) {
    values.add(filter.normalizedSearch);
  }
  final clientId = filter.clientId;
  if (clientId != null) {
    final client = clientOptions.where((item) => item.id == clientId);
    values.add(
      client.isEmpty ? l10n.downloadFilterClientSpecified : client.first.name,
    );
  }
  return values.join(' · ');
}
