import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/clipboard_copy.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/widgets/download_candidate_selection_summary.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_magnet_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_selectable_text_scroll_configuration.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';

/// 磁力搜索的独立入口（订阅列表等只有番号的场景）：自适应壳 + 同一个面板。
Future<void> showMovieMagnetSearchDialog({
  required BuildContext context,
  required String movieNumber,
}) {
  return showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('movie-magnet-search-dialog'),
    desktopWidth: context.appComponentTokens.movieDetailDialogWidth,
    desktopHeight: context.appComponentTokens.movieDetailDialogMinHeight,
    builder: (_) => MovieDetailInspectorPanel(
      movieNumber: movieNumber,
      selectedMedia: null,
      pane: MovieDetailInspectorPane.magnetSearch,
    ),
  );
}

/// 可嵌入影片详情功能弹窗或独立弹窗的影片磁力搜索内容。
class MovieMagnetSearchPanel extends ConsumerWidget {
  static const double _sortToolbarBreakpoint = 320;

  const MovieMagnetSearchPanel({super.key, required this.movieNumber});

  final String movieNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(movieDetailMagnetProvider(movieNumber));
    final controller = ref.read(
      movieDetailMagnetProvider(movieNumber).notifier,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < _sortToolbarBreakpoint;
        final sortActions = _buildSortActions(
          context,
          state,
          controller,
          compact: compact,
        );
        final searchAction = Align(
          alignment: Alignment.centerRight,
          child: AppButton(
            size: AppButtonSize.xSmall,
            key: const Key('movie-detail-magnet-search-button'),
            label: state.isLoading
                ? AppLocalizations.of(context).widgetMovieMagnetSearching
                : AppLocalizations.of(context).widgetMovieMagnetSearchResources,
            isLoading: state.isLoading,
            variant: AppButtonVariant.primary,
            onPressed: state.isLoading ? null : controller.search,
          ),
        );
        return Padding(
          padding: EdgeInsets.only(
            top: context.appSpacing.md,
            bottom: context.appSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (compact) ...[
                sortActions,
                SizedBox(height: context.appSpacing.sm),
                searchAction,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sortActions,
                    SizedBox(width: context.appSpacing.md),
                    Expanded(child: searchAction),
                  ],
                ),
              SizedBox(height: context.appSpacing.md),
              Expanded(child: _buildContent(context, state, controller)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSortActions(
    BuildContext context,
    MovieDetailMagnetState state,
    MovieDetailMagnet controller, {
    required bool compact,
  }) {
    final l10n = AppLocalizations.of(context);
    final nextDirectionLabel =
        state.selectedSortDirection == MovieDetailMagnetSortDirection.desc
        ? l10n.widgetMovieMagnetSortDescHint
        : l10n.widgetMovieMagnetSortAscHint;
    final selectWidth = compact
        ? context.appLayoutTokens.filterFieldWidthSm - context.appSpacing.xl
        : context.appLayoutTokens.filterFieldWidthSm;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: selectWidth,
          child: AppSelectField<MovieDetailMagnetSortField>(
            key: const Key('movie-detail-magnet-sort-field'),
            value: state.selectedSortField,
            size: AppSelectFieldSize.mini,
            textStyle: context.appText.micro,
            items: MovieDetailMagnetSortField.values
                .map(
                  (value) => DropdownMenuItem<MovieDetailMagnetSortField>(
                    value: value,
                    child: Text(value.labelWith(l10n)),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) controller.setSortField(value);
            },
          ),
        ),
        if (state.selectedSortField.supportsDirection) ...[
          SizedBox(width: context.appSpacing.sm),
          AppIconButton(
            key: const Key('movie-detail-magnet-sort-direction'),
            tooltip: nextDirectionLabel,
            semanticLabel: nextDirectionLabel,
            isSelected: true,
            size: AppIconButtonSize.mini,
            icon: state.selectedSortDirection.isAscending
                ? const Icon(Icons.arrow_upward_rounded)
                : const Icon(Icons.arrow_downward_rounded),
            onPressed: controller.toggleSortDirection,
          ),
        ],
      ],
    );
  }

