import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/file_size.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_candidate_selection_summary.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_policy_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

/// 下载选源策略的草稿试跑区块：解析番号、请求预览并展示候选命中与淘汰原因。
class DownloadSelectionPreviewSection extends ConsumerStatefulWidget {
  const DownloadSelectionPreviewSection({
    super.key,
    required this.onValidateRules,
    required this.discardRevision,
  });

  final bool Function() onValidateRules;
  final int discardRevision;

  @override
  ConsumerState<DownloadSelectionPreviewSection> createState() =>
      _DownloadSelectionPreviewSectionState();
}

class _DownloadSelectionPreviewSectionState
    extends ConsumerState<DownloadSelectionPreviewSection> {
  final TextEditingController _movieController = TextEditingController();
  int _syncedVersion = -1;
  int _inputVersion = 0;
  bool _isParsing = false;
  String? _validationMessage;
  String? _normalizedMovieNumber;

  @override
  void didUpdateWidget(covariant DownloadSelectionPreviewSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.discardRevision != widget.discardRevision) {
      _inputVersion++;
      _validationMessage = null;
      _normalizedMovieNumber = null;
    }
  }

  @override
  void dispose() {
    _inputVersion++;
    _movieController.dispose();
    super.dispose();
  }

  bool _isCurrentInput(int version, String rawMovieNumber) {
    return mounted &&
        version == _inputVersion &&
        _movieController.text.trim() == rawMovieNumber;
  }

  Future<void> _runPreview(DownloadSelectionPolicyState state) async {
    if (_isParsing || state.isPreviewing) return;
    if (!widget.onValidateRules()) return;
    final l10n = AppLocalizations.of(context);
    final rawMovieNumber = _movieController.text.trim();
    if (rawMovieNumber.isEmpty) {
      setState(() {
        _validationMessage = l10n.downloadSelectionMovieNumberRequired;
      });
      return;
    }
    final version = _inputVersion;
    setState(() {
      _validationMessage = null;
      _normalizedMovieNumber = null;
      _isParsing = true;
    });
    try {
      final parsed = await ref
          .read(moviesApiProvider)
          .parseMovieNumber(query: rawMovieNumber);
      if (!_isCurrentInput(version, rawMovieNumber)) return;
      final movieNumber = parsed.movieNumber?.trim() ?? '';
      if (!parsed.parsed || movieNumber.isEmpty) {
        setState(() {
          _validationMessage = l10n.downloadMovieNumberUnrecognized;
        });
        return;
      }
      setState(() {
        _normalizedMovieNumber = movieNumber;
        _isParsing = false;
      });
      await ref
          .read(downloadSelectionPolicyProvider.notifier)
          .preview(movieNumber, inputMovieNumber: rawMovieNumber);
    } catch (error) {
      if (!_isCurrentInput(version, rawMovieNumber)) return;
      setState(() {
        _validationMessage = apiErrorMessage(
          error,
          fallback: l10n.downloadMovieNumberQueryFailed,
          l10n: l10n,
        );
      });
    } finally {
      if (mounted && _isParsing) {
        setState(() => _isParsing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(downloadSelectionPolicyProvider).value;
    if (state == null) return const SizedBox.shrink();
    if (_syncedVersion != state.saved.version) {
      _syncedVersion = state.saved.version;
      final savedPreviewNumber = state.previewMovieNumber;
      if (savedPreviewNumber != null && savedPreviewNumber.isNotEmpty) {
        _movieController.text = savedPreviewNumber;
      }
    }

    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final preview = state.preview;
    final busy = _isParsing || state.isPreviewing;

    return AppSettingsGroup(
      key: const Key('download-selection-preview-section'),
      header: l10n.downloadSelectionPreviewSection,
      footer: l10n.downloadSelectionPreviewHint,
      children: [
        DownloadSelectionSectionPadding(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fieldWithError = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    fieldKey: const Key(
                      'download-selection-preview-movie-number',
                    ),
                    controller: _movieController,
                    label: l10n.downloadSelectionMovieNumber,
                    hintText: l10n.downloadSelectionMovieNumberHint,
                    helperText: _normalizedMovieNumber == null
                        ? null
                        : l10n.downloadSelectionMovieNumberRecognized(
                            _normalizedMovieNumber!,
                          ),
                    textInputAction: TextInputAction.search,
                    onChanged: (_) {
                      _inputVersion++;
                      if (_validationMessage != null ||
                          _normalizedMovieNumber != null) {
                        setState(() {
                          _validationMessage = null;
                          _normalizedMovieNumber = null;
                        });
                      }
                      ref
                          .read(downloadSelectionPolicyProvider.notifier)
                          .clearPreview();
                    },
                    onFieldSubmitted: (_) => unawaited(_runPreview(state)),
                  ),
                  if (_validationMessage != null) ...[
                    SizedBox(height: spacing.xs),
                    Text(
                      _validationMessage!,
                      style: context.appText.captionWarning,
                    ),
                  ],
                ],
              );
              final button = AppButton(
                key: const Key('download-selection-preview-button'),
                label: busy
                    ? l10n.downloadSelectionPreviewing
                    : l10n.downloadSelectionRunPreview,
                variant: AppButtonVariant.primary,
                isLoading: busy,
                onPressed: busy ? null : () => unawaited(_runPreview(state)),
              );
              if (constraints.maxWidth <
                  context.appLayoutTokens.breakpointMedium) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    fieldWithError,
                    SizedBox(height: spacing.sm),
                    button,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: fieldWithError),
                  SizedBox(width: spacing.sm),
                  Padding(
                    padding: EdgeInsets.only(top: spacing.xl),
                    child: button,
                  ),
                ],
              );
            },
          ),
        ),
        if (state.previewError != null)
          DownloadSelectionSectionPadding(
            child: AppInlineErrorBanner(
              key: const Key('download-selection-preview-error'),
              message: state.previewError!,
              tone: AppInlineErrorTone.error,
            ),
          ),
        DownloadSelectionSectionPadding(
          child: preview != null
              ? _PreviewResult(preview: preview)
              : state.isPreviewing
              ? const SizedBox.shrink()
              : Text(
                  l10n.downloadSelectionPreviewEmpty,
                  style: context.appText.captionMuted,
                ),
        ),
      ],
    );
  }
}

