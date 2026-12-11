import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';

enum ActorSubscriptionStatus { all, subscribed, unsubscribed }

extension ActorSubscriptionStatusApi on ActorSubscriptionStatus {
  String get apiValue => switch (this) {
    ActorSubscriptionStatus.all => 'all',
    ActorSubscriptionStatus.subscribed => 'subscribed',
    ActorSubscriptionStatus.unsubscribed => 'unsubscribed',
  };
}

enum ActorGender { all, female, male }

extension ActorGenderApi on ActorGender {
  String get apiValue => switch (this) {
    ActorGender.all => 'all',
    ActorGender.female => 'female',
    ActorGender.male => 'male',
  };
}

enum ActorSortField {
  subscribedAt,
  name,
  movieCount,
  playableMovieCount,
  age,
  heightCm,
  bustCm,
  waistCm,
  hipsCm,
  waistHipRatio,
  cup,
}

extension ActorSortFieldApi on ActorSortField {
  String get apiValue => switch (this) {
    ActorSortField.subscribedAt => 'subscribed_at',
    ActorSortField.name => 'name',
    ActorSortField.movieCount => 'movie_count',
    ActorSortField.playableMovieCount => 'playable_movie_count',
    ActorSortField.age => 'age',
    ActorSortField.heightCm => 'height_cm',
    ActorSortField.bustCm => 'bust_cm',
    ActorSortField.waistCm => 'waist_cm',
    ActorSortField.hipsCm => 'hips_cm',
    ActorSortField.waistHipRatio => 'waist_hip_ratio',
    ActorSortField.cup => 'cup',
  };
}

class ActorListItemDto {
  const ActorListItemDto({
    required this.id,
    required this.name,
    required this.aliasName,
    required this.profileImage,
    required this.isSubscribed,
    this.apiDisplayName,
    this.movieCount = 0,
    this.age,
    this.birthday,
    this.heightCm,
    this.bustCm,
    this.waistCm,
    this.hipsCm,
    this.cup,
  });

  final int id;
  final String name;
  final String aliasName;
  final MovieImageDto? profileImage;
  final bool isSubscribed;
  final String? apiDisplayName;
  final int movieCount;
  final int? age;
  final DateTime? birthday;
  final int? heightCm;
  final int? bustCm;
  final int? waistCm;
  final int? hipsCm;
  final String? cup;

  String get displayName {
    final normalized = apiDisplayName?.trim();
    if (normalized != null && normalized.isNotEmpty) {
      return normalized;
    }
    return aliasName.trim().isNotEmpty ? aliasName : name;
  }

  /// 按 `/` 拆出全部去重后的别名，排除与主名重复的条目。
  List<String> get secondaryAliases {
    final primaryKey = name.trim().toLowerCase();
    final seen = <String>{if (primaryKey.isNotEmpty) primaryKey};
    final result = <String>[];
    for (final raw in aliasName.split('/')) {
      final cleaned = raw.trim();
      if (cleaned.isEmpty) continue;
      final key = cleaned.toLowerCase();
      if (seen.add(key)) {
        result.add(cleaned);
      }
    }
    return result;
  }

  ActorListItemDto copyWith({bool? isSubscribed}) {
    return ActorListItemDto(
      id: id,
      name: name,
      aliasName: aliasName,
      profileImage: profileImage,
      isSubscribed: isSubscribed ?? this.isSubscribed,
      apiDisplayName: apiDisplayName,
      movieCount: movieCount,
      age: age,
      birthday: birthday,
      heightCm: heightCm,
      bustCm: bustCm,
      waistCm: waistCm,
      hipsCm: hipsCm,
      cup: cup,
    );
  }

