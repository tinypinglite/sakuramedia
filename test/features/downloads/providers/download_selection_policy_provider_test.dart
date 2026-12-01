import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ProviderContainer container;

  setUp(() async {
    bundle = await createTestApiBundle();
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/download-selection-policy',
      body: _policyJson(version: 2),
    );
    container = ProviderContainer(
      overrides: [
        ...bundle.riverpodOverrides(),
        appLocalizationsProvider.overrideWithValue(AppLocalizationsZh()),
      ],
      retry: (_, _) => null,
    );
  });

  tearDown(() {
    container.dispose();
    bundle.dispose();
  });

  test('loads policy, tracks draft and saves expected version', () async {
    final state = await container.read(downloadSelectionPolicyProvider.future);
    expect(state.saved.version, 2);
    expect(state.draft.minSeeders, 1);

    final notifier = container.read(downloadSelectionPolicyProvider.notifier);
    notifier.updateDraft(state.draft.copyWith(minSeeders: 4));
    expect(
      container.read(downloadSelectionPolicyProvider).requireValue.isDirty,
      isTrue,
    );
    notifier.discardDraft();
    expect(
      container.read(downloadSelectionPolicyProvider).requireValue.isDirty,
      isFalse,
    );
    notifier.updateDraft(state.draft.copyWith(minSeeders: 4));

    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/download-selection-policy',
      body: _policyJson(
        version: 3,
        rules: state.draft.copyWith(minSeeders: 4),
      ),
    );

    expect(await notifier.save(), isTrue);
    final putRequest = bundle.adapter.requests.last;
    expect(putRequest.body['expected_version'], 2);
    expect(putRequest.body['rules']['min_seeders'], 4);
    expect(
      container
          .read(downloadSelectionPolicyProvider)
          .requireValue
          .saved
          .version,
      3,
    );
  });

  test('version conflict keeps the draft and exposes conflict state', () async {
    final state = await container.read(downloadSelectionPolicyProvider.future);
    final notifier = container.read(downloadSelectionPolicyProvider.notifier);
    notifier.updateDraft(state.draft.copyWith(minSeeders: 7));
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/download-selection-policy',
      statusCode: 409,
      body: const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'download_selection_policy_version_conflict',
          'message': 'conflict',
        },
      },
    );

    expect(await notifier.save(), isFalse);
    final latest = container.read(downloadSelectionPolicyProvider).requireValue;
    expect(latest.hasVersionConflict, isTrue);
    expect(latest.draft.minSeeders, 7);
    expect(latest.saved.version, 2);
  });

  test('preview ignores an older response after the draft changes', () async {
    final state = await container.read(downloadSelectionPolicyProvider.future);
    final notifier = container.read(downloadSelectionPolicyProvider.notifier);
    final first = Completer<ResponseBody>();
    final second = Completer<ResponseBody>();
    bundle.adapter.enqueueResponder(
      method: 'POST',
      path: '/download-selection-policy/preview',
      responder: (_, _) => first.future,
    );
    bundle.adapter.enqueueResponder(
      method: 'POST',
      path: '/download-selection-policy/preview',
      responder: (_, _) => second.future,
    );

    final firstFuture = notifier.preview('ABC-001');
    notifier.updateDraft(state.draft.copyWith(minSeeders: 2));
    final secondFuture = notifier.preview('ABC-002');

    second.complete(_jsonResponse(_previewJson(rawCount: 2)));
    await secondFuture;
    first.complete(_jsonResponse(_previewJson(rawCount: 1)));
    await firstFuture;

    expect(
      container
          .read(downloadSelectionPolicyProvider)
          .requireValue
          .preview
          ?.rawCandidateCount,
      2,
    );
  });

  test('preview sends the normalized number and keeps the original input', () async {
    await container.read(downloadSelectionPolicyProvider.future);
    bundle.adapter.enqueueJson(
      method: 'POST',
      path: '/download-selection-policy/preview',
      body: _previewJson(rawCount: 2),
    );

    await container
        .read(downloadSelectionPolicyProvider.notifier)
        .preview('ABP-123', inputMovieNumber: 'abp123');

    final latest = container.read(downloadSelectionPolicyProvider).requireValue;
    expect(bundle.adapter.requests.last.body['movie_number'], 'ABP-123');
    expect(latest.previewMovieNumber, 'abp123');
  });
}

Map<String, dynamic> _policyJson({
  required int version,
  DownloadSelectionRulesDto rules = const DownloadSelectionRulesDto(),
}) => <String, dynamic>{
  'rules': rules.toJson(),
  'version': version,
  'created_at': '2026-10-29T12:00:00Z',
  'updated_at': '2026-10-30T12:00:00Z',
};

Map<String, dynamic> _previewJson({required int rawCount}) => <String, dynamic>{
  'draft': true,
  'policy_version': null,
  'raw_candidate_count': rawCount,
  'system_candidate_count': rawCount,
  'eligible_candidate_count': 0,
  'policy_filtered_count': rawCount,
  'rejection_counts': const <String, int>{},
  'selected_source_uri': null,
  'candidates': const <Map<String, dynamic>>[],
};

ResponseBody _jsonResponse(Map<String, dynamic> body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: const <String, List<String>>{
    Headers.contentTypeHeader: <String>[Headers.jsonContentType],
  },
);
