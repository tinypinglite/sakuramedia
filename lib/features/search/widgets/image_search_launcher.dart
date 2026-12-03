import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';

Future<void> launchDesktopImageSearchFromUrl(
  BuildContext context, {
  required String imageUrl,
  String? fallbackPath,
  required String fileName,
  String? currentMovieNumber,
  ImageSearchCurrentMovieScope initialCurrentMovieScope =
      ImageSearchCurrentMovieScope.all,
  bool replaceCurrent = false,
  bool replaceRouteStack = false,
}) {
  return launchImageSearchFromUrl(
    context,
    imageUrl: imageUrl,
    routePath: desktopImageSearchPath,
    fallbackPath: fallbackPath,
    fileName: fileName,
    currentMovieNumber: currentMovieNumber,
    initialCurrentMovieScope: initialCurrentMovieScope,
    replaceCurrent: replaceCurrent,
    replaceRouteStack: replaceRouteStack,
  );
}

Future<void> launchImageSearchFromUrl(
  BuildContext context, {
  required String imageUrl,
  required String routePath,
  String? fallbackPath,
  required String fileName,
  String? currentMovieNumber,
  ImageSearchCurrentMovieScope initialCurrentMovieScope =
      ImageSearchCurrentMovieScope.all,
  bool replaceCurrent = false,
  bool replaceRouteStack = false,
}) async {
  final apiClient = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(apiClientProvider);
  final bytes = await apiClient.getBytes(imageUrl);
  if (!context.mounted) return;
  launchImageSearchFromBytes(
    context,
    bytes: bytes,
    routePath: routePath,
    fallbackPath: fallbackPath,
    fileName: fileName,
    mimeType: guessImageMimeType(fileName),
    currentMovieNumber: currentMovieNumber,
    initialCurrentMovieScope: initialCurrentMovieScope,
    replaceCurrent: replaceCurrent,
    replaceRouteStack: replaceRouteStack,
  );
}

void launchImageSearchFromBytes(
  BuildContext context, {
  required Uint8List bytes,
  required String routePath,
  String? fallbackPath,
  required String fileName,
  String? mimeType,
  String? currentMovieNumber,
  ImageSearchCurrentMovieScope initialCurrentMovieScope =
      ImageSearchCurrentMovieScope.all,
  bool replaceCurrent = false,
  bool replaceRouteStack = false,
}) {
  if (bytes.isEmpty ||
      (routePath != desktopImageSearchPath &&
          routePath != mobileImageSearchPath)) {
    return;
  }

  final draftId = saveImageSearchDraft(
    context,
    fileName: fileName,
    bytes: bytes,
    mimeType: mimeType ?? guessImageMimeType(fileName),
  );
  final isDesktop = routePath == desktopImageSearchPath;
  final location = AppPaths.imageSearch(
    draftId: draftId,
    currentMovieNumber: currentMovieNumber,
    currentMovieScope: initialCurrentMovieScope.name,
    mobile: !isDesktop,
  );
  if (replaceRouteStack && isDesktop) {
    context.go(location, extra: fallbackPath);
  } else if (replaceCurrent) {
    context.pushReplacement(location, extra: fallbackPath);
  } else {
    context.push(location, extra: fallbackPath);
  }
}

String? saveImageSearchDraft(
  BuildContext context, {
  required String? fileName,
  required Uint8List? bytes,
  required String? mimeType,
}) {
  if (fileName == null || fileName.isEmpty || bytes == null || bytes.isEmpty) {
    return null;
  }
  return ProviderScope.containerOf(context, listen: false)
      .read(imageSearchDraftStoreProvider)
      .save(fileName: fileName, bytes: bytes, mimeType: mimeType);
}
