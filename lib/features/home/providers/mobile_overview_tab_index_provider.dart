import 'package:flutter_riverpod/flutter_riverpod.dart';

const int kMobileOverviewTabHome = 0;
const int kMobileOverviewTabPlaylists = 1;
const int kMobileOverviewTabMoments = 2;
const int kMobileOverviewTabClips = 3;

/// 移动端首页当前 tab 序号，供移动壳控制边缘侧滑打开抽屉及各 tab 激活感知。
final mobileOverviewTabIndexProvider =
    NotifierProvider.autoDispose<MobileOverviewTabIndex, int>(
      MobileOverviewTabIndex.new,
    );

class MobileOverviewTabIndex extends Notifier<int> {
  @override
  int build() => kMobileOverviewTabHome;

  void report(int index) {
    state = index;
  }
}

/// 由功能指南等外部入口写入的一次性首页 tab 切换请求，消费后立即清空。
final mobileOverviewTabRequestProvider =
    NotifierProvider<MobileOverviewTabRequest, int?>(
      MobileOverviewTabRequest.new,
    );

class MobileOverviewTabRequest extends Notifier<int?> {
  @override
  int? build() => null;

  void request(int index) {
    state = index;
  }

  void clear() {
    state = null;
  }
}
