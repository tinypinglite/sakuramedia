import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_resource_library_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 资源库移动抽屉筛选面板：搜索 + 协议多选 + 状态 + 下载器 + 索引器 + 开关。
class DownloadResourceFilterSections extends StatefulWidget {
  const DownloadResourceFilterSections({
    super.key,
    required this.filter,
    required this.protocolCounts,
    required this.clients,
    required this.availableIndexers,
    required this.hasDeletedClients,
    required this.onChanged,
  });

  final DownloadResourceFilterState filter;
  final DownloadResourceProtocolCountsDto protocolCounts;
  final List<DownloadResourceClientTarget> clients;
  final List<String> availableIndexers;
  final bool hasDeletedClients;
  final ValueChanged<DownloadResourceFilterState> onChanged;

  @override
  State<DownloadResourceFilterSections> createState() =>
      _DownloadResourceFilterSectionsState();
}

class _DownloadResourceFilterSectionsState
    extends State<DownloadResourceFilterSections> {
  late final TextEditingController _searchController;
  late String _attachedSearch;

  @override
  void initState() {
    super.initState();
    _attachedSearch = widget.filter.search;
    _searchController = TextEditingController(text: widget.filter.search);
  }

  @override
  void didUpdateWidget(covariant DownloadResourceFilterSections oldWidget) {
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
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final filter = widget.filter;

    final clientOptions = <DownloadResourceClientFilter>[
      const DownloadResourceClientFilter.all(),
      for (final client in widget.clients)
        DownloadResourceClientFilter.client(client.id),
      if (widget.hasDeletedClients || filter.clientFilter.deletedOnly)
        const DownloadResourceClientFilter.deletedOnly(),
    ];
    final clientById = <int, DownloadResourceClientTarget>{
      for (final client in widget.clients) client.id: client,
    };

    final indexerOptions = <String?>[
      null,
      ...widget.availableIndexers,
      if (filter.indexerName != null &&
          !widget.availableIndexers.contains(filter.indexerName))
        filter.indexerName,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.downloadResourceFilterTitle, style: context.appText.title),
        SizedBox(height: spacing.lg),
        AppTextField(
          controller: _searchController,
          hintText: l10n.downloadResourceSearchHint,
          textInputAction: TextInputAction.search,
          onFieldSubmitted: _submitSearch,
        ),
        SizedBox(height: spacing.lg),
        Text(
          l10n.downloadResourceFilterProtocolLabel,
          style: context.appText.captionMid.copyWith(
            color: context.appTextPalette.secondary,
          ),
        ),
        SizedBox(height: spacing.sm),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: [
            AppFilterChip(
              label: l10n.downloadResourceProtocolAll,
              selected: filter.protocols.isEmpty,
              onPressed: () => widget.onChanged(
                filter.copyWith(protocols: const <DownloadResourceProtocol>{}),
              ),
            ),
            for (final protocol in DownloadResourceProtocol.values)
              AppFilterChip(
                label: l10n.downloadResourceProtocolWithCount(
                  protocol.label(l10n),
                  widget.protocolCounts.countFor(protocol),
                ),
                selected: filter.protocols.contains(protocol),
                onPressed: () =>
                    widget.onChanged(filter.toggleProtocol(protocol)),
              ),
          ],
        ),
        SizedBox(height: spacing.lg),
        AppFilterChoiceSection<DownloadResourceAvailability?>(
          title: l10n.downloadResourceFilterAvailabilityLabel,
          items: <AppSegmentedItem<DownloadResourceAvailability?>>[
            AppSegmentedItem(
              value: null,
              label: l10n.downloadResourceAvailabilityAll,
            ),
            for (final value in DownloadResourceAvailability.values)
              AppSegmentedItem(value: value, label: value.label(l10n)),
          ],
          selected: filter.availability,
          onChanged: (value) =>
              widget.onChanged(filter.copyWith(availability: value)),
        ),
        if (clientOptions.length >= 2) ...[
          SizedBox(height: spacing.lg),
          AppFilterOptionSection<DownloadResourceClientFilter>(
            title: l10n.downloadClientFilterLabel,
            options: clientOptions,
            selectedValue: filter.clientFilter,
            labelBuilder: (option) {
              if (option.isAll) return l10n.downloadFilterAllClients;
              if (option.deletedOnly) {
                return l10n.downloadResourceFilterDeletedClients;
              }
              final client = clientById[option.clientId];
              return client?.displayLabel(l10n) ??
                  l10n.downloadFilterClientSpecified;
            },
            onSelected: (value) =>
                widget.onChanged(filter.copyWith(clientFilter: value)),
          ),
        ],
        if (indexerOptions.length >= 2) ...[
          SizedBox(height: spacing.lg),
          AppFilterOptionSection<String?>(
            title: l10n.downloadResourceFilterIndexerLabel,
            options: indexerOptions,
            selectedValue: filter.indexerName,
            labelBuilder: (indexer) => indexer == null
                ? l10n.downloadResourceFilterAllIndexers
                : downloadResourceIndexerLabel(indexer, l10n),
            onSelected: (value) =>
                widget.onChanged(filter.copyWith(indexerName: value)),
          ),
        ],
        SizedBox(height: spacing.lg),
        Text(
          l10n.downloadResourceFilterOptionsLabel,
          style: context.appText.captionMid.copyWith(
            color: context.appTextPalette.secondary,
          ),
        ),
        SizedBox(height: spacing.xs),
        _ToggleOptionRow(
          label: l10n.downloadResourceFilterIncludeBlacklisted,
          value: filter.includeBlacklisted,
          onChanged: (value) =>
              widget.onChanged(filter.copyWith(includeBlacklisted: value)),
        ),
        _ToggleOptionRow(
          label: l10n.downloadResourceFilterIncludeFailedOnly,
          value: filter.includeFailedOnly,
          onChanged: (value) =>
              widget.onChanged(filter.copyWith(includeFailedOnly: value)),
        ),
      ],
    );
  }
}

