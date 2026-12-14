import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/player/data/cast_director.dart';
import 'package:sakuramedia/features/player/data/cast_models.dart';

class CastPositionInfo {
  const CastPositionInfo({required this.position, this.duration});

  final Duration position;
  final Duration? duration;
}

enum CastPlaybackStatus { playing, paused, stopped, transitioning, unknown }

abstract class CastTransport {
  Future<CastPositionInfo> positionInfo();
  Future<CastPlaybackStatus> playbackStatus();
  Future<void> seek(Duration target);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
}

const Duration kCastActionTimeout = Duration(seconds: 4);

class UpnpCastTransport implements CastTransport {
  UpnpCastTransport(
    CastDevice device, {
    Duration actionTimeout = kCastActionTimeout,
  });

  @override
  Future<CastPositionInfo> positionInfo() =>
      Future<CastPositionInfo>.error(const CastException(CastErrorCode.deviceCannotPlayVideo));

  @override
  Future<CastPlaybackStatus> playbackStatus() async => CastPlaybackStatus.unknown;

  @override
  Future<void> seek(Duration target) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}
}

@visibleForTesting
Duration? parseUpnpTime(String? value) => null;

@visibleForTesting
String formatUpnpTime(Duration duration) => '00:00:00';
