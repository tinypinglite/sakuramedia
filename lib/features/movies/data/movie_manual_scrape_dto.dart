import 'package:sakuramedia/core/json/json_parse.dart';

/// 影片手动刮削可选字段（顺序与后端展示约定对齐）。
enum MovieManualScrapeField {
  title('title'),
  summary('summary'),
  coverImage('cover_image'),
  plotImages('plot_images'),
  releaseDate('release_date'),
  durationMinutes('duration_minutes'),
  makerName('maker_name'),
  directorName('director_name'),
  seriesName('series_name'),
  actors('actors'),
  tags('tags');

  const MovieManualScrapeField(this.wireValue);

  final String wireValue;

  static MovieManualScrapeField? tryParse(String value) {
    for (final field in values) {
      if (field.wireValue == value) return field;
    }
    return null;
  }
}

class MovieManualScrapeSourceDto {
  const MovieManualScrapeSourceDto({
    required this.pluginId,
    required this.displayName,
    required this.matchesMovieNumber,
  });

  final String pluginId;
  final String displayName;
  final bool matchesMovieNumber;

  factory MovieManualScrapeSourceDto.fromJson(Map<String, dynamic> json) {
    return MovieManualScrapeSourceDto(
      pluginId: asStringOrNull(json['plugin_id'], trim: true) ?? '',
      displayName: asStringOrNull(json['display_name'], trim: true) ?? '',
      matchesMovieNumber: asBool(json['matches_movie_number']),
    );
  }
}

class MovieManualScrapeActorDto {
  const MovieManualScrapeActorDto({
    required this.name,
    this.aliasNames = const <String>[],
  });

  final String name;
  final List<String> aliasNames;

  factory MovieManualScrapeActorDto.fromJson(Map<String, dynamic> json) {
    return MovieManualScrapeActorDto(
      name: asStringOrNull(json['name'], trim: true) ?? '',
      aliasNames: asStringList(json['alias_names'], trim: true),
    );
  }
}

class MovieManualScrapePreviewDto {
  const MovieManualScrapePreviewDto({
    required this.previewId,
    required this.sourcePluginId,
    required this.sourceDisplayName,
    required this.availableFields,
    this.title,
    this.summary = '',
    this.releaseDateText,
    this.durationMinutes,
    this.makerName,
    this.directorName,
    this.seriesName,
    this.actors = const <MovieManualScrapeActorDto>[],
    this.tags = const <String>[],
    this.coverImageUrl,
    this.plotImageUrls = const <String>[],
    this.coverImageWarning,
    this.failedPlotImageCount = 0,
  });

  final String previewId;
  final String sourcePluginId;
  final String sourceDisplayName;
  final List<MovieManualScrapeField> availableFields;
  final String? title;
  final String summary;
  final String? releaseDateText;
  final int? durationMinutes;
  final String? makerName;
  final String? directorName;
  final String? seriesName;
  final List<MovieManualScrapeActorDto> actors;
  final List<String> tags;
  final String? coverImageUrl;
  final List<String> plotImageUrls;
  final String? coverImageWarning;
  final int failedPlotImageCount;

  factory MovieManualScrapePreviewDto.fromJson(Map<String, dynamic> json) {
    final source = asMapOrNull(json['source']);
    return MovieManualScrapePreviewDto(
      previewId: asStringOrNull(json['preview_id'], trim: true) ?? '',
      sourcePluginId: asStringOrNull(source?['plugin_id'], trim: true) ?? '',
      sourceDisplayName:
          asStringOrNull(source?['display_name'], trim: true) ?? '',
      availableFields: <MovieManualScrapeField>[
        for (final raw in asStringList(json['available_fields'], trim: true))
          ?MovieManualScrapeField.tryParse(raw),
      ],
      title: asStringOrNull(json['title'], trim: true),
      summary: asStringOrNull(json['summary']) ?? '',
      releaseDateText: asStringOrNull(json['release_date'], trim: true),
      durationMinutes: asIntOrNull(json['duration_minutes']),
      makerName: asStringOrNull(json['maker_name'], trim: true),
      directorName: asStringOrNull(json['director_name'], trim: true),
      seriesName: asStringOrNull(json['series_name'], trim: true),
      actors: asObjectList(json['actors'], MovieManualScrapeActorDto.fromJson),
      tags: asStringList(json['tags'], trim: true),
      coverImageUrl: asStringOrNull(json['cover_image_url'], trim: true),
      plotImageUrls: asStringList(json['plot_image_urls'], trim: true),
      coverImageWarning: asStringOrNull(
        json['cover_image_warning'],
        trim: true,
      ),
      failedPlotImageCount: asInt(json['failed_plot_image_count']),
    );
  }
}
