import 'dart:convert';

import 'package:sakuramedia/core/network/api_client.dart';

const String _agentSkillsCatalogUrl =
    'https://tinypinglite.github.io/sakuramedia-plugin-market/skills/index.json';

class AgentSkillDto {
  const AgentSkillDto({
    required this.name,
    required this.author,
    required this.displayName,
    required this.displayNameEn,
    required this.version,
    required this.description,
    required this.descriptionEn,
    required this.downloadUrl,
  });

  final String name;
  final String author;
  final String displayName;
  final String displayNameEn;
  final String version;
  final String description;
  final String descriptionEn;
  final String downloadUrl;

  String displayNameFor(bool chinese) {
    final preferred = chinese ? displayName : displayNameEn;
    if (preferred.isNotEmpty) {
      return preferred;
    }
    final fallback = chinese ? displayNameEn : displayName;
    return fallback.isNotEmpty ? fallback : name;
  }

  String descriptionFor(bool chinese) {
    final preferred = chinese ? description : descriptionEn;
    return preferred.isNotEmpty
        ? preferred
        : (chinese ? descriptionEn : description);
  }

  factory AgentSkillDto.fromJson(Map<String, dynamic> json) {
    return AgentSkillDto(
      name: json['name'] as String? ?? '',
      author: json['author'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      displayNameEn: json['display_name_en'] as String? ?? '',
      version: json['version'] as String? ?? '',
      description: json['description'] as String? ?? '',
      descriptionEn: json['description_en'] as String? ?? '',
      downloadUrl: json['download_url'] as String? ?? '',
    );
  }
}

class AgentSkillsCatalogDto {
  const AgentSkillsCatalogDto({required this.skills});

  final List<AgentSkillDto> skills;

  factory AgentSkillsCatalogDto.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    if (rawSkills is! List) {
      return const AgentSkillsCatalogDto(skills: []);
    }
    return AgentSkillsCatalogDto(
      skills: rawSkills
          .whereType<Map>()
          .map(
            (item) => AgentSkillDto.fromJson(Map<String, dynamic>.from(item)),
          )
          .where(
            (skill) => skill.name.isNotEmpty && skill.downloadUrl.isNotEmpty,
          )
          .toList(growable: false),
    );
  }
}

/// Prompt text handed to the agent. English only on purpose: it is machine
/// instruction, not UI copy, and one canonical language avoids drift.
String buildAgentConnectionText({
  required String baseUrl,
  required String apiKey,
  required List<AgentSkillDto> skills,
}) {
  final skillLines = skills
      .map(
        (skill) =>
            '- ${skill.name}@${skill.version}\n'
            '  ${skill.downloadUrl}',
      )
      .join('\n');
  return 'Install or update the following Sakuramedia skills.\n\n'
      '$skillLines\n\n'
      'More Sakuramedia skills will follow. They all use the same server and the '
      'same API key, so share one connection across the series instead of asking '
      'the user again for each skill.\n\n'
      'If a skill with the same name is already installed, do not skip it: '
      'overwrite it with the specified version and keep its config and data '
      'directory intact. Report the actual version and install path of each '
      'skill when done.\n\n'
      'Connection:\n'
      'SAKURAMEDIA_BASE_URL=$baseUrl\n'
      'SAKURAMEDIA_API_KEY=$apiKey\n';
}

class AgentSkillsApi {
  const AgentSkillsApi(this._apiClient);

  final ApiClient _apiClient;

  Future<AgentSkillsCatalogDto> getCatalog() async {
    final raw = await _apiClient.getText(
      _agentSkillsCatalogUrl,
      requiresAuth: false,
      receiveTimeout: const Duration(seconds: 15),
    );
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid agent skills catalog');
    }
    return AgentSkillsCatalogDto.fromJson(decoded);
  }
}
