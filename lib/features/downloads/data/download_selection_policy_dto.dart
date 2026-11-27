import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';

enum DownloadSelectionRanking {
  sizeDesc('size_desc'),
  seedersDesc('seeders_desc'),
  publishedAtDesc('published_at_desc'),
  indexerPriority('indexer_priority');

  const DownloadSelectionRanking(this.apiValue);

  final String apiValue;

  static DownloadSelectionRanking fromApiValue(String value) {
    return values.firstWhere(
      (item) => item.apiValue == value,
      orElse: () => DownloadSelectionRanking.sizeDesc,
    );
  }
}

@immutable
class DownloadSelectionKeywordGroupDto {
  const DownloadSelectionKeywordGroupDto({this.label, required this.terms});

  final String? label;
  final List<String> terms;

  factory DownloadSelectionKeywordGroupDto.fromJson(Map<String, dynamic> json) {
    return DownloadSelectionKeywordGroupDto(
      label: asStringOrNull(json['label'], trim: true),
      terms: asStringList(json['terms'], trim: true),
    );
  }

  Map<String, dynamic> toJson() {
    final trimmed = label?.trim();
    return <String, dynamic>{
      'label': trimmed == null || trimmed.isEmpty ? null : trimmed,
      'terms': terms,
    };
  }
}

@immutable
class DownloadSelectionRulesDto {
  const DownloadSelectionRulesDto({
    this.schemaVersion = 1,
    this.indexerKinds = const <String>[],
    this.indexerNames = const <String>[],
    this.minSizeBytes = 1024 * 1024 * 1024,
    this.maxSizeBytes = 40 * 1024 * 1024 * 1024,
    this.minSeeders = 1,
    this.maxAgeDays,
    this.matchTitle = true,
    this.matchDescription = true,
    this.requiredGroups = const <DownloadSelectionKeywordGroupDto>[],
    this.excludedTerms = const <String>[],
    this.preferredGroups = const <DownloadSelectionKeywordGroupDto>[],
    this.ranking = const <DownloadSelectionRanking>[
      DownloadSelectionRanking.sizeDesc,
    ],
    this.indexerPriorityNames = const <String>[],
  });

  final int schemaVersion;
  final List<String> indexerKinds;
  final List<String> indexerNames;
  final int minSizeBytes;
  final int? maxSizeBytes;
  final int minSeeders;
  final int? maxAgeDays;
  final bool matchTitle;
  final bool matchDescription;
  final List<DownloadSelectionKeywordGroupDto> requiredGroups;
  final List<String> excludedTerms;
  final List<DownloadSelectionKeywordGroupDto> preferredGroups;
  final List<DownloadSelectionRanking> ranking;
  final List<String> indexerPriorityNames;

