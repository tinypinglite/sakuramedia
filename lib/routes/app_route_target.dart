import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';

@immutable
class AppRouteExtra {
  const AppRouteExtra({this.fallbackPath});

  final String? fallbackPath;

  static String? fallbackPathOf(
    Object? extra, {
    required AppPlatform platform,
  }) {
    final value = switch (extra) {
      AppRouteExtra(:final fallbackPath) => fallbackPath,
      String value => value,
      _ => null,
    };
    if (value == null || value.isEmpty) {
      return null;
    }
    final prefix = switch (platform) {
      AppPlatform.desktop => '/desktop/',
      AppPlatform.mobile => '/mobile/',
    };
    return value.startsWith(prefix) ? value : null;
  }
}

@immutable
class AppRouteTarget {
  const AppRouteTarget(this.location, {this.fallbackPath});

  final String location;
  final String? fallbackPath;

  String get path {
    final queryIndex = location.indexOf('?');
    return queryIndex < 0 ? location : location.substring(0, queryIndex);
  }

  Object? get extra =>
      fallbackPath == null ? null : AppRouteExtra(fallbackPath: fallbackPath);

  void go(BuildContext context) => context.go(location, extra: extra);

  // Tests constructing bare GoRouter() instances rely on imperative pushes
  // reflecting into routeInformationProvider.
  Future<T?> push<T>(BuildContext context) {
    GoRouter.optionURLReflectsImperativeAPIs = true;
    return context.push<T>(location, extra: extra);
  }

  void pushReplacement(BuildContext context) {
    GoRouter.optionURLReflectsImperativeAPIs = true;
    context.pushReplacement(location, extra: extra);
  }

  void replace(BuildContext context) {
    GoRouter.optionURLReflectsImperativeAPIs = true;
    context.replace(location, extra: extra);
  }
}

String buildRouteLocation(
  String path, [
  Map<String, String?> queryParameters = const <String, String?>{},
]) {
  final effective = <String, String>{
    for (final MapEntry(:key, :value) in queryParameters.entries)
      if (value != null && value.isNotEmpty) key: value,
  };
  return effective.isEmpty
      ? path
      : '$path?${Uri(queryParameters: effective).query}';
}

String? routeQueryString(GoRouterState state, String name, {String? alias}) {
  final params = state.uri.queryParameters;
  final canonical = params[name];
  if (canonical != null && canonical.isNotEmpty) return canonical;
  final legacy = alias == null ? null : params[alias];
  return legacy != null && legacy.isNotEmpty ? legacy : null;
}

int? routeQueryInt(
  GoRouterState state,
  String name, {
  String? alias,
  int? defaultValue,
}) {
  final raw = routeQueryString(state, name, alias: alias);
  return (raw == null ? null : int.tryParse(raw)) ?? defaultValue;
}

bool routeQueryBool(
  GoRouterState state,
  String name, {
  String? alias,
  bool defaultValue = false,
}) => switch (routeQueryString(state, name, alias: alias)) {
  'true' => true,
  'false' => false,
  _ => defaultValue,
};

List<int>? parseMergedMediaIds(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return null;
  }
  final values = <int>[];
  for (final part in raw.split(',')) {
    final value = int.tryParse(part.trim());
    if (value == null || value <= 0) {
      return const <int>[];
    }
    values.add(value);
  }
  if (values.length < 2 || values.toSet().length != values.length) {
    return const <int>[];
  }
  return values;
}
