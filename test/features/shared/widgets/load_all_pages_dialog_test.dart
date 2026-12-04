import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/load_all_pages_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';

void main() {
  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext capturedContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: sakuraDesktopThemeData,
        locale: const Locale('zh'),
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        home: Scaffold(
          body: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return capturedContext;
  }

  testWidgets('逐页记录进度并在完成后点击完成返回结果', (tester) async {
    final hostContext = await pumpHost(tester);
    final pageCompleter = Completer<LoadAllPagesResult>();
    LoadAllPagesResult? dialogResult;

    final dialogFuture = showLoadAllPagesDialog(
      hostContext,
      title: '加载全部下载任务',
      initialLoadedCount: 20,
      initialTotal: 50,
      run: ({required onProgress, required isCancelled}) async {
        onProgress(
          const LoadAllPagesProgress(
            page: 2,
            totalPages: 3,
            loadedCount: 40,
            total: 50,
            addedCount: 20,
          ),
        );
        onProgress(
          const LoadAllPagesProgress(
            page: 3,
            totalPages: 3,
            loadedCount: 50,
            total: 50,
            addedCount: 10,
            skippedDuplicates: 1,
          ),
        );
        return pageCompleter.future;
      },
    ).then((value) => dialogResult = value);

    await tester.pump();
    await tester.pump();

    expect(find.text('加载全部下载任务'), findsOneWidget);
    expect(find.textContaining('第 2/3 页完成：+20 条'), findsOneWidget);
    expect(find.textContaining('跳过 1 条重复'), findsOneWidget);
    expect(find.text('已加载 50 / 50 条 · 第 3 / 3 页'), findsOneWidget);

    pageCompleter.complete(
      const LoadAllPagesResult(
        status: LoadAllPagesStatus.completed,
        loadedCount: 50,
        total: 50,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('全部加载完成，共 50 条'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await dialogFuture;

    expect(dialogResult?.status, LoadAllPagesStatus.completed);
    expect(dialogResult?.loadedCount, 50);
  });

  testWidgets('点击停止加载后停留并支持继续加载到完成', (tester) async {
    final hostContext = await pumpHost(tester);
    final run1Gate = Completer<void>();
    var runCount = 0;

    final dialogFuture = showLoadAllPagesDialog(
      hostContext,
      title: '加载全部媒体',
      initialLoadedCount: 30,
      initialTotal: 90,
      run: ({required onProgress, required isCancelled}) async {
        runCount += 1;
        if (runCount == 1) {
          onProgress(
            const LoadAllPagesProgress(
              page: 2,
              totalPages: 3,
              loadedCount: 60,
              total: 90,
              addedCount: 30,
            ),
          );
          await run1Gate.future;
          expect(isCancelled(), isTrue);
          return const LoadAllPagesResult(
            status: LoadAllPagesStatus.cancelled,
            loadedCount: 60,
            total: 90,
          );
        }
        onProgress(
          const LoadAllPagesProgress(
            page: 3,
            totalPages: 3,
            loadedCount: 90,
            total: 90,
            addedCount: 30,
          ),
        );
        return const LoadAllPagesResult(
          status: LoadAllPagesStatus.completed,
          loadedCount: 90,
          total: 90,
        );
      },
    );

    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('停止加载'));
    await tester.pump();
    expect(find.text('正在停止...'), findsOneWidget);

    run1Gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('已停止加载，保留已加载的 60 / 90 条'), findsOneWidget);
    expect(find.text('继续加载'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);

    await tester.tap(find.text('继续加载'));
    await tester.pumpAndSettle();

    expect(find.text('全部加载完成，共 90 条'), findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    final result = await dialogFuture;
    expect(result?.status, LoadAllPagesStatus.completed);
    expect(result?.loadedCount, 90);
  });

  testWidgets('某页失败时展示错误日志并支持重试继续', (tester) async {
    final hostContext = await pumpHost(tester);
    var attempt = 0;

    final dialogFuture = showLoadAllPagesDialog(
      hostContext,
      title: '加载全部失效媒体',
      initialLoadedCount: 20,
      initialTotal: 40,
      run: ({required onProgress, required isCancelled}) async {
        attempt += 1;
        if (attempt == 1) {
          return LoadAllPagesResult(
            status: LoadAllPagesStatus.failed,
            loadedCount: 20,
            total: 40,
            failedPage: 2,
            error: StateError('network_down'),
          );
        }
        onProgress(
          const LoadAllPagesProgress(
            page: 2,
            totalPages: 2,
            loadedCount: 40,
            total: 40,
            addedCount: 20,
          ),
        );
        return const LoadAllPagesResult(
          status: LoadAllPagesStatus.completed,
          loadedCount: 40,
          total: 40,
        );
      },
    );

    await tester.pumpAndSettle();
    expect(find.textContaining('第 2 页加载失败：'), findsOneWidget);
    expect(find.text('重试继续'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);

    await tester.tap(find.text('重试继续'));
    await tester.pumpAndSettle();

    expect(find.text('全部加载完成，共 40 条'), findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    final result = await dialogFuture;
    expect(result?.status, LoadAllPagesStatus.completed);
    expect(result?.loadedCount, 40);
  });
}