  factory DownloadSelectionRulesDto.fromJson(Map<String, dynamic> json) {
    final rawRanking = json['ranking'];
    return DownloadSelectionRulesDto(
      schemaVersion: asInt(json['schema_version'], fallback: 1),
      indexerKinds: asStringList(json['indexer_kinds'], trim: true),
      indexerNames: asStringList(json['indexer_names'], trim: true),
      minSizeBytes: asInt(json['min_size_bytes'], fallback: 1024 * 1024 * 1024),
      maxSizeBytes: asIntOrNull(json['max_size_bytes']),
      minSeeders: asInt(json['min_seeders'], fallback: 1),
      maxAgeDays: asIntOrNull(json['max_age_days']),
      matchTitle: json['match_title'] as bool? ?? true,
      matchDescription: json['match_description'] as bool? ?? true,
      requiredGroups: asObjectList(
        json['required_groups'],
        DownloadSelectionKeywordGroupDto.fromJson,
      ),
      excludedTerms: asStringList(json['excluded_terms'], trim: true),
      preferredGroups: asObjectList(
        json['preferred_groups'],
        DownloadSelectionKeywordGroupDto.fromJson,
      ),
      ranking: rawRanking is List && rawRanking.isNotEmpty
          ? rawRanking
                .whereType<String>()
                .map(DownloadSelectionRanking.fromApiValue)
                .toList(growable: false)
          : const <DownloadSelectionRanking>[DownloadSelectionRanking.sizeDesc],
      indexerPriorityNames: asStringList(
        json['indexer_priority_names'],
        trim: true,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'schema_version': schemaVersion,
      'indexer_kinds': indexerKinds,
      'indexer_names': indexerNames,
      'min_size_bytes': minSizeBytes,
      'max_size_bytes': maxSizeBytes,
      'min_seeders': minSeeders,
      'max_age_days': maxAgeDays,
      'match_title': matchTitle,
      'match_description': matchDescription,
      'required_groups': requiredGroups
          .map((group) => group.toJson())
          .toList(growable: false),
      'excluded_terms': excludedTerms,
      'preferred_groups': preferredGroups
          .map((group) => group.toJson())
          .toList(growable: false),
      'ranking': ranking.map((item) => item.apiValue).toList(growable: false),
      'indexer_priority_names': indexerPriorityNames,
    };
  }

  String get semanticFingerprint => jsonEncode(toJson());

  DownloadSelectionRulesDto copyWith({
    int? schemaVersion,
    List<String>? indexerKinds,
    List<String>? indexerNames,
    int? minSizeBytes,
    Object? maxSizeBytes = _sentinel,
    int? minSeeders,
    Object? maxAgeDays = _sentinel,
    bool? matchTitle,
    bool? matchDescription,
    List<DownloadSelectionKeywordGroupDto>? requiredGroups,
    List<String>? excludedTerms,
    List<DownloadSelectionKeywordGroupDto>? preferredGroups,
    List<DownloadSelectionRanking>? ranking,
    List<String>? indexerPriorityNames,
  }) {
    return DownloadSelectionRulesDto(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      indexerKinds: indexerKinds ?? this.indexerKinds,
      indexerNames: indexerNames ?? this.indexerNames,
      minSizeBytes: minSizeBytes ?? this.minSizeBytes,
      maxSizeBytes: identical(maxSizeBytes, _sentinel)
          ? this.maxSizeBytes
          : maxSizeBytes as int?,
      minSeeders: minSeeders ?? this.minSeeders,
      maxAgeDays: identical(maxAgeDays, _sentinel)
          ? this.maxAgeDays
          : maxAgeDays as int?,
      matchTitle: matchTitle ?? this.matchTitle,
      matchDescription: matchDescription ?? this.matchDescription,
      requiredGroups: requiredGroups ?? this.requiredGroups,
      excludedTerms: excludedTerms ?? this.excludedTerms,
      preferredGroups: preferredGroups ?? this.preferredGroups,
      ranking: ranking ?? this.ranking,
      indexerPriorityNames: indexerPriorityNames ?? this.indexerPriorityNames,
    );
  }
}

@immutable
class DownloadSelectionPolicyDto {
  const DownloadSelectionPolicyDto({
    required this.rules,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
  });

  final DownloadSelectionRulesDto rules;
  final int version;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory DownloadSelectionPolicyDto.fromJson(Map<String, dynamic> json) {
    final rawRules = asMapOrNull(json['rules']);
    return DownloadSelectionPolicyDto(
      rules: rawRules == null
          ? const DownloadSelectionRulesDto()
          : DownloadSelectionRulesDto.fromJson(rawRules),
      version: asInt(json['version'], fallback: 1),
      createdAt: asDateTime(json['created_at']),
      updatedAt: asDateTime(json['updated_at']),
    );
  }
}

@immutable
class DownloadSelectionPreviewDto {
  const DownloadSelectionPreviewDto({
    required this.draft,
    required this.policyVersion,
    required this.rawCandidateCount,
    required this.systemCandidateCount,
    required this.eligibleCandidateCount,
    required this.policyFilteredCount,
    required this.rejectionCounts,
    required this.selectedSourceUri,
    required this.candidates,
  });

  final bool draft;
  final int? policyVersion;
  final int rawCandidateCount;
  final int systemCandidateCount;
  final int eligibleCandidateCount;
  final int policyFilteredCount;
  final Map<String, int> rejectionCounts;
  final String? selectedSourceUri;
  final List<DownloadCandidateDto> candidates;

  factory DownloadSelectionPreviewDto.fromJson(Map<String, dynamic> json) {
    final rawCounts = asMapOrNull(json['rejection_counts']);
    return DownloadSelectionPreviewDto(
      draft: asBool(json['draft']),
      policyVersion: asIntOrNull(json['policy_version']),
      rawCandidateCount: asInt(json['raw_candidate_count']),
      systemCandidateCount: asInt(json['system_candidate_count']),
      eligibleCandidateCount: asInt(json['eligible_candidate_count']),
      policyFilteredCount: asInt(json['policy_filtered_count']),
      rejectionCounts: <String, int>{
        if (rawCounts != null)
          for (final entry in rawCounts.entries)
            if (entry.value is int) entry.key: entry.value as int,
      },
      selectedSourceUri: asStringOrNull(json['selected_source_uri']),
      candidates: asObjectList(
        json['candidates'],
        DownloadCandidateDto.fromJson,
      ),
    );
  }
}

const Object _sentinel = Object();
