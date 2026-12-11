import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// Shared building blocks of the refactored detail screens (Pokédex and
/// tracker): background corner balls, panels, foldable sections and the
/// shiny toggle.

/// The corner half-balls of `BaseBackground`, without its centre ball,
/// which the detail hero already draws tinted by type.
class DexCornerBalls extends StatelessWidget {
  const DexCornerBalls({super.key});

  @override
  Widget build(BuildContext context) {
    DecorationImage piece(String file, Alignment alignment) => DecorationImage(
          scale: 2.5,
          alignment: alignment,
          image: AssetImage('${kImagesRoot}background/$file'),
          colorFilter: ColorFilter.mode(
            Colors.white.withValues(alpha: 0.2),
            BlendMode.modulate,
          ),
        );
    return DecoratedBox(
      decoration:
          BoxDecoration(image: piece('ball_piece_4.png', Alignment.topLeft)),
      child: DecoratedBox(
        decoration: BoxDecoration(
            image: piece('ball_piece.png', Alignment.bottomRight)),
      ),
    );
  }
}

class DexPanel extends StatelessWidget {
  const DexPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class DexFold extends StatelessWidget {
  const DexFold({
    super.key,
    required this.title,
    required this.open,
    required this.onToggle,
    required this.child,
  });

  final String title;
  final bool open;
  final ValueChanged<bool> onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onToggle(!open),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: kDexCream,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: open ? 0 : -0.25,
                      duration: const Duration(milliseconds: 150),
                      child: const Icon(Icons.expand_more,
                          color: kDexCream, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: open
                ? Padding(padding: const EdgeInsets.only(top: 10), child: child)
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class DexShinyToggle extends StatelessWidget {
  const DexShinyToggle({super.key, required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: on ? 'Show normal artwork' : 'Show shiny artwork',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Semantics(
            button: true,
            toggled: on,
            label: on ? 'Shiny artwork' : 'Normal artwork',
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.rotate(
                        angle: math.pi / 4,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: on ? kDexWarn : kDexConfirmInk,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: on
                                  ? const Color(0xFFFFF6B8)
                                  : const Color(0x47FFFADE),
                            ),
                            boxShadow: [
                              if (on)
                                const BoxShadow(
                                  color: Color(0x80F9F871),
                                  blurRadius: 12,
                                ),
                            ],
                          ),
                        ),
                      ),
                      Icon(
                        Icons.auto_awesome,
                        size: 15,
                        color: on ? kDexConfirmInk : const Color(0xD9FFFADE),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

