import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goodtv_launcher/widgets/app_spotlight.dart';

void main() {
  late Directory root;
  late Directory folder;
  late SpotlightStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('spotlight_test_');
    folder = Directory('${root.path}/spotlight');
    folder.createSync();
    store = SpotlightStore(directory: () async => folder);
  });

  tearDown(() {
    store.dispose();
    root.deleteSync(recursive: true);
  });

  File touch(String name) => File('${folder.path}/$name')
    ..createSync()
    ..writeAsBytesSync([0]);

  test('picks up jpg, jpeg, png and webp files by package name', () async {
    touch('com.example.a.jpg');
    touch('com.example.b.jpeg');
    touch('com.example.c.PNG');
    touch('com.example.d.webp');

    await store.refresh();

    expect(store.fileFor('com.example.a')?.path, endsWith('com.example.a.jpg'));
    expect(
      store.fileFor('com.example.b')?.path,
      endsWith('com.example.b.jpeg'),
    );
    expect(store.fileFor('com.example.c')?.path, endsWith('com.example.c.PNG'));
    expect(
      store.fileFor('com.example.d')?.path,
      endsWith('com.example.d.webp'),
    );
  });

  test('ignores files with other extensions', () async {
    touch('com.example.gif.gif');
    touch('com.example.txt.txt');
    touch('com.example.none');

    await store.refresh();

    expect(store.fileFor('com.example.gif'), isNull);
    expect(store.fileFor('com.example.txt'), isNull);
    expect(store.fileFor('com.example.none'), isNull);
  });

  test('creates the folder when it is missing', () async {
    final missing = Directory('${root.path}/nested/spotlight');
    final other = SpotlightStore(directory: () async => missing);
    addTearDown(other.dispose);

    expect(missing.existsSync(), isFalse);
    await other.refresh();
    expect(missing.existsSync(), isTrue);
    expect(other.fileFor('com.example.a'), isNull);
  });

  test('fileFor returns null for unknown packages', () async {
    touch('com.example.a.jpg');

    await store.refresh();

    expect(store.fileFor('com.example.unknown'), isNull);
  });

  test('notifies listeners only when the scanned files change', () async {
    var notifications = 0;
    store.addListener(() => notifications++);

    touch('com.example.a.jpg');
    await store.refresh();
    expect(notifications, 1);

    await store.refresh();
    expect(notifications, 1);

    touch('com.example.b.png');
    await store.refresh();
    expect(notifications, 2);
  });
}
