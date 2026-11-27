import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

@immutable
class DownloadSelectionPolicyState {
  const DownloadSelectionPolicyState({
    required this.saved,
    required this.draft,
    this.isSaving = false,
    this.hasVersionConflict = false,
    this.preview,
    this.isPreviewing = false,
    this.previewError,
    this.previewMovieNumber,
  });

  factory DownloadSelectionPolicyState.fromPolicy(
    DownloadSelectionPolicyDto policy,
  ) => DownloadSelectionPolicyState(saved: policy, draft: policy.rules);

  final DownloadSelectionPolicyDto saved;
  final DownloadSelectionRulesDto draft;
  final bool isSaving;
  final bool hasVersionConflict;
  final DownloadSelectionPreviewDto? preview;
  final bool isPreviewing;
  final String? previewError;
  final String? previewMovieNumber;

  bool get isDirty =>
      saved.rules.semanticFingerprint != draft.semanticFingerprint;

  DownloadSelectionPolicyState copyWith({
    DownloadSelectionRulesDto? draft,
    bool? isSaving,
    bool? hasVersionConflict,
    DownloadSelectionPreviewDto? preview,
    bool? isPreviewing,
    String? previewError,
    String? previewMovieNumber,
    bool clearPreview = false,
    bool clearPreviewError = false,
  }) {
    return DownloadSelectionPolicyState(
      saved: saved,
      draft: draft ?? this.draft,
      isSaving: isSaving ?? this.isSaving,
      hasVersionConflict: hasVersionConflict ?? this.hasVersionConflict,
      preview: clearPreview ? preview : (preview ?? this.preview),
      isPreviewing: clearPreview
          ? (isPreviewing ?? false)
          : (isPreviewing ?? this.isPreviewing),
      previewError: (clearPreview || clearPreviewError)
          ? previewError
          : (previewError ?? this.previewError),
      previewMovieNumber: clearPreview
          ? previewMovieNumber
          : (previewMovieNumber ?? this.previewMovieNumber),
    );
  }
}

final downloadSelectionPolicyProvider =
    AsyncNotifierProvider<
      DownloadSelectionPolicy,
      DownloadSelectionPolicyState
    >(DownloadSelectionPolicy.new, retry: kNoAsyncNotifierRetry);

class DownloadSelectionPolicy
    extends AsyncNotifier<DownloadSelectionPolicyState> {
  int _previewGeneration = 0;

  static const versionConflictCode =
      'download_selection_policy_version_conflict';

  Future<DownloadSelectionPolicyState> _fetchPolicy() async {
    final policy = await ref
        .read(downloadSelectionPolicyApiProvider)
        .getPolicy();
    return DownloadSelectionPolicyState.fromPolicy(policy);
  }

  @override
  Future<DownloadSelectionPolicyState> build() async {
    invalidateOnSessionChange(ref);
    return _fetchPolicy();
  }

  Future<void> reload() async {
    _previewGeneration++;
    state = const AsyncLoading<DownloadSelectionPolicyState>();
    final next = await AsyncValue.guard(_fetchPolicy);
    if (ref.mounted) state = next;
  }

  void mutateDraft(
    DownloadSelectionRulesDto Function(DownloadSelectionRulesDto rules)
    transform,
  ) {
    final current = state.value;
    if (current != null) updateDraft(transform(current.draft));
  }

  void updateDraft(DownloadSelectionRulesDto rules) {
    final current = state.value;
    if (current == null || current.isSaving) return;
    if (current.draft.semanticFingerprint == rules.semanticFingerprint) return;
    _previewGeneration++;
    state = AsyncData(
      current.copyWith(
        draft: rules,
        hasVersionConflict: false,
        clearPreview: true,
      ),
    );
  }

  void discardDraft() {
    final current = state.value;
    if (current == null || current.isSaving) return;
    _previewGeneration++;
    state = AsyncData(
      current.copyWith(
        draft: current.saved.rules,
        hasVersionConflict: false,
        clearPreview: true,
      ),
    );
  }

  Future<bool> save() async {
    final current = state.value;
    if (current == null || current.isSaving || !current.isDirty) return true;
    state = AsyncData(
      current.copyWith(isSaving: true, hasVersionConflict: false),
    );
    try {
      final saved = await ref
          .read(downloadSelectionPolicyApiProvider)
          .updatePolicy(
            expectedVersion: current.saved.version,
            rules: current.draft,
          );
      if (ref.mounted) {
        state = AsyncData(DownloadSelectionPolicyState.fromPolicy(saved));
      }
      return true;
    } on ApiException catch (error) {
      if (!ref.mounted) return false;
      final conflict = error.error?.code == versionConflictCode;
      state = AsyncData(
        current.copyWith(isSaving: false, hasVersionConflict: conflict),
      );
      if (conflict) return false;
      rethrow;
    } catch (_) {
      if (ref.mounted) {
        state = AsyncData(current.copyWith(isSaving: false));
      }
      rethrow;
    }
  }

  void clearPreview() {
    final current = state.value;
    if (current == null) return;
    if (current.preview == null &&
        current.previewError == null &&
        current.previewMovieNumber == null &&
        !current.isPreviewing) {
      return;
    }
    _previewGeneration++;
    state = AsyncData(current.copyWith(clearPreview: true));
  }

  Future<void> preview(String movieNumber, {String? inputMovieNumber}) async {
    final current = state.value;
    final normalized = movieNumber.trim();
    final input = (inputMovieNumber ?? movieNumber).trim();
    if (current == null || normalized.isEmpty || current.isPreviewing) return;
    final generation = ++_previewGeneration;
    state = AsyncData(
      current.copyWith(
        clearPreview: true,
        isPreviewing: true,
        previewMovieNumber: input,
      ),
    );
    try {
      final result = await ref
          .read(downloadSelectionPolicyApiProvider)
          .preview(movieNumber: normalized, rules: current.draft);
      if (!ref.mounted || generation != _previewGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          preview: result,
          isPreviewing: false,
          clearPreviewError: true,
        ),
      );
    } catch (error) {
      if (!ref.mounted || generation != _previewGeneration) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          isPreviewing: false,
          previewError: ref.apiErrorMessage(
            error,
            fallback: ref
                .read(appLocalizationsProvider)
                .downloadSelectionPreviewFailed,
          ),
        ),
      );
    }
  }
}
