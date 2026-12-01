import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/home/data/discovery_dto.dart';

void main() {
  test('applySubscription flips the flag without moving the card', () {
    final profile = TasteProfileDto.fromJson(<String, dynamic>{
      'sample_movie_count': 42,
      'actresses': <dynamic>[
        _actressJson(id: 1, name: '女优 A', isSubscribed: true),
        _actressJson(id: 2, name: '女优 B', isSubscribed: false),
      ],
      'unsubscribed_actresses': <dynamic>[
        _actressJson(id: 2, name: '女优 B', isSubscribed: false),
      ],
      'tags': <dynamic>[],
    });

    final subscribed = profile.applySubscription(
      actorId: 2,
      isSubscribed: true,
    );

    expect(subscribed.unsubscribedActresses.single.actor.id, 2);
    expect(subscribed.unsubscribedActresses.single.actor.isSubscribed, isTrue);
    expect(subscribed.subscribedActresses.single.actor.id, 1);
    expect(subscribed.subscribedActresses.single.actor.isSubscribed, isTrue);

    final unsubscribed = subscribed.applySubscription(
      actorId: 1,
      isSubscribed: false,
    );

    expect(unsubscribed.subscribedActresses.single.actor.id, 1);
    expect(unsubscribed.subscribedActresses.single.actor.isSubscribed, isFalse);
    expect(unsubscribed.unsubscribedActresses.single.actor.id, 2);
  });

  test('subscribing a recommendation-only actress keeps her in place', () {
    final profile = TasteProfileDto.fromJson(<String, dynamic>{
      'sample_movie_count': 42,
      'actresses': <dynamic>[
        _actressJson(id: 1, name: '女优 A', isSubscribed: true),
      ],
      'unsubscribed_actresses': <dynamic>[
        _actressJson(id: 3, name: '女优 C', isSubscribed: false),
      ],
      'tags': <dynamic>[],
    });

    final subscribed = profile.applySubscription(
      actorId: 3,
      isSubscribed: true,
    );

    expect(subscribed.subscribedActresses.single.actor.id, 1);
    expect(subscribed.unsubscribedActresses.single.actor.id, 3);
    expect(subscribed.unsubscribedActresses.single.actor.isSubscribed, isTrue);
  });
}

Map<String, dynamic> _actressJson({
  required int id,
  required String name,
  required bool isSubscribed,
}) => <String, dynamic>{
  'actor': <String, dynamic>{
    'id': id,
    'name': name,
    'alias_name': '',
    'display_name': name,
    'is_subscribed': isSubscribed,
  },
  'matched_movie_count': id == 1 ? 12 : 5,
  'score': id == 1 ? 38.0 : 11.0,
};