class _PreviewResult extends StatelessWidget {
  const _PreviewResult({required this.preview});

  final DownloadSelectionPreviewDto preview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Column(
      key: const Key('download-selection-preview-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.xs,
          children: [
            AppPill(
              label: l10n.downloadSelectionPreviewRaw(
                preview.rawCandidateCount,
              ),
              size: AppPillSize.compact,
            ),
            AppPill(
              label: l10n.downloadSelectionPreviewSystem(
                preview.systemCandidateCount,
              ),
              size: AppPillSize.compact,
              tone: AppPillTone.neutral,
            ),
            AppPill(
              label: l10n.downloadSelectionPreviewEligible(
                preview.eligibleCandidateCount,
              ),
              size: AppPillSize.compact,
              tone: AppPillTone.primary,
            ),
            AppPill(
              label: l10n.downloadSelectionPreviewFiltered(
                preview.policyFilteredCount,
              ),
              size: AppPillSize.compact,
              tone: preview.policyFilteredCount > 0
                  ? AppPillTone.warning
                  : AppPillTone.neutral,
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        if (preview.candidates.isEmpty)
          AppEmptyState(message: l10n.downloadSelectionPreviewNoCandidates)
        else
          for (var index = 0; index < preview.candidates.length; index++) ...[
            if (index > 0) SizedBox(height: spacing.sm),
            _PreviewCandidateCard(
              index: index,
              candidate: preview.candidates[index],
              selected:
                  preview.selectedSourceUri != null &&
                  preview.selectedSourceUri ==
                      preview.candidates[index].sourceUri,
            ),
          ],
      ],
    );
  }
}

class _PreviewCandidateCard extends StatelessWidget {
  const _PreviewCandidateCard({
    required this.index,
    required this.candidate,
    required this.selected,
  });

  final int index;
  final DownloadCandidateDto candidate;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final evaluation = candidate.selectionEvaluation;
    return Container(
      key: Key('download-selection-preview-candidate-$index'),
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: selected
            ? context.appColors.selectionSurface
            : context.appColors.surfaceMuted,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(
          color: selected
              ? context.appColors.selectionBorder
              : context.appColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selected) ...[
            AppBadge(
              label: AppLocalizations.of(
                context,
              ).downloadSelectionPreviewSelected,
              tone: AppBadgeTone.primary,
              size: AppBadgeSize.compact,
            ),
            SizedBox(height: spacing.sm),
          ],
          Text(candidate.title, style: context.appText.body),
          SizedBox(height: spacing.xs),
          Wrap(
            spacing: spacing.md,
            runSpacing: spacing.xs,
            children: [
              Text(candidate.indexerName, style: context.appText.caption),
              Text(
                formatFileSize(candidate.sizeBytes),
                style: context.appText.caption,
              ),
              Text(
                AppLocalizations.of(
                  context,
                ).downloadSelectionSeedersValue(candidate.seeders),
                style: context.appText.caption,
              ),
            ],
          ),
          if (evaluation != null) ...[
            SizedBox(height: spacing.sm),
            DownloadCandidateSelectionSummary(
              evaluation: evaluation,
              showManualHint: false,
            ),
          ],
        ],
      ),
    );
  }
}
