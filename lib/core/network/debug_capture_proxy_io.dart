import 'dart:io';

import 'package:flutter/foundation.dart';

void installDebugCaptureHttpProxyImpl(String captureProxyUrl) {
  HttpOverrides.global = _CaptureHttpOverrides(captureProxyUrl);
  debugPrint('[capture-proxy] dart-http -> $captureProxyUrl');
}

class _CaptureHttpOverrides extends HttpOverrides {
  _CaptureHttpOverrides(this._captureProxyUrl);

  final String _captureProxyUrl;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    final proxy = Uri.parse(_captureProxyUrl);
    client.findProxy = (uri) {
      if (_isLoopback(uri.host)) {
        return 'DIRECT';
      }
      return 'PROXY ${proxy.host}:${proxy.port}';
    };
    // 仅用于本地 Charles 抓包；关闭开关后不会安装这个覆盖。
    client.badCertificateCallback = (_, _, _) => true;
    return client;
  }

  static bool _isLoopback(String host) {
    return host == '127.0.0.1' || host == 'localhost' || host == '::1';
  }
}
