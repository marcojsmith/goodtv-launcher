import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:goodtv_launcher/models/app.dart';
import 'package:goodtv_launcher/providers/apps_service.dart';
import 'package:provider/provider.dart';

/// The focused dock app's name in large type above the dock.
class DockShelfTitle extends StatelessWidget {
  const DockShelfTitle({super.key, required this.focusedApp});

  final ValueListenable<App?> focusedApp;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<App?>(
      valueListenable: focusedApp,
      builder: (context, app, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: app == null
            ? const SizedBox(key: ValueKey('none'), height: 64)
            : SizedBox(
                key: ValueKey(app.packageName),
                height: 64,
                child: Text(
                  app.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 44,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 16,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// A soft glow rising from the bottom of the screen in the focused dock app's
/// colour. It fades out when nothing on the dock is focused.
class DockShelfGlow extends StatelessWidget {
  const DockShelfGlow({
    super.key,
    required this.focusedApp,
    this.skip,
    this.refresh,
  });

  final ValueListenable<App?> focusedApp;

  /// Packages for which the glow stays off (e.g. they show a spotlight image).
  final bool Function(String packageName)? skip;

  /// Rebuilds the glow when this changes (e.g. the spotlight store).
  final Listenable? refresh;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([focusedApp, refresh]),
        builder: (context, _) {
          final app = focusedApp.value;
          final hidden = app == null || (skip?.call(app.packageName) ?? false);
          return FutureBuilder<Color?>(
            future: app == null || hidden
                ? Future<Color?>.value(null)
                : AppColors.of(context.read<AppsService>(), app.packageName),
            builder: (context, snapshot) {
              final target = (snapshot.data ?? Colors.transparent).withValues(
                alpha: snapshot.data == null ? 0 : 0.5,
              );
              return TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: target),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
                builder: (context, color, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, 1.25),
                      radius: 1.1,
                      colors: [
                        color ?? Colors.transparent,
                        (color ?? Colors.transparent).withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// The main colour of an app's banner (or icon), cached per package.
class AppColors {
  static final Map<String, Color?> _cache = {};

  static Future<Color?> of(AppsService apps, String packageName) async {
    if (_cache.containsKey(packageName)) return _cache[packageName];
    Color? color;
    try {
      var bytes = await apps.getAppBanner(packageName);
      if (bytes.isEmpty) bytes = await apps.getAppIcon(packageName);
      if (bytes.isNotEmpty) color = await _dominant(bytes);
    } catch (_) {
      color = null;
    }
    _cache[packageName] = color;
    return color;
  }

  /// Picks the most common vivid hue: greys, whites and blacks are skipped so a
  /// logo on a white tile still gives its brand colour. Null when the artwork
  /// has no vivid colour.
  static Future<Color?> _dominant(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 32);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    if (data == null) return null;

    const bins = 12;
    final weight = List<double>.filled(bins, 0);
    final r = List<double>.filled(bins, 0);
    final g = List<double>.filled(bins, 0);
    final b = List<double>.filled(bins, 0);
    for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
      if (data.getUint8(i + 3) < 128) continue;
      final pr = data.getUint8(i), pg = data.getUint8(i + 1);
      final pb = data.getUint8(i + 2);
      final hsv = HSVColor.fromColor(Color.fromARGB(255, pr, pg, pb));
      if (hsv.saturation < 0.35 || hsv.value < 0.25) continue;
      final bin = min(bins - 1, (hsv.hue / 360 * bins).floor());
      final w = hsv.saturation * hsv.value;
      weight[bin] += w;
      r[bin] += pr * w;
      g[bin] += pg * w;
      b[bin] += pb * w;
    }
    var best = 0;
    for (var i = 1; i < bins; i++) {
      if (weight[i] > weight[best]) best = i;
    }
    if (weight[best] < 2) return null;
    final w = weight[best];
    return Color.fromARGB(
      255,
      (r[best] / w).round(),
      (g[best] / w).round(),
      (b[best] / w).round(),
    );
  }
}
