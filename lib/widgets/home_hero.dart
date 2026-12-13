import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Full-bleed hero for the Apple-style Home.
///
/// The launcher's wallpaper is already painted behind every screen, so this
/// widget only paints the artwork (the first Watch Next poster) over it and a
/// bottom scrim so the dock icons stay readable. With no artwork it paints
/// nothing and the wallpaper shows through unchanged.
class HomeHero extends StatelessWidget {
  const HomeHero({super.key, this.artwork});

  final Uint8List? artwork;

  @override
  Widget build(BuildContext context) {
    final image = artwork;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (image != null)
          Image.memory(
            image,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.45, 1],
              colors: [Color(0x00000000), Color(0xB3000000)],
            ),
          ),
        ),
      ],
    );
  }
}
