import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 移动端首页当前 tab 序号，供移动壳控制边缘侧滑打开抽屉及各 tab 激活感知。
final mobileOverviewTabIndexProvider =
    NotifierProvider.autoDispose<MobileOverviewTabIndex, int>(
      MobileOverviewTabIndex.new,
    );

class MobileOverviewTabIndex extends Notifier<int> {
  @override
  int build() => 0;

  void report(int index) {
    state = index;
  }
}
