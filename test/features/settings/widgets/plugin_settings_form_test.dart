import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_settings_content.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_settings_form.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';
import '../support/plugin_test_data.dart';

String _fieldText(WidgetTester tester, Finder field) {
  return tester
      .widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      )
      .controller
      .text;
}

Future<TestApiBundle> _openSettings(
  WidgetTester tester, {
  String pluginId = 'demo_plugin',
  Map<String, dynamic>? schema,
  Map<String, dynamic> settings = const {},
  Map<String, dynamic> defaults = const {},
}) async {
  final bundle = await createTestApiBundle();
  addTearDown(bundle.dispose);
  bundle.adapter.enqueueJson(
    method: 'GET',
    path: '/system/plugins/$pluginId/settings',
    body: {'settings': settings, 'defaults': defaults, 'schema': ?schema},
  );
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: false,
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => showPluginSettingsDialog(
          context,
          plugin: pluginSummaryDto(id: pluginId),
        ),
        child: const Text('配置'),
      ),
    ),
  );
  await tester.tap(find.text('配置'));
  await tester.pumpAndSettle();
  return bundle;
}

Map<String, dynamic> _genericSchema() => {
  'type': 'object',
  'required': ['name', 'nested'],
  'properties': {
    'name': {'type': 'string', 'title': '名称', 'minLength': 1},
    'password': {
      'anyOf': [
        {'type': 'string'},
        {'type': 'null'},
      ],
      'default': null,
      'format': 'password',
      'title': '密码',
    },
    'mode': {
      'type': 'string',
      'enum': ['fast', 'slow'],
      'default': 'fast',
      'title': '模式',
    },
    'nested': {r'$ref': r'#/$defs/Nested', 'title': '请求配置'},
    'retired': {'type': 'integer', 'default': 8, 'x-hidden': true},
  },
  r'$defs': {
    'Nested': {
      'type': 'object',
      'properties': {
        'timeout': {
          'type': 'number',
          'exclusiveMinimum': 0,
          'default': 20,
          'title': '超时',
        },
        'tags': {
          'type': 'array',
          'items': {'type': 'string'},
          'title': '标签',
        },
        'optional': {
          'anyOf': [
            {'type': 'integer'},
            {'type': 'null'},
          ],
          'default': null,
          'title': '可选数字',
        },
      },
    },
  },
};

