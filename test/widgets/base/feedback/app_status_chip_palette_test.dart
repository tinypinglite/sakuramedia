import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';

void main() {
  group('AppStatusSemantic.fromWire', () {
    test('常见状态字符串归一', () {
      expect(
        AppStatusSemantic.fromWire('  In-Progress '),
        AppStatusSemantic.inProgress,
      );
      expect(AppStatusSemantic.fromWire('pending'), AppStatusSemantic.queued);
      expect(AppStatusSemantic.fromWire('partial'), AppStatusSemantic.warning);
      expect(AppStatusSemantic.fromWire('failed'), AppStatusSemantic.error);
      expect(AppStatusSemantic.fromWire('blocked'), AppStatusSemantic.muted);
    });

    test('未知/空值回落到 neutral', () {
      expect(AppStatusSemantic.fromWire(null), AppStatusSemantic.neutral);
      expect(
        AppStatusSemantic.fromWire('future_status'),
        AppStatusSemantic.neutral,
      );
    });
  });
}
