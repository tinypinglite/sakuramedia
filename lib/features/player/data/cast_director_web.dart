import 'dart:async';

import 'package:sakuramedia/features/player/data/cast_models.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

bool get isCastPlatformSupported => false;

enum CastErrorCode { deviceCannotPlayVideo }

class CastException implements Exception {
  const CastException(this.code);

  final CastErrorCode code;

  @override
  String toString() => 'CastException: ${code.name}';
}

class CastDirector {
  const CastDirector({AppLocalizations Function()? l10n});

  Stream<CastDevice> discover() => const Stream<CastDevice>.empty();

  Future<void> cast({
    required CastDevice device,
    required String url,
    required String title,
    String? contentType,
  }) async {
    throw const CastException(CastErrorCode.deviceCannotPlayVideo);
  }
}

String castErrorMessage(
  Object error, {
  required AppLocalizations l10n,
  String? fallback,
}) {
  final resolvedFallback = fallback ?? l10n.castErrorFallback;
  if (error is CastException) {
    return switch (error.code) {
      CastErrorCode.deviceCannotPlayVideo => l10n.castDeviceCannotPlayVideo,
    };
  }
  if (error is TimeoutException) {
    return l10n.castTvNotResponding;
  }
  return resolvedFallback;
}