void main() {
  test('unsupported unions and recursive refs fall back to JSON', () {
    expect(
      pluginFormSchema({
        'type': 'object',
        'properties': {
          'value': {
            'oneOf': [
              {'type': 'string'},
              {'type': 'number'},
            ],
          },
        },
      }),
      isNull,
    );
    expect(
      pluginFormSchema({
        'type': 'object',
        'properties': {
          'child': {r'$ref': '#/definitions/Node'},
        },
        'definitions': {
          'Node': {
            'type': 'object',
            'properties': {
              'child': {r'$ref': '#/definitions/Node'},
            },
          },
        },
      }),
      isNull,
    );
  });

  testWidgets('edits generic types, validates bounds, and preserves defaults', (
    tester,
  ) async {
    final bundle = await _openSettings(
      tester,
      schema: _genericSchema(),
      defaults: {
        'nested': {
          'timeout': 20,
          'tags': ['AA', 'BB'],
          'optional': null,
        },
      },
      settings: {
        'nested': {'timeout': 5},
        'retired': 9,
      },
    );

    final password = find.widgetWithText(AppPasswordField, '密码');
    await tester.enterText(find.widgetWithText(AppTextField, '名称 *'), '新插件');
    await tester.ensureVisible(password);
    await tester.enterText(password, 'secret');

    final mode = find.byKey(const Key('plugin-setting-mode'));
    await tester.ensureVisible(mode);
    await tester.tap(mode);
    await tester.pumpAndSettle();
    await tester.tap(find.text('slow').last);
    await tester.pumpAndSettle();

    final tags = find.widgetWithText(AppTextField, '标签');
    expect(_fieldText(tester, tags), 'AA\nBB');
    await tester.ensureVisible(tags);
    await tester.enterText(tags, 'CC\nDD');

    final timeout = find.widgetWithText(AppTextField, '超时');
    await tester.ensureVisible(timeout);
    await tester.enterText(timeout, '0');
    final save = find.text('保存');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      bundle.adapter.hitCount('PUT', '/system/plugins/demo_plugin/settings'),
      0,
    );

    await tester.ensureVisible(timeout);
    await tester.enterText(timeout, '1.5');
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/system/plugins/demo_plugin/settings',
      body: {'settings': {}},
    );
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(bundle.adapter.requests.singleWhere((r) => r.method == 'PUT').body, {
      'name': '新插件',
      'password': 'secret',
      'mode': 'slow',
      'nested': {
        'timeout': 1.5,
        'tags': ['CC', 'DD'],
        'optional': null,
      },
      'retired': 9,
    });
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('saved password survives skeleton handoff', (tester) async {
    final bundle = await _openSettings(
      tester,
      schema: {
        'type': 'object',
        'properties': {
          'api_key': {
            'type': 'string',
            'default': '',
            'format': 'password',
            'title': 'API 密钥',
          },
          'request_timeout_seconds': {
            'type': 'number',
            'default': 20,
            'title': '请求超时（秒）',
          },
        },
      },
      settings: {'api_key': 'sk-existing'},
    );

    final password = find.widgetWithText(AppPasswordField, 'API 密钥');
    expect(_fieldText(tester, password), 'sk-existing');
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/system/plugins/demo_plugin/settings',
      body: {'settings': {}},
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final body =
        bundle.adapter.requests.singleWhere((r) => r.method == 'PUT').body
            as Map;
    expect(body['api_key'], 'sk-existing');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
    'server field errors can be corrected and nullable values cleared',
    (tester) async {
      final bundle = await _openSettings(
        tester,
        schema: _genericSchema(),
        settings: {'name': '名称', 'password': 'secret'},
        defaults: {
          'nested': {
            'tags': ['AA'],
          },
        },
      );
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/plugins/demo_plugin/settings',
        statusCode: 422,
        body: {
          'error': {
            'code': 'invalid_plugin_settings',
            'message': '配置不正确',
            'details': {
              'fields': [
                {
                  'path': ['nested', 'timeout'],
                  'message': '服务器要求更长的超时',
                },
              ],
            },
          },
        },
      );

      final save = find.text('保存');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('服务器要求更长的超时'), findsOneWidget);

      final password = find.widgetWithText(AppPasswordField, '密码');
      await tester.ensureVisible(password);
      await tester.enterText(password, '');
      await tester.pumpAndSettle();
      final timeout = find.widgetWithText(AppTextField, '超时');
      await tester.ensureVisible(timeout);
      await tester.enterText(timeout, '60');
      bundle.adapter.enqueueJson(
        method: 'PUT',
        path: '/system/plugins/demo_plugin/settings',
        body: {'settings': {}},
      );
      await tester.tap(save);
      await tester.pumpAndSettle();

      final body =
          bundle.adapter.requests.where((r) => r.method == 'PUT').last.body
              as Map;
      expect(body['password'], isNull);
      expect(body['nested']['timeout'], 60);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('unsupported schema falls back to JSON editor and keeps fields', (
    tester,
  ) async {
    final schema = _genericSchema();
    (schema['properties'] as Map)['custom'] = {'type': 'object'};
    final bundle = await _openSettings(
      tester,
      schema: schema,
      settings: {
        'custom': {'a': 1},
      },
    );

    final jsonField = find.widgetWithText(AppTextField, '配置内容（JSON）');
    await tester.enterText(jsonField, '{"custom":{"a":2}}');
    bundle.adapter.enqueueJson(
      method: 'PUT',
      path: '/system/plugins/demo_plugin/settings',
      body: {'settings': {}},
    );
    await tester.tap(find.byKey(const Key('plugin-settings-save-button')));
    await tester.pumpAndSettle();

    expect(bundle.adapter.requests.singleWhere((r) => r.method == 'PUT').body, {
      'custom': {'a': 2},
    });
    await tester.pump(const Duration(seconds: 3));
  });
}
