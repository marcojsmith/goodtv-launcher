import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// The only host that gets Apple Root CA as an extra trust anchor.
const String appleAerialsHost = 'sylvan.apple.com';

const String _appleRootCaAsset = 'assets/certs/apple_root_ca.pem';

http.Client? _appleClient;

/// Returns the HTTP client to use for a request to [uri].
///
/// Dart's own TLS ignores Android's network security config, so the Apple
/// Root CA trust for [appleAerialsHost] is set up here as well. Requests to
/// that exact host use a client that trusts the system store plus Apple Root
/// CA. Every other host gets a plain client that trusts only the system store.
///
/// Callers must close the returned client unless [isAppleAerialsClient] is
/// true for it, because that client is cached and shared.
///
/// Residual risk: redirects are followed as usual. A `SecurityContext` applies
/// to the whole client, not to one host, so a redirect from sylvan.apple.com to
/// another host is also checked against Apple Root CA as well as the system
/// store. The extra anchor only matters for certificates that chain to Apple
/// Root CA; any other redirect target is checked as before.
/// Accepted by the coordinator on 2026-12-13.
Future<http.Client> feedClientFor(
  Uri uri, {
  Future<List<int>> Function()? loadRootCa,
}) async {
  if (uri.host != appleAerialsHost) return http.Client();
  final cached = _appleClient;
  if (cached != null) return cached;
  final context = SecurityContext(withTrustedRoots: true)
    ..setTrustedCertificatesBytes(await (loadRootCa ?? _loadBundledRootCa)());
  return _appleClient ??= IOClient(HttpClient(context: context));
}

/// True when [client] is the cached Apple Aerials client, which must not be
/// closed by the caller.
bool isAppleAerialsClient(http.Client client) =>
    _appleClient != null && identical(client, _appleClient);

Future<List<int>> _loadBundledRootCa() async {
  final data = await rootBundle.load(_appleRootCaAsset);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