  factory ActorListItemDto.fromJson(Map<String, dynamic> json) {
    return ActorListItemDto(
      id: asInt(json['id']),
      name: json['name'] as String? ?? '',
      aliasName: json['alias_name'] as String? ?? '',
      profileImage: movieImageFromJson(json['profile_image']),
      isSubscribed: json['is_subscribed'] as bool? ?? false,
      apiDisplayName: json['display_name'] as String?,
      movieCount: asInt(json['movie_count']),
      age: asIntOrNull(json['age']),
      birthday: asDateTime(json['birthday']),
      heightCm: asIntOrNull(json['height_cm']),
      bustCm: asIntOrNull(json['bust_cm']),
      waistCm: asIntOrNull(json['waist_cm']),
      hipsCm: asIntOrNull(json['hips_cm']),
      cup: asStringOrNull(json['cup'], trim: true),
    );
  }
}

class ActorDetailDto {
  const ActorDetailDto({
    required this.summary,
    this.gender = 0,
    this.birthday,
    this.age,
    this.heightCm,
    this.bustCm,
    this.waistCm,
    this.hipsCm,
    this.cup,
    this.birthplace,
    this.bloodType,
    this.displayNameOverride,
    this.hasProfileImageOverride = false,
    this.mutationRevision = 0,
    this.manualFields = const <String>[],
  });

  final ActorListItemDto summary;
  final int gender;
  final DateTime? birthday;
  final int? age;
  final int? heightCm;
  final int? bustCm;
  final int? waistCm;
  final int? hipsCm;
  final String? cup;
  final String? birthplace;
  final String? bloodType;
  final String? displayNameOverride;
  final bool hasProfileImageOverride;
  final int mutationRevision;
  final List<String> manualFields;

  ActorDetailDto copyWith({ActorListItemDto? summary}) {
    return ActorDetailDto(
      summary: summary ?? this.summary,
      gender: gender,
      birthday: birthday,
      age: age,
      heightCm: heightCm,
      bustCm: bustCm,
      waistCm: waistCm,
      hipsCm: hipsCm,
      cup: cup,
      birthplace: birthplace,
      bloodType: bloodType,
      displayNameOverride: displayNameOverride,
      hasProfileImageOverride: hasProfileImageOverride,
      mutationRevision: mutationRevision,
      manualFields: manualFields,
    );
  }

  factory ActorDetailDto.fromJson(Map<String, dynamic> json) {
    return ActorDetailDto(
      summary: ActorListItemDto.fromJson(json),
      gender: asInt(json['gender']),
      birthday: asDateTime(json['birthday']),
      age: asIntOrNull(json['age']),
      heightCm: asIntOrNull(json['height_cm']),
      bustCm: asIntOrNull(json['bust_cm']),
      waistCm: asIntOrNull(json['waist_cm']),
      hipsCm: asIntOrNull(json['hips_cm']),
      cup: asStringOrNull(json['cup'], trim: true),
      birthplace: asStringOrNull(json['birthplace'], trim: true),
      bloodType: asStringOrNull(json['blood_type'], trim: true),
      displayNameOverride: asStringOrNull(
        json['display_name_override'],
        trim: true,
      ),
      hasProfileImageOverride:
          json['has_profile_image_override'] as bool? ?? false,
      mutationRevision: asInt(json['mutation_revision']),
      manualFields: asStringList(json['manual_fields'], trim: true),
    );
  }
}

enum ActorMergeCandidateReason {
  gfriendsAlias,
  similarName,
  sameBirthday,
  recentView;

  static ActorMergeCandidateReason? tryParse(String? value) => switch (value) {
    'gfriends_alias' => ActorMergeCandidateReason.gfriendsAlias,
    'similar_name' => ActorMergeCandidateReason.similarName,
    'same_birthday' => ActorMergeCandidateReason.sameBirthday,
    'recent_view' => ActorMergeCandidateReason.recentView,
    _ => null,
  };
}

class ActorMergeCandidateDto {
  const ActorMergeCandidateDto({
    required this.actor,
    this.reasons = const <ActorMergeCandidateReason>[],
  });

