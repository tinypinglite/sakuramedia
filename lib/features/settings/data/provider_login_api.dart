import 'dart:convert';

import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';

class ProviderLoginCookieSetPayload {
  const ProviderLoginCookieSetPayload({
    required this.url,
    required this.values,
  });

  final String url;
  final Map<String, String> values;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'url': url, 'values': values};
  }
}

class ProviderLoginLocalStorageSetPayload {
  const ProviderLoginLocalStorageSetPayload({
    required this.origin,
    required this.items,
  });

  final String origin;
  final Map<String, String> items;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'origin': origin, 'items': items};
  }
}

class ProviderLoginSessionDto {
  const ProviderLoginSessionDto({
    required this.id,
    required this.providerKey,
    required this.accountLabel,
    required this.expiresAt,
  });

  final String id;
  final String providerKey;
  final String? accountLabel;
  final DateTime? expiresAt;

  factory ProviderLoginSessionDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final providerKey = json['provider_key'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException(
        'provider_login_session.id must be a non-empty string',
      );
    }
    if (providerKey is! String || providerKey.trim().isEmpty) {
      throw const FormatException(
        'provider_login_session.provider_key must be a non-empty string',
      );
    }
    final accountLabel = json['account_label'];
    if (accountLabel != null && accountLabel is! String) {
      throw const FormatException(
        'provider_login_session.account_label must be a string or null',
      );
    }
    return ProviderLoginSessionDto(
      id: id,
      providerKey: providerKey,
      accountLabel: accountLabel as String?,
      expiresAt: asDateTime(json['expires_at']),
    );
  }
}

class ProviderLoginApi {
  const ProviderLoginApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<ProviderLoginSessionDto> createSession({
    required String providerKey,
    required List<ProviderLoginCookieSetPayload> cookies,
    required List<ProviderLoginLocalStorageSetPayload> localStorage,
  }) async {
    final response = await _apiClient.post(
      '/media-libraries/provider-login-sessions',
      data: <String, dynamic>{
        'provider_key': providerKey,
        'cookies': cookies.map((item) => item.toJson()).toList(growable: false),
        'local_storage': localStorage
            .map((item) => item.toJson())
            .toList(growable: false),
      },
    );
    return ProviderLoginSessionDto.fromJson(response);
  }

  Future<void> deleteSession(String sessionId) {
    return _apiClient.deleteNoContent(
      '/media-libraries/provider-login-sessions/$sessionId',
    );
  }
}

bool isAllowedProviderLoginUri(Uri uri, List<String> allowedHosts) {
  return uri.scheme == 'https' && _providerLoginHostAllowed(uri, allowedHosts);
}

bool isAllowedProviderLoginHttpUri(Uri uri, List<String> allowedHosts) {
  return uri.scheme == 'http' && _providerLoginHostAllowed(uri, allowedHosts);
}

bool _providerLoginHostAllowed(Uri uri, List<String> allowedHosts) {
  if (uri.host.isEmpty || uri.userInfo.isNotEmpty) return false;
  final host = uri.host.toLowerCase();
  for (final allowed in allowedHosts) {
    final normalized = allowed.toLowerCase();
    if (host == normalized || host.endsWith('.$normalized')) {
      return true;
    }
  }
  return false;
}

Map<String, String> selectProviderLoginCookies(
  Iterable<(String, String)> cookies,
  Iterable<String> names,
) {
  final selectedNames = names.toSet();
  return <String, String>{
    for (final (name, value) in cookies)
      if (selectedNames.contains(name) && value.isNotEmpty) name: value,
  };
}

bool providerLoginCookieCaptureSatisfied(
  ProviderLoginCookieCaptureDto capture,
  Map<String, String> values,
) {
  return capture.requiredNames.every((name) => (values[name] ?? '').isNotEmpty);
}

Map<String, String> decodeProviderLoginLocalStorage(Object? raw) {
  if (raw is String) {
    try {
      return decodeProviderLoginLocalStorage(jsonDecode(raw));
    } on FormatException {
      return const <String, String>{};
    }
  }
  if (raw is! Map) {
    return const <String, String>{};
  }
  return <String, String>{
    for (final entry in raw.entries)
      if (entry.key is String && entry.value is String)
        entry.key as String: entry.value as String,
  };
}

bool providerLoginStorageCaptureSatisfied(
  ProviderLoginLocalStorageCaptureDto capture,
  Map<String, String> items,
) {
  if (capture.requiredJsonKeys.isEmpty) {
    return items.isNotEmpty;
  }
  final found = <String>{};
  for (final value in items.values) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map) {
        found.addAll(
          capture.requiredJsonKeys.where((key) {
            final value = decoded[key];
            return value is String && value.isNotEmpty;
          }),
        );
      }
    } on FormatException {
      continue;
    }
  }
  return capture.requiredJsonKeys.every(found.contains);
}

bool isProviderLoginCaptureComplete({
  required ProviderLoginDto login,
  required Map<String, Map<String, String>> cookiesByUrl,
  required Map<String, Map<String, String>> localStorageByOrigin,
}) {
  return login.cookieCaptures.every(
        (capture) => providerLoginCookieCaptureSatisfied(
          capture,
          cookiesByUrl[capture.url] ?? const <String, String>{},
        ),
      ) &&
      login.localStorageCaptures.every(
        (capture) => providerLoginStorageCaptureSatisfied(
          capture,
          localStorageByOrigin[capture.origin] ?? const <String, String>{},
        ),
      );
}

List<ProviderLoginCookieSetPayload> buildProviderLoginCookiePayloads(
  ProviderLoginDto login,
  Map<String, Map<String, String>> cookiesByUrl,
) {
  return <ProviderLoginCookieSetPayload>[
    for (final capture in login.cookieCaptures)
      ProviderLoginCookieSetPayload(
        url: capture.url,
        values: <String, String>{
          for (final name in capture.captureNames)
            if ((cookiesByUrl[capture.url]?[name] ?? '').isNotEmpty)
              name: cookiesByUrl[capture.url]![name]!,
        },
      ),
  ];
}

List<ProviderLoginLocalStorageSetPayload>
buildProviderLoginLocalStoragePayloads(
  ProviderLoginDto login,
  Map<String, Map<String, String>> localStorageByOrigin,
) {
  return <ProviderLoginLocalStorageSetPayload>[
    for (final capture in login.localStorageCaptures)
      ProviderLoginLocalStorageSetPayload(
        origin: capture.origin,
        items: localStorageByOrigin[capture.origin] ?? const <String, String>{},
      ),
  ];
}
