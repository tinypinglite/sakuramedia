import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 口味画像：发现页与女优页共用一份，订阅变更由事件广播就地补丁。
final tasteProfileProvider =
    AsyncNotifierProvider<TasteProfile, TasteProfileDto>(
      TasteProfile.new,
      retry: kNoAsyncNotifierRetry,
    );

class TasteProfile extends AsyncNotifier<TasteProfileDto>
    with AsyncNotifierDisposeGuardMixin<TasteProfileDto> {
  @override
  Future<TasteProfileDto> build() async {
    invalidateOnSessionChange(ref);
    attachDisposeGuard();
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      if (next.value case final change?) {
        applySubscription(
          actorId: change.actorId,
          isSubscribed: change.isSubscribed,
        );
      }
    });
    return ref.read(discoveryApiProvider).getTasteProfile();
  }

  /// 下拉刷新保留已呈现的画像；失败返回提示文案，不打断同页其它区块。
  Future<String?> refresh() async {
    final hasValue = state.value != null;
    try {
      final next = await ref.read(discoveryApiProvider).getTasteProfile();
      if (!isDisposed) {
        state = AsyncData(next);
      }
      return null;
    } catch (error, stackTrace) {
      if (!hasValue && !isDisposed) {
        state = AsyncError(error, stackTrace);
      }
      return ref.apiErrorMessage(
        error,
        fallback: ref
            .read(appLocalizationsProvider)
            .errorTasteProfileLoadFailed,
      );
    }
  }

  void applySubscription({required int actorId, required bool isSubscribed}) {
    if (isDisposed) return;
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.applySubscription(actorId: actorId, isSubscribed: isSubscribed),
    );
  }
}
