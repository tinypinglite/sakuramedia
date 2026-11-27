import 'package:sakuramedia/core/json/json_parse.dart';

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
      ).where((option) => option.value.isNotEmpty).toList(growable: false),
    );
  }
}
