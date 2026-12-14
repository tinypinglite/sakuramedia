import 'dart:io';

bool isLoopbackIpAddress(String normalizedHost) {
  final address = InternetAddress.tryParse(normalizedHost);
  return address?.isLoopback ?? false;
}

void installNetworkProxyHttpOverrides(String Function(Uri uri) resolveProxy) {
  HttpOverrides.global = _NetworkProxyHttpOverrides(resolveProxy);
}

class _NetworkProxyHttpOverrides extends HttpOverrides {
  _NetworkProxyHttpOverrides(this._resolveProxy);

  final String Function(Uri uri) _resolveProxy;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = _resolveProxy;
    return client;
  }
}