  Widget _buildContent(
    BuildContext context,
    MovieDetailMagnetState state,
    MovieDetailMagnet controller,
  ) {
    final l10n = AppLocalizations.of(context);
    final items = state.sortedItems;

    if (state.isLoading && items.isEmpty) {
      return const Center(
        child: AppInlineSpinner(
          key: Key('movie-detail-magnet-loading-indicator'),
        ),
      );
    }
    if (state.errorMessage != null) {
      return AppErrorState(
        key: const Key('movie-detail-magnet-error'),
        title: l10n.baseActionFailed,
        message: state.errorMessage!,
        retryKey: const Key('movie-detail-magnet-retry-button'),
        onRetry: controller.search,
        variant: AppStatePanelVariant.section,
      );
    }
    if (!state.hasSearched) {
      return Center(
        child: AppEmptyState(message: l10n.widgetMovieMagnetEmptyHint),
      );
    }
    if (items.isEmpty) {
      return Center(child: AppEmptyState(message: l10n.widgetMovieMagnetEmpty));
    }

    return AppBottomDrawerScrollRegion(
      enabled: AppAdaptiveModalShellScope.maybeIsDrawer(context),
      builder: (context, scrollController) =>
          AppSelectableTextScrollConfiguration(
            child: ListView.separated(
              controller: scrollController,
              itemCount: items.length,
              separatorBuilder: (context, index) =>
                  SizedBox(height: context.appSpacing.md),
              itemBuilder: (context, index) {
                final item = items[index];
                return _MovieMagnetCandidateCard(
                  key: Key('movie-detail-magnet-candidate-$index'),
                  candidate: item,
                  isSubmitting: state.submittingCandidateKey == item.submitKey,
                  copyButtonKey: Key('movie-detail-magnet-copy-$index'),
                  submitButtonKey: Key('movie-detail-magnet-submit-$index'),
                  onSubmit: item.hasDownloadSource
                      ? (clientId) => _submitCandidate(
                          context,
                          controller,
                          item,
                          clientId,
                        )
                      : null,
                );
              },
            ),
          ),
    );
  }

  Future<void> _submitCandidate(
    BuildContext context,
    MovieDetailMagnet controller,
    DownloadCandidateDto item,
    int clientId,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      final response = await controller.submitCandidate(
        item,
        clientId: clientId,
      );
      if (!context.mounted) return;
      final selectedClientName =
          item.selectableDownloadClients
              .where((client) => client.id == clientId)
              .firstOrNull
              ?.name ??
          item.resolvedClientName;
      showToast(
        response.created
            ? l10n.widgetMovieMagnetSubmittedTo(selectedClientName)
            : l10n.widgetMovieMagnetDownloadExists,
        tone: response.created ? AppToastTone.success : AppToastTone.info,
      );
    } catch (error) {
      if (!context.mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.widgetMovieMagnetSubmitFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }
}

class _MovieMagnetCandidateCard extends StatefulWidget {
  const _MovieMagnetCandidateCard({
    super.key,
    required this.candidate,
    required this.isSubmitting,
    required this.copyButtonKey,
    required this.submitButtonKey,
    required this.onSubmit,
  });

  final DownloadCandidateDto candidate;
  final bool isSubmitting;
  final Key copyButtonKey;
  final Key submitButtonKey;
  final ValueChanged<int>? onSubmit;

  @override
  State<_MovieMagnetCandidateCard> createState() =>
      _MovieMagnetCandidateCardState();
}

class _MovieMagnetCandidateCardState extends State<_MovieMagnetCandidateCard> {
  late int _selectedClientId;

  DownloadCandidateDto get candidate => widget.candidate;

  int get _defaultClientId {
    final clients = candidate.selectableDownloadClients;
    return clients.any((client) => client.id == candidate.resolvedClientId)
        ? candidate.resolvedClientId
        : clients.first.id;
  }

  @override
  void initState() {
    super.initState();
    _selectedClientId = _defaultClientId;
  }

