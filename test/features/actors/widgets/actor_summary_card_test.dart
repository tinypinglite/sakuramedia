import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/movies/widgets/movie_card_badges.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';

void main() {
  ActorListItemDto buildActor({
    int id = 1,
    String name = '三上悠亜',
    String aliasName = '',
    String? apiDisplayName = '三上悠亚',
    bool isSubscribed = false,
    int movieCount = 42,
    int? age = 31,
    int? heightCm = 160,
    int? bustCm = 88,
    int? waistCm = 58,
    int? hipsCm = 86,
    String? cup = 'F',
  }) {
    return ActorListItemDto(
      id: id,
      name: name,
      aliasName: aliasName,
      apiDisplayName: apiDisplayName,
      profileImage: null,
      isSubscribed: isSubscribed,
      movieCount: movieCount,
      age: age,
      heightCm: heightCm,
      bustCm: bustCm,
      waistCm: waistCm,
      hipsCm: hipsCm,
      cup: cup,
    );
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    required ActorSummaryCard card,
    double width = 196,
    Locale locale = const Locale('zh'),
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        theme: buildSakuraDesktopThemeData(),
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: card),
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  group('ActorSummaryCard 展示与缺项收敛', () {
    testWidgets('完整资料渲染右上影片数胶囊、左下三行资料与右下订阅按钮', (tester) async {
      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(),
          onTap: () {},
          onSubscriptionTap: () {},
        ),
      );

      expect(find.byType(AppMediaBadge), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppMediaBadge),
          matching: find.text('42'),
        ),
        findsOneWidget,
      );
      expect(find.text('三上悠亚'), findsOneWidget);
      expect(find.text('31岁 · 160cm · F杯'), findsOneWidget);
      expect(find.text('B88 W58 H86'), findsOneWidget);
      expect(find.byType(MovieCardSubscribeButton), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(find.byType(SubscriptionHeartBadge), findsNothing);
      expect(find.byType(AppCoverHoverInfo), findsNothing);
    });

    testWidgets('影片数为 0 仍展示右上角胶囊，大数量使用紧凑计数格式', (tester) async {
      await pumpCard(
        tester,
        card: ActorSummaryCard(actor: buildActor(movieCount: 0), onTap: () {}),
      );

      expect(find.byType(AppMediaBadge), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppMediaBadge),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );

      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(movieCount: 1286),
          onTap: () {},
        ),
      );

      expect(
        find.descendant(
          of: find.byType(AppMediaBadge),
          matching: find.text(formatAppCompactCount(1286)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('缺项资料按行自动隐藏且不显示空占位', (tester) async {
      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(
            apiDisplayName: '明里紬',
            age: 27,
            heightCm: 157,
            cup: null,
            bustCm: null,
            waistCm: null,
            hipsCm: null,
          ),
        ),
      );

      expect(find.text('明里紬'), findsOneWidget);
      expect(find.text('27岁 · 157cm'), findsOneWidget);
      expect(find.textContaining('B'), findsNothing);

      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(
            apiDisplayName: '部分三围演员',
            age: null,
            heightCm: null,
            cup: '',
            bustCm: null,
            waistCm: 58,
            hipsCm: null,
          ),
        ),
      );

      expect(find.text('部分三围演员'), findsOneWidget);
      expect(find.text('W58'), findsOneWidget);
      expect(find.textContaining('岁'), findsNothing);
      expect(find.textContaining('cm'), findsNothing);

      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(
            apiDisplayName: '仅姓名演员',
            age: null,
            heightCm: null,
            cup: null,
            bustCm: null,
            waistCm: null,
            hipsCm: null,
          ),
        ),
      );

      expect(find.text('仅姓名演员'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.textContaining('岁'), findsNothing);
      expect(find.textContaining('cm'), findsNothing);
      expect(find.textContaining('B'), findsNothing);
    });

    testWidgets('英文环境下正确格式化资料与订阅提示文案', (tester) async {
      await pumpCard(
        tester,
        locale: const Locale('en'),
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: false),
          onSubscriptionTap: () {},
        ),
      );

      expect(find.text('31 yrs · 160cm · F cup'), findsOneWidget);
      expect(find.text('B88 W58 H86'), findsOneWidget);
      expect(find.byTooltip('Subscribe actor'), findsOneWidget);

      await pumpCard(
        tester,
        locale: const Locale('en'),
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: true),
          onSubscriptionTap: () {},
        ),
      );

      expect(find.byTooltip('Unsubscribe'), findsOneWidget);
    });
  });

  group('ActorSummaryCard 几何位置与交互', () {
    testWidgets('订阅按钮对齐卡片右下角，影片数胶囊位于卡片右上角', (tester) async {
      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: true),
          onTap: () {},
          onSubscriptionTap: () {},
        ),
      );

      final cardRect = tester.getRect(find.byType(ActorSummaryCard));
      final subscribeRect = tester.getRect(
        find.byType(MovieCardSubscribeButton),
      );
      final badgeRect = tester.getRect(find.byType(AppMediaBadge));

      expect(subscribeRect.right, cardRect.right);
      expect(subscribeRect.bottom, cardRect.bottom);
      expect(badgeRect.top, greaterThanOrEqualTo(cardRect.top));
      expect(badgeRect.top, lessThan(cardRect.top + 16));
      expect(badgeRect.right, lessThanOrEqualTo(cardRect.right));
      expect(badgeRect.right, greaterThan(cardRect.right - 16));
    });

    testWidgets('点击右下角订阅按钮只触发订阅回调，点击卡片主体只触发整卡点击', (tester) async {
      var cardTapped = 0;
      var subscribeTapped = 0;

      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(),
          onTap: () => cardTapped++,
          onSubscriptionTap: () => subscribeTapped++,
        ),
      );

      await tester.tap(find.byType(MovieCardSubscribeButton));
      await tester.pumpAndSettle();
      expect(subscribeTapped, 1);
      expect(cardTapped, 0);

      final cardTopCenter =
          tester.getTopLeft(find.byType(ActorSummaryCard)) +
          const Offset(90, 80);
      await tester.tapAt(cardTopCenter);
      await tester.pumpAndSettle();
      expect(cardTapped, 1);
      expect(subscribeTapped, 1);
    });

    testWidgets('订阅更新中展示转圈并吸收点击，不重复提交也不穿透整卡点击', (tester) async {
      var cardTapped = 0;
      var subscribeTapped = 0;

      await pumpCard(
        tester,
        settle: false,
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: true),
          onTap: () => cardTapped++,
          onSubscriptionTap: () => subscribeTapped++,
          isSubscriptionUpdating: true,
        ),
      );

      expect(find.byType(AppInlineSpinner), findsOneWidget);
      await tester.tap(find.byType(MovieCardSubscribeButton));
      await tester.pump();
      expect(subscribeTapped, 0);
      expect(cardTapped, 0);
    });

    testWidgets('无订阅回调时按订阅态决定是否渲染只读角标，且只读角标穿透整卡点击', (tester) async {
      var cardTapped = 0;

      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: true),
          onTap: () => cardTapped++,
        ),
      );

      expect(find.byType(MovieCardSubscribeButton), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

      await tester.tapAt(
        tester.getCenter(find.byType(MovieCardSubscribeButton)),
      );
      await tester.pumpAndSettle();
      expect(cardTapped, 1);

      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: false),
          onTap: () {},
        ),
      );

      expect(find.byType(MovieCardSubscribeButton), findsNothing);
    });

    testWidgets('鼠标悬停卡片不展开悬停面板也不出现重复心形图标', (tester) async {
      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: true),
          onTap: () {},
          onSubscriptionTap: () {},
        ),
      );

      final beforeSubscribeRect = tester.getRect(
        find.byType(MovieCardSubscribeButton),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.byType(ActorSummaryCard)));
      await tester.pumpAndSettle();

      expect(find.byType(AppCoverHoverInfo), findsNothing);
      expect(find.byType(AppCoverHoverPanel), findsNothing);
      expect(find.byType(AppCoverHoverActionBar), findsNothing);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      expect(
        tester.getRect(find.byType(MovieCardSubscribeButton)),
        beforeSubscribeRect,
      );
    });

    testWidgets('无头像时展示纯色占位块而非居中图标，多选态隐藏订阅按钮并触发勾选回调', (tester) async {
      var toggled = 0;
      await pumpCard(
        tester,
        card: ActorSummaryCard(
          actor: buildActor(isSubscribed: true),
          selection: (selected: true, onToggle: () => toggled++),
        ),
      );

      expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
      expect(find.byType(MovieCardSubscribeButton), findsNothing);

      await tester.tap(find.byType(ActorSummaryCard));
      await tester.pumpAndSettle();
      expect(toggled, 1);
    });
  });
}
