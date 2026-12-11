import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/data/actors_api.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  late TestApiBundle bundle;
  late ActorsApi actorsApi;

  setUp(() async {
    bundle = await createTestApiBundle();
    actorsApi = ActorsApi(apiClient: bundle.apiClient);
  });

  tearDown(() => bundle.dispose());

  test(
    'getActors encodes filter params and omits blank optional params',
    () async {
      for (var i = 0; i < 2; i++) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/actors',
          body: <String, dynamic>{
            'items': const <Map<String, dynamic>>[],
            'page': 1,
            'page_size': 24,
            'total': 0,
          },
        );
      }

      await actorsApi.getActors(
        subscriptionStatus: ActorSubscriptionStatus.unsubscribed,
        gender: ActorGender.male,
        hasPlayableMovies: true,
        ageMin: 20,
        ageMax: 30,
        cups: const <String>['D', 'E'],
        sort: 'movie_count:desc',
        query: '三上',
        page: 1,
        pageSize: 24,
      );
      await actorsApi.getActors(query: '', sort: '', cups: const <String>[]);

      expect(
        bundle.adapter.requests.first.uri.queryParameters,
        <String, String>{
          'subscription_status': 'unsubscribed',
          'gender': 'male',
          'page': '1',
          'page_size': '24',
          'query': '三上',
          'has_playable_movies': 'true',
          'sort': 'movie_count:desc',
          'age_min': '20',
          'age_max': '30',
          'cups': 'D,E',
        },
      );

      final blankQuery = bundle.adapter.requests.last.uri.queryParameters;
      expect(blankQuery.containsKey('query'), isFalse);
      expect(blankQuery.containsKey('sort'), isFalse);
      expect(blankQuery.containsKey('cups'), isFalse);
      expect(blankQuery.containsKey('has_playable_movies'), isFalse);
      expect(blankQuery.containsKey('age_min'), isFalse);
    },
  );

  test('updateActor sends sparse PATCH with expected_revision', () async {
    bundle.adapter.enqueueJson(
      method: 'PATCH',
      path: '/actors/1',
      body: <String, dynamic>{
        ..._actorDetailResponse(),
        'display_name': '本地显示名',
        'display_name_override': '本地显示名',
        'mutation_revision': 1,
      },
    );

    final actor = await actorsApi.updateActor(
      actorId: 1,
      expectedRevision: 0,
      changes: <String, dynamic>{
        'display_name_override': '本地显示名',
        'height_cm': 160,
      },
    );

    expect(actor.summary.displayName, '本地显示名');
    expect(actor.mutationRevision, 1);
    expect(bundle.adapter.requests.single.body, <String, dynamic>{
      'expected_revision': 0,
      'display_name_override': '本地显示名',
      'height_cm': 160,
    });
  });

  test(
    'uploadActorProfileImage and clearActorProfileImage send revision query and multipart upload',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'PUT',
          path: '/actors/1/profile-image',
          body: <String, dynamic>{
            ..._actorDetailResponse(),
            'has_profile_image_override': true,
            'mutation_revision': 1,
          },
        )
        ..enqueueJson(
          method: 'DELETE',
          path: '/actors/1/profile-image',
          body: <String, dynamic>{
            ..._actorDetailResponse(),
            'mutation_revision': 2,
          },
        );

      final uploaded = await actorsApi.uploadActorProfileImage(
        actorId: 1,
        expectedRevision: 0,
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'avatar.png',
      );
      final cleared = await actorsApi.clearActorProfileImage(
        actorId: 1,
        expectedRevision: uploaded.mutationRevision,
      );

      expect(uploaded.hasProfileImageOverride, isTrue);
      expect(cleared.hasProfileImageOverride, isFalse);
      expect(
        bundle.adapter.requests.first.uri.queryParameters['expected_revision'],
        '0',
      );
      expect(bundle.adapter.requests.first.body, isA<FormData>());
      expect(
        bundle.adapter.requests.last.uri.queryParameters['expected_revision'],
        '1',
      );
    },
  );

  test(
    'deleteActor and getMergeCandidates parse contract and dto helpers',
    () async {
      bundle.adapter
        ..enqueueJson(
          method: 'GET',
          path: '/actors/1/merge-candidates',
          body: <Map<String, dynamic>>[
            <String, dynamic>{
              'actor': <String, dynamic>{
                'id': 2,
                'name': '鬼头桃菜',
                'alias_name': '鬼头桃菜 / 鬼頭桃菜 / 鬼头桃菜 / 桃子',
                'display_name': '鬼头桃菜',
                'profile_image': null,
                'is_subscribed': true,
                'movie_count': 8,
              },
              'reasons': <String>['gfriends_alias', 'similar_name'],
            },
          ],
        )
        ..enqueueJson(method: 'DELETE', path: '/actors/9', statusCode: 204);

      final candidates = await actorsApi.getMergeCandidates(
        actorId: 1,
        limit: 10,
      );
      await actorsApi.deleteActor(actorId: 9);

      expect(candidates, hasLength(1));
      expect(candidates.single.actor.id, 2);
      expect(candidates.single.actor.movieCount, 8);
      expect(candidates.single.actor.secondaryAliases, <String>['鬼頭桃菜', '桃子']);
      expect(candidates.single.reasons, <ActorMergeCandidateReason>[
        ActorMergeCandidateReason.gfriendsAlias,
        ActorMergeCandidateReason.similarName,
      ]);
      expect(bundle.adapter.requests.first.uri.queryParameters['limit'], '10');
      expect(bundle.adapter.requests.last.method, 'DELETE');
      expect(bundle.adapter.requests.last.path, '/actors/9');

      final detail = ActorDetailDto.fromJson(<String, dynamic>{
        ..._actorDetailResponse(),
        'manual_fields': <String>['height_cm', 'cup'],
      });
      expect(detail.manualFields, <String>['height_cm', 'cup']);
    },
  );
}

Map<String, dynamic> _actorDetailResponse() => <String, dynamic>{
  'id': 1,
  'name': '来源名称',
  'alias_name': '',
  'display_name': '来源名称',
  'profile_image': null,
  'is_subscribed': false,
  'gender': 1,
  'mutation_revision': 0,
};
