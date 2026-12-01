import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';

void main() {
  test('MediaProviderDto rejects malformed field metadata', () {
    expect(
      () => MediaProviderDto.fromJson(<String, dynamic>{
        'provider_key': 'local',
        'display_name': 'Local',
        'library_config_fields': <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'root',
            'label': 'Root',
            'input': 'select',
            'required': true,
            'multiline': false,
            'read_only': false,
          },
        ],
        'download_config_fields': null,
      }),
      throwsA(isA<FormatException>()),
    );

    expect(
      () => MediaProviderDto.fromJson(<String, dynamic>{
        'provider_key': 'local',
        'display_name': 'Local',
        'library_config_fields': const <dynamic>[],
      }),
      throwsA(isA<FormatException>()),
    );

    expect(
      () => MediaProviderDto.fromJson(<String, dynamic>{
        'provider_key': 'local',
        'display_name': 'Local',
        'library_config_fields': const <dynamic>[],
        'download_config_fields': null,
        'library_login': <String, dynamic>{
          'mode': 'webview',
          'start_url': 'https://example.com/login',
          'allowed_hosts': <String>[],
          'cookie_captures': const <dynamic>[],
          'local_storage_captures': const <dynamic>[],
          'managed_config_keys': const <dynamic>[],
          'timeout_seconds': 300,
        },
      }),
      throwsA(isA<FormatException>()),
    );
  });
}
