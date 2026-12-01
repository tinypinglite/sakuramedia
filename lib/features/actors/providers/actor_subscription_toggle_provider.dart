import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

typedef ActorSubscriptionWriter = Future<void> Function({required int actorId});

enum ActorSubscriptionToggleStatus { subscribed, unsubscribed, failed, ignored }

/// 演员订阅写操作的 UI 反馈值。
class ActorSubscriptionToggleResult {
  const ActorSubscriptionToggleResult({required this.status, this.message});

  const ActorSubscriptionToggleResult.subscribed()
    : this(status: ActorSubscriptionToggleStatus.subscribed);

  const ActorSubscriptionToggleResult.unsubscribed()
    : this(status: ActorSubscriptionToggleStatus.unsubscribed);

  const ActorSubscriptionToggleResult.failed({required String message})
    : this(status: ActorSubscriptionToggleStatus.failed, message: message);

  const ActorSubscriptionToggleResult.ignored()
    : this(status: ActorSubscriptionToggleStatus.ignored);

  final ActorSubscriptionToggleStatus status;
  final String? message;
}

/// 保持成功后才翻转状态的时序与当前语言的失败兜底文案。
Future<ActorSubscriptionToggleResult> toggleActorSubscription({
  required int actorId,
  required bool isSubscribed,
  required ActorSubscriptionWriter subscribeActor,
  required ActorSubscriptionWriter unsubscribeActor,
  required AppLocalizations l10n,
  String? subscribeFailureMessage,
  String? unsubscribeFailureMessage,
}) async {
  try {
    if (isSubscribed) {
      await unsubscribeActor(actorId: actorId);
      return const ActorSubscriptionToggleResult.unsubscribed();
    }
    await subscribeActor(actorId: actorId);
    return const ActorSubscriptionToggleResult.subscribed();
  } catch (error) {
    return ActorSubscriptionToggleResult.failed(
      message: apiErrorMessage(
        error,
        fallback: isSubscribed
            ? (unsubscribeFailureMessage ?? l10n.actorUnsubscribeFailed)
            : (subscribeFailureMessage ?? l10n.actorSubscribeFailed),
        l10n: l10n,
      ),
    );
  }
}

/// 女优订阅变更记录：由单片切换动作广播，供已加载列表就地补丁。
class ActorSubscriptionChange {
  const ActorSubscriptionChange({
    required this.actorId,
    required this.isSubscribed,
  });

  final int actorId;
  final bool isSubscribed;
}

/// 跨页女优订阅变更广播。
final actorSubscriptionEventsProvider =
    StreamNotifierProvider<ActorSubscriptionEvents, ActorSubscriptionChange>(
      ActorSubscriptionEvents.new,
    );

class ActorSubscriptionEvents
    extends BroadcastEventNotifier<ActorSubscriptionChange> {
  void reportChange({required int actorId, required bool isSubscribed}) {
    emit(ActorSubscriptionChange(actorId: actorId, isSubscribed: isSubscribed));
  }
}

/// 演员资料跨页变更广播。
final actorMutationEventsProvider =
    StreamNotifierProvider<ActorMutationEvents, ActorListItemDto>(
      ActorMutationEvents.new,
    );

class ActorMutationEvents extends BroadcastEventNotifier<ActorListItemDto> {
  void reportUpdated(ActorListItemDto actor) => emit(actor);
}

/// 女优合并后跨页移除广播：通知列表把被合并掉的卡片摘掉。
final actorRemovalEventsProvider =
    StreamNotifierProvider<ActorRemovalEvents, List<int>>(
      ActorRemovalEvents.new,
    );

class ActorRemovalEvents extends BroadcastEventNotifier<List<int>> {
  void reportRemoved(List<int> actorIds) {
    if (actorIds.isEmpty) return;
    emit(actorIds);
  }
}

/// 跨女优列表复用的单片订阅动作：统一请求、行级 busy 状态和变更广播。
final actorSubscriptionToggleProvider =
    NotifierProvider<ActorSubscriptionToggle, Set<int>>(
      ActorSubscriptionToggle.new,
    );

class ActorSubscriptionToggle extends Notifier<Set<int>> {
  @override
  Set<int> build() => const <int>{};

  Future<ActorSubscriptionToggleResult> toggle({
    required int actorId,
    required bool isSubscribed,
  }) async {
    if (actorId <= 0 || state.contains(actorId)) {
      return const ActorSubscriptionToggleResult.ignored();
    }
    state = <int>{...state, actorId};
    final result = await toggleActorSubscription(
      actorId: actorId,
      isSubscribed: isSubscribed,
      subscribeActor: ref.read(actorsApiProvider).subscribeActor,
      unsubscribeActor: ref.read(actorsApiProvider).unsubscribeActor,
      l10n: ref.read(appLocalizationsProvider),
    );
    if (!ref.mounted) return result;
    final nextSubscribed = switch (result.status) {
      ActorSubscriptionToggleStatus.subscribed => true,
      ActorSubscriptionToggleStatus.unsubscribed => false,
      _ => null,
    };
    if (nextSubscribed != null) {
      ref
          .read(actorSubscriptionEventsProvider.notifier)
          .reportChange(actorId: actorId, isSubscribed: nextSubscribed);
    }
    state = state.where((id) => id != actorId).toSet();
    return result;
  }
}
