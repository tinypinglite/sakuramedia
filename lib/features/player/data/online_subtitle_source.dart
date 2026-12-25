import 'dart:convert';

import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

typedef OnlineSubtitle = ({String url, String label});

const Duration _kRequestTimeout = Duration(seconds: 12);
const Set<String> _kSubtitleExtensions = <String>{'srt', 'ass', 'ssa', 'vtt'};
final RegExp _pureHexNamePattern = RegExp(r'^[0-9a-fA-F]{32,64}$');
final RegExp _digitsPattern = RegExp(r'\d+');
final RegExp _leadingZerosPattern = RegExp(r'^0+(?=\d)');
final RegExp _leadingDotsPattern = RegExp(r'^\.+');

/// 按番号查询迅雷在线字幕源。
Future<List<OnlineSubtitle>> fetchOnlineSubtitles(
  ApiClient apiClient, {
  required String movieNumber,
  int? targetDurationSeconds,
}) async {
  final number = movieNumber.trim();
  if (number.isEmpty) return const <OnlineSubtitle>[];
  final rawText = await apiClient.getText(
    Uri.https('api-shoulei-ssl.xunlei.com', '/oracle/subtitle', {
      'gcid': '',
      'cid': '',
      'name': number,
    }).toString(),
    requiresAuth: false,
    connectTimeout: _kRequestTimeout,
    receiveTimeout: _kRequestTimeout,
  );
  final payload = asMapOrNull(jsonDecode(rawText));
  if (payload == null) {
    throw const FormatException('Unexpected online subtitle JSON payload');
  }
  return parseOnlineSubtitles(
    payload,
    movieNumber: number,
    targetDurationSeconds: targetDurationSeconds,
  );
}

/// 解析并清洗在线字幕接口响应：去重、过滤死链/残片/串号，再按与目标时长的接近度稳定排序。
List<OnlineSubtitle> parseOnlineSubtitles(
  Map<String, dynamic> payload, {
  required String movieNumber,
  int? targetDurationSeconds,
}) {
  if (payload.containsKey('code') && asInt(payload['code']) != 0) {
    throw FormatException('Online subtitle source returned error: $payload');
  }
  final numberDigits = _normalizedDigits(movieNumber);
  final seenKeys = <String>{};
  final candidates = <({String url, String label, int? duration})>[];
  for (final item in asObjectList(payload['data'], (json) => json)) {
    final url = asStringOrNull(item['url'], trim: true) ?? '';
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.isScheme('http') || uri.isScheme('https')) ||
        uri.host.isEmpty) {
      continue;
    }
    var ext = (asStringOrNull(item['ext'], trim: true) ?? '')
        .toLowerCase()
        .replaceFirst(_leadingDotsPattern, '');
    if (ext.isEmpty) ext = uri.path.split('.').last.trim().toLowerCase();
    if (!_kSubtitleExtensions.contains(ext)) continue;

    final cid = (asStringOrNull(item['cid'], trim: true) ?? '').toUpperCase();
    if (!seenKeys.add(cid.isNotEmpty ? cid : url)) continue;

    final rawName =
        asStringOrNull(item['name'], trim: true) ??
        asStringOrNull(item['simple_name'], trim: true) ??
        '';
    final dot = rawName.lastIndexOf('.');
    final baseName =
        dot > 0 &&
            _kSubtitleExtensions.contains(
              rawName.substring(dot + 1).toLowerCase(),
            )
        ? rawName.substring(0, dot)
        : rawName;
    final durationMs = asInt(item['duration']);
    final duration = durationMs > 0 ? (durationMs / 1000).round() : null;
    // 未索引的 0 时长纯 hex 名多为死链；长片里不足 1 分钟的是预告残片；
    // 文件名里的数字与番号数字都不一致的是串号引流。
    final nameDigits = _digitsPattern
        .allMatches(baseName)
        .map((match) => match.group(0)!.replaceFirst(_leadingZerosPattern, ''))
        .toSet();
    if ((duration == null && _pureHexNamePattern.hasMatch(baseName)) ||
        ((targetDurationSeconds ?? 0) >= 300 && (duration ?? 60) < 60) ||
        (numberDigits != null &&
            nameDigits.isNotEmpty &&
            !nameDigits.contains(numberDigits))) {
      continue;
    }

    final languages = asStringList(item['languages'], trim: true).toSet();
    final tags = [
      if (languages.isNotEmpty) languages.join('/'),
      ext.toUpperCase(),
      if ((duration ?? 0) > 0) formatMediaTimecode(duration!),
    ];
    final fileName = rawName.isNotEmpty ? rawName : '$movieNumber.$ext';
    candidates.add((
      url: url,
      label: '[${tags.join('·')}] $fileName',
      duration: duration,
    ));
  }

  final target = targetDurationSeconds ?? 0;
  final ordered = candidates.indexed.toList();
  if (target > 0) {
    // 无时长的排最后；List.sort 不稳定，同距离按接口原顺序。
    int distance(int? duration) =>
        duration == null ? 1 << 30 : (duration - target).abs();
    ordered.sort((left, right) {
      final byDistance = distance(
        left.$2.duration,
      ).compareTo(distance(right.$2.duration));
      return byDistance != 0 ? byDistance : left.$1.compareTo(right.$1);
    });
  }
  return [for (final (_, item) in ordered) (url: item.url, label: item.label)];
}

/// 取番号最后一段数字并去掉前导零，没有数字时为 null。
String? _normalizedDigits(String movieNumber) => _digitsPattern
    .allMatches(movieNumber)
    .lastOrNull
    ?.group(0)
    ?.replaceFirst(_leadingZerosPattern, '');