  final ActorListItemDto actor;
  final List<ActorMergeCandidateReason> reasons;

  factory ActorMergeCandidateDto.fromJson(Map<String, dynamic> json) {
    final rawReasons = json['reasons'];
    final reasons = rawReasons is List
        ? rawReasons
              .whereType<String>()
              .map(ActorMergeCandidateReason.tryParse)
              .whereType<ActorMergeCandidateReason>()
              .toList()
        : const <ActorMergeCandidateReason>[];
    return ActorMergeCandidateDto(
      actor: ActorListItemDto.fromJson(asMap(json['actor'])),
      reasons: reasons,
    );
  }
}

class ActorCandidateDto {
  const ActorCandidateDto({
    required this.candidateId,
    required this.name,
    required this.aliasNames,
    required this.avatarUrl,
    required this.existingActorId,
  });

  final String candidateId;
  final String name;
  final List<String> aliasNames;
  final String? avatarUrl;
  final int? existingActorId;

  ActorCandidateDto copyWith({int? existingActorId}) {
    return ActorCandidateDto(
      candidateId: candidateId,
      name: name,
      aliasNames: aliasNames,
      avatarUrl: avatarUrl,
      existingActorId: existingActorId ?? this.existingActorId,
    );
  }

  factory ActorCandidateDto.fromJson(Map<String, dynamic> json) {
    return ActorCandidateDto(
      candidateId: asStringOrNull(json['candidate_id'], trim: true) ?? '',
      name: asStringOrNull(json['name'], trim: true) ?? '',
      aliasNames: asStringList(
        json['alias_names'] ?? json['aliases'],
        trim: true,
      ),
      avatarUrl: asStringOrNull(json['avatar_url'], trim: true),
      existingActorId: asIntOrNull(json['existing_actor_id']),
    );
  }
}

class ActorFilterRangeDto {
  const ActorFilterRangeDto({
    required this.min,
    required this.max,
    required this.populatedCount,
  });

  final int? min;
  final int? max;
  final int populatedCount;

  bool get hasValues => min != null && max != null;

  factory ActorFilterRangeDto.fromJson(Map<String, dynamic> json) {
    return ActorFilterRangeDto(
      min: asIntOrNull(json['min']),
      max: asIntOrNull(json['max']),
      populatedCount: asInt(json['populated_count']),
    );
  }
}

class ActorCupFilterOptionDto {
  const ActorCupFilterOptionDto({required this.value, required this.count});

  final String value;
  final int count;

  factory ActorCupFilterOptionDto.fromJson(Map<String, dynamic> json) {
    return ActorCupFilterOptionDto(
      value: asStringOrNull(json['value'], trim: true) ?? '',
      count: asInt(json['count']),
    );
  }
}

class ActorFilterOptionsDto {
  const ActorFilterOptionsDto({
    required this.age,
    required this.heightCm,
    required this.cups,
  });

  final ActorFilterRangeDto age;
  final ActorFilterRangeDto heightCm;
  final List<ActorCupFilterOptionDto> cups;

  factory ActorFilterOptionsDto.fromJson(Map<String, dynamic> json) {
    return ActorFilterOptionsDto(
      age: ActorFilterRangeDto.fromJson(asMap(json['age'])),
      heightCm: ActorFilterRangeDto.fromJson(asMap(json['height_cm'])),
      cups: asObjectList(
        json['cups'],
        ActorCupFilterOptionDto.fromJson,
      ).where((option) => option.value.isNotEmpty).toList(),
    );
  }
}

class ActorMovieYearDto {
  const ActorMovieYearDto({required this.year, required this.movieCount});

  final int year;
  final int movieCount;

  factory ActorMovieYearDto.fromJson(Map<String, dynamic> json) {
    return ActorMovieYearDto(
      year: asInt(json['year']),
      movieCount: asInt(json['movie_count']),
    );
  }
}