  @override
  void didUpdateWidget(covariant _MovieMagnetCandidateCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.candidate.submitKey != candidate.submitKey ||
        !candidate.selectableDownloadClients.any(
          (client) => client.id == _selectedClientId,
        )) {
      _selectedClientId = _defaultClientId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sourceUri = candidate.sourceUri.trim();
    final metaStyle = context.appText.caption;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.appSpacing.lg),
      decoration: BoxDecoration(
        color: context.appColors.surfaceCard,
        borderRadius: context.appRadius.lgBorder,
        border: Border.all(color: context.appColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(candidate.title, style: context.appText.bodySoft),
          SizedBox(height: context.appSpacing.sm),
          Wrap(
            spacing: context.appSpacing.md,
            runSpacing: context.appSpacing.xs,
            children: [
              Text(
                '${l10n.widgetMovieMagnetIndexerLabel}: ${candidate.indexerName}',
                style: metaStyle,
              ),
              Text(
                '${l10n.widgetMovieMagnetTypeLabel}: ${candidate.indexerKind.toUpperCase()}',
                style: metaStyle,
              ),
              Text(
                '${l10n.widgetMovieMagnetSeedersLabel}: ${candidate.seeders}',
                style: metaStyle,
              ),
              Text(
                '${l10n.widgetMovieMagnetSizeLabel}: ${formatFileSize(candidate.sizeBytes)}',
                style: metaStyle,
              ),
            ],
          ),
          if (candidate.selectionEvaluation != null) ...[
            SizedBox(height: context.appSpacing.sm),
            DownloadCandidateSelectionSummary(
              evaluation: candidate.selectionEvaluation!,
            ),
          ],
          if (sourceUri.isNotEmpty) ...[
            SizedBox(height: context.appSpacing.md),
            Container(
              key: const Key('movie-detail-magnet-link'),
              width: double.infinity,
              padding: EdgeInsets.all(context.appSpacing.sm),
              decoration: BoxDecoration(
                color: context.appColors.surfaceMuted,
                borderRadius: context.appRadius.mdBorder,
                border: Border.all(color: context.appColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.widgetMovieMagnetSourceUriLabel,
                          style: context.appText.captionMid,
                        ),
                      ),
                      AppButton(
                        key: widget.copyButtonKey,
                        size: AppButtonSize.xxSmall,
                        label: l10n.commonCopy,
                        icon: const Icon(Icons.copy_rounded),
                        variant: AppButtonVariant.secondary,
                        onPressed: () async {
                          final copied = await copyTextToClipboard(sourceUri);
                          if (context.mounted) {
                            showToast(
                              copied
                                  ? l10n.widgetMovieMagnetUriCopied
                                  : l10n.widgetMovieMagnetCopyFailed,
                              tone: copied
                                  ? AppToastTone.success
                                  : AppToastTone.error,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  SizedBox(height: context.appSpacing.xs),
                  SelectableText(
                    sourceUri,
                    key: const Key('movie-detail-magnet-link-text'),
                    maxLines: 3,
                    style: context.appText.microSoft,
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: context.appSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppSelectField<int>(
                  key: Key('movie-detail-magnet-client-${candidate.submitKey}'),
                  value: _selectedClientId,
                  size: AppSelectFieldSize.compact,
                  items: candidate.selectableDownloadClients
                      .map(
                        (client) => DropdownMenuItem<int>(
                          value: client.id,
                          child: Text(client.name),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: widget.isSubmitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _selectedClientId = value);
                          }
                        },
                ),
              ),
              SizedBox(width: context.appSpacing.md),
              AppButton(
                key: widget.submitButtonKey,
                size: AppButtonSize.xSmall,
                label: candidate.hasDownloadSource
                    ? l10n.widgetMovieMagnetSubmitDownload
                    : l10n.widgetMovieMagnetUriMissing,
                variant: AppButtonVariant.primary,
                isLoading: widget.isSubmitting,
                onPressed: widget.onSubmit == null
                    ? null
                    : () => widget.onSubmit!(_selectedClientId),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
