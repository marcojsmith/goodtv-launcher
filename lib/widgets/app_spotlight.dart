import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:goodtv_launcher/models/app.dart';
import 'package:path_provider/path_provider.dart';

const _kSpotlightExtensions = {'jpg', 'jpeg', 'png', 'webp'};

/// `<external files>/spotlight`, falling back to the app documents folder.
Future<Directory> spotlightDirectory() async {
  final base = Platform.isAndroid
      ? await getExternalStorageDirectory() ??
            await getApplicationDocumentsDirectory()
      : await getApplicationDocumentsDirectory();
  return Directory('${base.path}/spotlight');
}

/// Hand-picked per-app images, keyed by package name. The folder is scanned
/// on [refresh]; files named `<packageName>.jpg|jpeg|png|webp` are picked up.
class SpotlightStore extends ChangeNotifier {
  SpotlightStore({Future<Directory> Function()? directory})
    : _directory = directory ?? spotlightDirectory;

  final Future<Directory> Function() _directory;
  Map<String, File> _files = {};
  bool _disposed = false;

  File? fileFor(String packageName) => _files[packageName];

  Future<void> refresh() async {
    try {
      final dir = await _directory();
      if (!await dir.exists()) await dir.create(recursive: true);
      final found = <File>[];
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is File) found.add(entry);
      }
      found.sort((a, b) => a.path.compareTo(b.path));
      final next = <String, File>{};
      for (final file in found) {
        final name = file.path.split(RegExp(r'[\\/]')).last;
        final dot = name.lastIndexOf('.');
        if (dot <= 0) continue;
        final ext = name.substring(dot + 1).toLowerCase();
        if (!_kSpotlightExtensions.contains(ext)) continue;
        next.putIfAbsent(name.substring(0, dot), () => file);
      }
      if (_disposed || _sameFiles(_files, next)) return;
      _files = next;
      notifyListeners();
    } on FileSystemException {
      // Missing or unreadable folder: keep whatever was last scanned.
    }
  }

  static bool _sameFiles(Map<String, File> a, Map<String, File> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key]?.path != entry.value.path) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Full-screen spotlight image behind the dock while a Dock 1 app that has an
/// image is focused. Otherwise it is empty and the wallpaper shows.
class AppSpotlight extends StatelessWidget {
  const AppSpotlight({
    super.key,
    required this.focusedApp,
    required this.store,
  });

  final ValueListenable<App?> focusedApp;
  final SpotlightStore store;

  static const _gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.45, 1],
    colors: [Color(0x00000000), Color(0xB3000000)],
  );

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final cacheWidth = (mediaQuery.size.width * mediaQuery.devicePixelRatio)
        .round();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([focusedApp, store]),
        builder: (context, _) {
          final app = focusedApp.value;
          final file = app == null ? null : store.fileFor(app.packageName);
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: app == null || file == null
                ? const SizedBox.shrink(key: ValueKey('none'))
                : KeyedSubtree(
                    key: ValueKey(app.packageName),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(
                          file,
                          fit: BoxFit.cover,
                          cacheWidth: cacheWidth,
                          gaplessPlayback: true,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.shrink(),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(gradient: _gradient),
                        ),
                      ],
                    ),
                  ),
          );
        },
      ),
    );
  }
}
