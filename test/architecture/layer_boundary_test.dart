import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _importOrExportPattern = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

final _bannedLegacyPattern = RegExp(
  r'package:(?:flutter_hooks|hooks_riverpod|riverpod_annotation|json_annotation|copy_with_extension)/|\bRiverpodPageCache\b',
);

const _sanctionedFeatureDirs = <String>{
  'shared',
  'auth',
  'home',
  'movies',
  'actors',
  'search',
  'playlists',
  'clips',
  'moments',
  'videos',
  'player',
  'media',
  'downloads',
  'activity',
  'settings',
};

void main() {
  group('frontend architecture layer boundaries', () {
    test('core/ does not depend on upper layers', () {
      _expectNoForbiddenImports(
        root: 'lib/core',
        forbiddenPrefixes: const <String>[
          'package:sakuramedia/theme',
          'package:sakuramedia/widgets/',
          'package:sakuramedia/features/',
          'package:sakuramedia/routes/',
          'package:sakuramedia/app/',
        ],
      );
    });

    test(
      'theme/ does not depend on core, widgets, features, routes or app',
      () {
        _expectNoForbiddenImports(
          root: 'lib/theme',
          forbiddenPrefixes: const <String>[
            'package:sakuramedia/core/',
            'package:sakuramedia/widgets/',
            'package:sakuramedia/features/',
            'package:sakuramedia/routes/',
            'package:sakuramedia/app/',
          ],
        );
      },
    );

    test('widgets/base/ does not depend on shell, features, routes or app', () {
      _expectNoForbiddenImports(
        root: 'lib/widgets/base',
        forbiddenPrefixes: const <String>[
          'package:sakuramedia/widgets/shell/',
          'package:sakuramedia/features/',
          'package:sakuramedia/routes/',
          'package:sakuramedia/app/',
        ],
      );
    });

    test('widgets/shell/ does not depend on features, routes or app', () {
      _expectNoForbiddenImports(
        root: 'lib/widgets/shell',
        forbiddenPrefixes: const <String>[
          'package:sakuramedia/features/',
          'package:sakuramedia/routes/',
          'package:sakuramedia/app/',
        ],
      );
    });

    test('features/shared/ does not depend on concrete domains or routes', () {
      final violations = <String>[];
      for (final file in _dartFilesIn('lib/features/shared')) {
        for (final uri in _importsOf(file)) {
          if (uri.startsWith('package:sakuramedia/routes/')) {
            violations.add('${_norm(file.path)}: $uri');
          } else if (uri.startsWith('package:sakuramedia/features/') &&
              !uri.startsWith('package:sakuramedia/features/shared/')) {
            violations.add('${_norm(file.path)}: $uri');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('features/*/data/ does not depend on UI, providers or routes', () {
      final violations = <String>[];
      for (final domainDir in Directory(
        'lib/features',
      ).listSync().whereType<Directory>()) {
        final dataDir = Directory('${domainDir.path}/data');
        if (!dataDir.existsSync()) {
          continue;
        }
        for (final file in _dartFilesIn(dataDir.path)) {
          for (final uri in _importsOf(file)) {
            if (uri.contains('/pages/') ||
                uri.contains('/widgets/') ||
                uri.contains('/providers/') ||
                uri.startsWith('package:sakuramedia/widgets/') ||
                uri.startsWith('package:sakuramedia/routes/') ||
                uri.startsWith('package:flutter_riverpod/') ||
                uri.startsWith('package:material_ui/') ||
                uri == 'package:flutter/material.dart' ||
                uri == 'package:flutter/widgets.dart') {
              violations.add('${_norm(file.path)}: $uri');
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('directory layout matches flat 14-domain architecture', () {
      expect(
        Directory('lib/widgets/domain').existsSync(),
        isFalse,
        reason: 'lib/widgets/domain/ must not be reintroduced',
      );

      final featuresDir = Directory('lib/features');
      final entries = featuresDir.listSync();
      final actualDirs = entries
          .whereType<Directory>()
          .map((dir) => _basename(dir.path))
          .toSet();
      expect(actualDirs, equals(_sanctionedFeatureDirs));

      final violations = <String>[];
      for (final entry in entries) {
        if (entry is! Directory) {
          violations.add(
            'unexpected file in lib/features: ${_norm(entry.path)}',
          );
          continue;
        }
        final domain = _basename(entry.path);
        final allowedSubdirs = domain == 'shared'
            ? const <String>{'data', 'providers', 'widgets'}
            : const <String>{'data', 'providers', 'pages', 'widgets'};
        for (final child in entry.listSync()) {
          final name = _basename(child.path);
          if (child is! Directory || !allowedSubdirs.contains(name)) {
            violations.add('unexpected entry in lib/features/$domain: $name');
          }
        }
      }

      for (final entity in featuresDir.listSync(recursive: true)) {
        if (entity is Directory && _basename(entity.path) == 'presentation') {
          violations.add('legacy presentation/ dir: ${_norm(entity.path)}');
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('legacy hooks, codegen and RiverpodPageCache do not reappear', () {
      final violations = <String>[];
      for (final file in _dartFilesIn('lib')) {
        final path = _norm(file.path);
        if (path.endsWith('.g.dart')) {
          violations.add('generated file disallowed: $path');
          continue;
        }
        if (_bannedLegacyPattern.hasMatch(file.readAsStringSync())) {
          violations.add('banned legacy dependency/reference: $path');
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}

void _expectNoForbiddenImports({
  required String root,
  required List<String> forbiddenPrefixes,
}) {
  final violations = <String>[];
  for (final file in _dartFilesIn(root)) {
    for (final uri in _importsOf(file)) {
      if (forbiddenPrefixes.any(uri.startsWith)) {
        violations.add('${_norm(file.path)}: $uri');
      }
    }
  }
  expect(violations, isEmpty, reason: violations.join('\n'));
}

List<File> _dartFilesIn(String root) {
  final dir = Directory(root);
  if (!dir.existsSync()) {
    return const <File>[];
  }
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList()
    ..sort((left, right) => left.path.compareTo(right.path));
}

Iterable<String> _importsOf(File file) {
  final source = file.readAsStringSync();
  return _importOrExportPattern
      .allMatches(source)
      .map((match) => match.group(1)!);
}

String _norm(String path) => path.replaceAll('\\', '/');

String _basename(String path) => _norm(path).split('/').last;
