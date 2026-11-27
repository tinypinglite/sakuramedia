import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';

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
