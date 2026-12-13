import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goodtv_launcher/apple_aerials_http.dart';
import 'package:http/http.dart' as http;

Future<List<int>> _loadRootCaFromDisk() =>
    File('assets/certs/apple_root_ca.pem').readAsBytes();

void main() {
  test('Apple Aerials host gets the cached Apple client', () async {
    final first = await feedClientFor(
      Uri.parse('https://sylvan.apple.com/Aerials/2x/entries.json'),
      loadRootCa: _loadRootCaFromDisk,
    );
    addTearDown(first.close);

    expect(isAppleAerialsClient(first), isTrue);

    final second = await feedClientFor(
      Uri.parse('https://sylvan.apple.com/Aerials/2x/entries.json'),
      loadRootCa: () async => throw StateError('should not reload the CA'),
    );
    expect(identical(first, second), isTrue);
  });

  test('other hosts get a plain client that is not the Apple client', () async {
    for (final url in [
      'https://www.reddit.com/r/EarthPorn/top.json',
      'https://evil.sylvan.apple.com/Aerials/2x/entries.json',
      'https://sylvan.apple.com.evil.example/Aerials/2x/entries.json',
      'http://sylvan.apple.com/Videos/clip.mov',
    ]) {
      final client = await feedClientFor(
        Uri.parse(url),
        loadRootCa: _loadRootCaFromDisk,
      );
      expect(isAppleAerialsClient(client), isFalse, reason: url);
      client.close();
    }
  });

  test('a plain client is never reported as the Apple client', () {
    expect(isAppleAerialsClient(http.Client()), isFalse);
  });
}
