import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

import '../../../../support/pump_with_providers.dart';

void main() {
  testWidgets('扁平表面透传紧约束，与液态玻璃一致', (tester) async {
    BoxConstraints? flatConstraints;
    BoxConstraints? liquidConstraints;

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Column(
        children: <Widget>[
          AppSurfaceStyleScope(
            style: AppSurfaceStyle.flat,
            child: AppSurface(
              width: 200,
              height: 36,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  flatConstraints = constraints;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          AppSurfaceStyleScope(
            style: AppSurfaceStyle.liquid,
            child: AppSurface(
              width: 200,
              height: 36,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  liquidConstraints = constraints;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ],
      ),
    );

    expect(flatConstraints, isNotNull);
    expect(flatConstraints, equals(liquidConstraints));
    expect(flatConstraints!.isTight, isTrue);
    expect(flatConstraints!.maxHeight, 36);
  });

  testWidgets('扁平模式下 compact 下拉框文案与箭头垂直居中', (tester) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: Center(
        child: SizedBox(
          width: 196,
          child: AppSurfaceStyleScope(
            style: AppSurfaceStyle.flat,
            child: AppSelectField<String>(
              label: '时间范围',
              value: '24h',
              size: AppSelectFieldSize.compact,
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: '24h', child: Text('最近 24 小时')),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    final surfaceRect = tester.getRect(find.byType(AppSurface));
    final textRect = tester.getRect(find.text('最近 24 小时'));
    final iconRect = tester.getRect(
      find.byIcon(Icons.keyboard_arrow_down_rounded),
    );

    expect(textRect.center.dy, closeTo(surfaceRect.center.dy, 0.5));
    expect(iconRect.center.dy, closeTo(surfaceRect.center.dy, 0.5));
  });
}
