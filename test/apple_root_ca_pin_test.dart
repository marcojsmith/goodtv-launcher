import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// SHA-256 of Apple Root CA (C=US, O=Apple Inc., CN=Apple Root CA), as
/// published by Apple and checked on 2026-12-13.
const _appleRootCaSha256 =
    'b0b1730ecbc7ff4505142c49f1295e6eda6bcaed7e2c68c5be91b5a11001f024';

List<int> _derFromPem(String pem) {
  final body = pem
      .split('\n')
      .where((line) => !line.startsWith('-----'))
      .join()
      .replaceAll(RegExp(r'\s'), '');
  return base64.decode(body);
}

void main() {
  for (final path in [
    'assets/certs/apple_root_ca.pem',
    'android/app/src/main/res/raw/apple_root_ca.pem',
  ]) {
    test('$path is Apple Root CA', () {
      final der = _derFromPem(File(path).readAsStringSync());
      expect(sha256.convert(der).toString(), _appleRootCaSha256);
    });
  }
}
