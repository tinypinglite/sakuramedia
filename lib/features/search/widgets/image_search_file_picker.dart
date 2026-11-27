import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/core/format/image_file_extension.dart'
    show guessImageFileExtension;

class ImageSearchPickedFile {
  const ImageSearchPickedFile({
    required this.bytes,
    required this.fileName,
    this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String? mimeType;
}

typedef ImageSearchFilePicker = Future<ImageSearchPickedFile?> Function();
typedef LocalizedImageSearchFilePicker =
    Future<ImageSearchPickedFile?> Function(AppLocalizations l10n);
typedef ImageSearchDirectoryProvider = Future<String?> Function();
typedef ImageSearchDocumentsDirectoryProvider = Future<String?> Function();
typedef ImageSearchEnvironmentLookup = String? Function(String name);
typedef ImageSearchDirectoryExists = bool Function(String path);

@visibleForTesting
ImageSearchFilePicker? debugImageSearchFilePicker;
@visibleForTesting
ImageSearchFilePicker? debugMobileImageSearchFilePicker;
@visibleForTesting
ImageSearchDirectoryProvider? debugImageSearchDownloadsDirectoryProvider;
@visibleForTesting
ImageSearchDocumentsDirectoryProvider?
debugImageSearchDocumentsDirectoryProvider;
@visibleForTesting
ImageSearchEnvironmentLookup? debugImageSearchEnvironmentLookup;
@visibleForTesting
ImageSearchDirectoryExists? debugImageSearchDirectoryExists;

class ImageSearchFilePickerException implements Exception {
  const ImageSearchFilePickerException(this.message);

  final String message;
}

const _allowedImageExtensions = <String>[
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'heic',
  'heif',
];

Future<ImageSearchPickedFile?> pickImageSearchFile({
  required AppLocalizations l10n,
}) async {
  if (debugImageSearchFilePicker case final override?) {
    return override();
  }
  return _pickWithBytes(
    l10n: l10n,
    allowedExtensions: _allowedImageExtensions,
    initialDirectory: await resolveImageSearchInitialDirectory(),
  );
}

Future<ImageSearchPickedFile?> pickMobileImageSearchFile({
  required AppLocalizations l10n,
}) async {
  if (debugMobileImageSearchFilePicker case final override?) {
    return override();
  }
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return pickImageSearchFile(l10n: l10n);
  }
  return _pickWithBytes(l10n: l10n, type: FileType.image);
}

Future<ImageSearchPickedFile?> _pickWithBytes({
  required AppLocalizations l10n,
  FileType type = FileType.custom,
  List<String>? allowedExtensions,
  String? initialDirectory,
}) async {
  try {
    final picked = await pickFileWithBytes(
      type: type,
      allowedExtensions: allowedExtensions,
      initialDirectory: initialDirectory,
      unreadableMessage: l10n.imageSearchPickUnreadable,
      pickerUnavailableMessage: l10n.imageSearchPickerUnavailable,
      openFailureMessage: l10n.imageSearchPickerOpenFailed,
      l10n: l10n,
    );
    if (picked == null) return null;
    return ImageSearchPickedFile(
      bytes: picked.bytes,
      fileName: picked.fileName,
      mimeType: guessImageMimeType(picked.fileName),
    );
  } on FilePickerWithBytesException catch (error) {
    throw ImageSearchFilePickerException(error.message);
  }
}

@visibleForTesting
Future<String?> resolveImageSearchInitialDirectory() async {
  switch (defaultTargetPlatform) {
    case TargetPlatform.macOS:
    case TargetPlatform.windows:
    case TargetPlatform.android:
      return _resolveExistingDirectoryPath(
        await _resolveDownloadsDirectoryPath(),
        fallbackPaths: <String?>[
          if (defaultTargetPlatform == TargetPlatform.windows)
            _lookupEnvironmentPath('USERPROFILE'),
          if (defaultTargetPlatform == TargetPlatform.macOS)
            _lookupEnvironmentPath('HOME'),
        ],
      );
    case TargetPlatform.iOS:
      return _resolveExistingDirectoryPath(
        await _resolveDownloadsDirectoryPath(),
        fallbackPaths: <String?>[await _resolveDocumentsDirectoryPath()],
      );
    default:
      return null;
  }
}

String? guessImageMimeType(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.heic')) return 'image/heic';
  if (lower.endsWith('.heif')) return 'image/heif';
  return null;
}

Future<String?> resolveDownloadsDirectoryPath() async {
  try {
    return (await getDownloadsDirectory())?.path;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  } on UnsupportedError {
    return null;
  }
}

Future<String?> resolveDocumentsDirectoryPath() async {
  try {
    return (await getApplicationDocumentsDirectory()).path;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  } on UnsupportedError {
    return null;
  }
}

String? readEnvironment(String name) => Platform.environment[name];

bool directoryExists(String path) => Directory(path).existsSync();

Future<String?> _resolveDownloadsDirectoryPath() {
  final provider =
      debugImageSearchDownloadsDirectoryProvider ??
      resolveDownloadsDirectoryPath;
  return provider();
}

Future<String?> _resolveDocumentsDirectoryPath() {
  final provider =
      debugImageSearchDocumentsDirectoryProvider ??
      resolveDocumentsDirectoryPath;
  return provider();
}

String? _resolveExistingDirectoryPath(
  String? primaryPath, {
  Iterable<String?> fallbackPaths = const <String?>[],
}) {
  final checkExists = debugImageSearchDirectoryExists ?? directoryExists;
  for (final candidate in <String?>[primaryPath, ...fallbackPaths]) {
    final normalized = candidate?.trim();
    if (normalized != null &&
        normalized.isNotEmpty &&
        checkExists(normalized)) {
      return normalized;
    }
  }
  return null;
}

String? _lookupEnvironmentPath(String name) {
  final path = (debugImageSearchEnvironmentLookup ?? readEnvironment)(name);
  final normalized = path?.trim();
  return normalized == null || normalized.isEmpty ? null : normalized;
}
