import 'package:flutter/material.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// Square tool button used on the home bar. Matches the Pokédex filter button:
/// cream glyph, mint wash while the pointer is over it.
class DexIconButton extends StatefulWidget {
  const DexIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = kDexCream,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;

  @override
  State<DexIconButton> createState() => _DexIconButtonState();
}

class _DexIconButtonState extends State<DexIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Material(
          color: _hover ? const Color(0x1F87D6BC) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.onTap,
            child: SizedBox.square(
              dimension: 44,
              child: Icon(widget.icon, color: widget.color, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}
