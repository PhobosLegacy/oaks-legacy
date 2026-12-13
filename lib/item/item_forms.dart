import 'package:flutter/material.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/tracker/tracker_tiles.dart';

/// The forms of one tracker entry, as tracker tiles in a dialog.
class ShowItemForms extends StatefulWidget {
  const ShowItemForms({
    super.key,
    required this.pokemons,
    required this.indexes,
    required this.isLowerTile,
    this.onStateChange,
    required this.trackerInfo,
  });

  final bool isLowerTile;
  final List<Item> pokemons;
  final List<int> indexes;
  final List<String> trackerInfo;
  final Function()? onStateChange;

  @override
  State<ShowItemForms> createState() => _ShowItemFormsState();
}

class _ShowItemFormsState extends State<ShowItemForms> {
  void _changed() {
    if (mounted) setState(() {});
    widget.onStateChange?.call();
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = widget.pokemons.current(widget.indexes);
    final done = pokemon.forms.where((form) => form.captured).length;
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: kDexSheet,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 720,
          maxHeight: size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(pokemon.displayName,
                            style: const TextStyle(
                                color: kDexCream,
                                fontSize: 22,
                                fontWeight: FontWeight.w800)),
                        Text('$done of ${pokemon.forms.length} forms caught',
                            style: const TextStyle(color: kDexMuted)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: kDexCream),
                  ),
                ],
              ),
            ),
            Flexible(
              child: LayoutBuilder(builder: (context, box) {
                const gap = 10.0;
                final inner = box.maxWidth - 24;
                final columns = inner >= 560 ? 2 : 1;
                final width = (inner - gap * (columns - 1)) / columns;
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var i = 0; i < pokemon.forms.length; i++)
                        SizedBox(
                          width: width,
                          height: 92,
                          child: TrackerTile(
                            isLowerTile: widget.isLowerTile,
                            pokemons: widget.pokemons,
                            indexes: [...widget.indexes, i],
                            onStateChange: _changed,
                            trackerInfo: widget.trackerInfo,
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
