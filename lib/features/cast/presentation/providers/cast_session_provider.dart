import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/cast/data/cast_session.dart';

/// 进行中的投屏会话（内存态，跨页面共享；App 重启后丢失）。
final castSessionControllerProvider =
    NotifierProvider<CastSessionController, CastSession?>(
      CastSessionController.new,
    );

class CastSessionController extends Notifier<CastSession?> {
  @override
  CastSession? build() => null;

  void start(CastSession session) => state = session;

  void clear() => state = null;
}
