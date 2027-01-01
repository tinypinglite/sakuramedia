import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';

/// 拦截系统剪贴板写入并在测试结束时自动清理 mock 与残留 toast。
List<String> installClipboardMock({bool fail = false}) {
  final copiedTexts = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (fail) {
            throw PlatformException(code: 'clipboard_error');
          }
          final args = call.arguments as Map<Object?, Object?>?;
          final text = args?['text'] as String?;
          if (text != null) {
            copiedTexts.add(text);
          }
        }
        return null;
      });
  addTearDown(() {
    dismissAllToast();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
  return copiedTexts;
}

/// 推进时钟直到 `oktoast` 默认 3 秒计时器结束，避免测试退出时残留 pending timer。
Future<void> flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}
