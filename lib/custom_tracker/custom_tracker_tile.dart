import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// One entry while building a custom tracker, styled like the other cards.
///
/// The number is edited in place (it becomes the entry's number in the
/// tracker); Shiny and Costume toggle on the card; ✕ removes the entry.
class CustomTrackerTile extends StatefulWidget {
  const CustomTrackerTile({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onRemove,
  });

  final Item item;

  /// Called after the number, shiny or costume changes.
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  State<CustomTrackerTile> createState() => _CustomTrackerTileState();
}

class _CustomTrackerTileState extends State<CustomTrackerTile> {
  late final TextEditingController _number =
      TextEditingController(text: widget.item.number);

  @override
  void didUpdateWidget(CustomTrackerTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Numbers can change from outside (e.g. "Number in order").
    if (_number.text != widget.item.number) _number.text = widget.item.number;
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _toggle(PokemonAttributes attribute) {
    final item = widget.item;
    setState(() {
      // A new list each time: copied items can share the old one.
      item.attributes = item.attributes.contains(attribute)
          ? item.attributes.where((a) => a != attribute).toList()
          : [...item.attributes, attribute];
      if (attribute == PokemonAttributes.isShiny) {
        try {
          item.displayImage = item.updateDisplayImage();
        } catch (_) {}
      }
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxHeight < 112;
      final spriteSize = compact ? 72.0 : 84.0;
      return Material(
        color: Colors.black.withValues(alpha: 0.28),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0x0AFFFFFF)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            children: [
              dexSprite('${kImageLocalPrefix}mons/${item.displayImage}',
                  spriteSize),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 16 : 18,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _numberField(),
                        const SizedBox(width: 8),
                        typeIcon(item.type1, compact ? 16 : 18),
                        if (item.type2 != null) ...[
                          const SizedBox(width: 3),
                          typeIcon(item.type2, compact ? 16 : 18),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _toggleChip(PokemonAttributes.isShiny,
                            Icons.auto_awesome, 'Shiny', kDexWarn),
                        const SizedBox(width: 6),
                        _toggleChip(PokemonAttributes.hasCostume,
                            Icons.checkroom, 'Costume', kDexMint),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: widget.onRemove,
                icon: const Icon(Icons.close, color: kDexMuted, size: 20),
              ),
            ],
          ),
        ),
      );
    });
  }

  /// "#" plus a small inline field: the entry's number in this tracker.
  Widget _numberField() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('#',
            style: TextStyle(
                color: kDexMuted, fontSize: 13, fontWeight: FontWeight.w800)),
        SizedBox(
          width: 46,
          child: TextField(
            controller: _number,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            onChanged: (value) {
              widget.item.number = value;
              widget.onChanged();
            },
            cursorColor: kDexMint,
            style: const TextStyle(
                color: kDexCream, fontSize: 13, fontWeight: FontWeight.w800),
            decoration: const InputDecoration(
              isDense: true,
              hintText: '—',
              hintStyle: TextStyle(color: Color(0x73FFFADE)),
              contentPadding: EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Color(0x33FFFADE))),
              focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: kDexMint, width: 2)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _toggleChip(
      PokemonAttributes attribute, IconData icon, String label, Color color) {
    final on = widget.item.attributes.contains(attribute);
    return Material(
      color: on ? color.withValues(alpha: 0.18) : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
            color: on ? color.withValues(alpha: 0.8) : const Color(0x24FFFADE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _toggle(attribute),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: on ? color : kDexMuted),
              const SizedBox(width: 4),
              Text(label,
                  style: TextStyle(
                      color: on ? kDexCream : kDexMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}
