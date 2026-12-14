bool isLoopbackIpAddress(String normalizedHost) {
  return normalizedHost == '::1' ||
      normalizedHost == '0:0:0:0:0:0:0:1' ||
      normalizedHost.startsWith('127.');
}

void installNetworkProxyHttpOverrides(String Function(Uri uri) resolveProxy) {}