class _ToggleOptionRow extends StatelessWidget {
  const _ToggleOptionRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AppInteractiveSurface(
      onTap: () => onChanged(!value),
      focusRingRadius: context.appRadius.smBorder,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Row(
          children: [
            Checkbox(
              value: value,
              onChanged: (next) => onChanged(next ?? false),
            ),
            SizedBox(width: spacing.xs),
            Expanded(child: Text(label, style: context.appText.caption)),
          ],
        ),
      ),
    );
  }
}

Future<void> showDownloadResourceFilterDrawer(
  BuildContext context, {
  required DownloadResourceFilterState current,
  required DownloadResourceProtocolCountsDto protocolCounts,
  required List<DownloadResourceClientTarget> clients,
  required List<String> availableIndexers,
  required bool hasDeletedClients,
  required ValueChanged<DownloadResourceFilterState> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('mobile-download-resource-filter-drawer'),
    maxHeightFactor: 0.85,
    builder: (_) => AppMobileFilterDrawer<DownloadResourceFilterState>(
      current: current,
      initial: DownloadResourceFilterState.initial,
      isDefault: (value) => value.isDefault,
      onChanged: onChanged,
      contentBuilder: (context, local, onApply) =>
          DownloadResourceFilterSections(
            filter: local,
            protocolCounts: protocolCounts,
            clients: clients,
            availableIndexers: availableIndexers,
            hasDeletedClients: hasDeletedClients,
            onChanged: onApply,
          ),
    ),
  );
}

String downloadResourceFilterSummary(
  DownloadResourceFilterState filter,
  List<DownloadResourceClientTarget> clients,
  AppLocalizations l10n,
) {
  final parts = <String>[];
  if (filter.protocols.isNotEmpty) {
    parts.add([for (final p in filter.protocols) p.label(l10n)].join(' / '));
  }
  if (filter.availability != null) {
    parts.add(filter.availability!.label(l10n));
  }
  if (filter.clientFilter.deletedOnly) {
    parts.add(l10n.downloadResourceFilterDeletedClients);
  } else if (filter.clientFilter.clientId != null) {
    final matched = clients
        .where((c) => c.id == filter.clientFilter.clientId)
        .firstOrNull;
    parts.add(matched?.name ?? l10n.downloadFilterClientSpecified);
  }
  if (filter.indexerName != null) {
    parts.add(downloadResourceIndexerLabel(filter.indexerName!, l10n));
  }
  if (filter.normalizedSearch.isNotEmpty) {
    parts.add(filter.normalizedSearch);
  }
  if (filter.includeBlacklisted) {
    parts.add(l10n.downloadResourceFilterIncludeBlacklisted);
  }
  if (filter.includeFailedOnly) {
    parts.add(l10n.downloadResourceFilterIncludeFailedOnly);
  }
  if (parts.isEmpty) {
    return l10n.downloadTabResourceLibrary;
  }
  return parts.join(' · ');
}
