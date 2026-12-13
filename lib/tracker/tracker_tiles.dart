import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/pkm_confetti.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/item/item_forms.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/tracker/tracker_details_screen.dart';
import 'package:oaks_legacy/tracker/tracker_list_screen.dart'
    show trackerAccent;

/// One Pokémon in a tracker, styled like the Pokédex cards.
///
/// Tap: catch it (or open its details once caught, or its forms).
/// Long-press a caught Pokémon to uncheck it. The tile fills the size its
/// parent gives it and switches to a compact layout below 104px tall.
class TrackerTile extends StatefulWidget {
  const TrackerTile({
    super.key,
    required this.pokemons,
    required this.indexes,
    required this.isLowerTile,
    required this.trackerInfo,
    this.onStateChange,
  });

  /// True for tiles inside the forms dialog.
  final bool isLowerTile;
  final List<Item> pokemons;
  final List<int> indexes;

  /// `[game, dex, type]` of the tracker.
  final List<String> trackerInfo;
  final Function()? onStateChange;

  @override
  State<TrackerTile> createState() => _TrackerTile();
}

class _TrackerTile extends State<TrackerTile> {
  late final ConfettiController _confetti =
      ConfettiController(duration: const Duration(seconds: 1));

  Item get _pokemon => widget.pokemons.current(widget.indexes);
  Color get _accent => trackerAccent(widget.trackerInfo.first);

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _setCaught(bool value) {
    final pokemon = _pokemon;
    setState(() {
      if (value) _confetti.play();
      pokemon.captured = value;
      pokemon.catchDate = value ? DateTime.now().toString() : '';
    });
    widget.onStateChange?.call();
  }

  void _onTap() {
    final pokemon = _pokemon;
    if (pokemon.forms.isNotEmpty) {
      _openForms();
    } else if (pokemon.captured) {
      _openDetails();
    } else {
      _setCaught(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = _pokemon;
    final accent = _accent;
    final hasForms = pokemon.forms.isNotEmpty;
    final state = Item.isCaptured(pokemon);
    final border = state == CaptureType.full
        ? accent.withValues(alpha: 0.7)
        : state == CaptureType.partial
            ? accent.withValues(alpha: 0.3)
            : const Color(0x0AFFFFFF);
    final background = state == CaptureType.full
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.10), const Color(0x47000000))
        : Colors.black.withValues(alpha: 0.28);

    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxHeight < 104;
      final spriteSize = compact ? 64.0 : 84.0;
      return Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: border, width: state == CaptureType.full ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _onTap,
          onLongPress:
              !hasForms && pokemon.captured ? () => _setCaught(false) : null,
          splashColor: accent.withValues(alpha: 0.24),
          highlightColor: accent.withValues(alpha: 0.12),
          hoverColor: accent.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 4, 6),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: spriteSize,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Hero(
                        tag: pokemon.ref,
                        child: _sprite(pokemon, spriteSize),
                      ),
                      PkmConfetti(
                          confettiController: _confetti, scaleUp: false),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _identity(pokemon, compact)),
                const SizedBox(width: 4),
                SizedBox(
                  width: 52,
                  child: Center(
                    child: hasForms
                        ? _formsProgress(pokemon, accent)
                        : _checkbox(pokemon, accent, compact),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// Uncaught Pokémon show as a silhouette unless the user reveals them.
  Widget _sprite(Item pokemon, double size) {
    final sprite =
        dexSprite('${kImageLocalPrefix}mons/${pokemon.displayImage}', size);
    final hidden = kPreferences.revealUncaught == false &&
        Item.isCaptured(pokemon) != CaptureType.full;
    if (!hidden) return sprite;
    return ColorFiltered(
      colorFilter: const ColorFilter.mode(Color(0xFF08080F), BlendMode.srcIn),
      child: sprite,
    );
  }

  Widget _identity(Item pokemon, bool compact) {
    final notes = pokemon.game.notes;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          pokemon.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: compact ? 15 : 18,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            if (pokemon.number.isNotEmpty) ...[
              Text('#${pokemon.number}',
                  style: const TextStyle(
                      color: kDexMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
            ],
            typeIcon(pokemon.type1, compact ? 16 : 20),
            if (pokemon.type2 != null) ...[
              const SizedBox(width: 3),
              typeIcon(pokemon.type2, compact ? 16 : 20),
            ],
          ],
        ),
        if (notes.isNotEmpty ||
            pokemon.attributes.contains(PokemonAttributes.hasCostume)) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              if (notes.isNotEmpty) Flexible(child: _exclusive(notes)),
              if (notes.isNotEmpty &&
                  pokemon.attributes.contains(PokemonAttributes.hasCostume))
                const SizedBox(width: 6),
              if (pokemon.attributes.contains(PokemonAttributes.hasCostume))
                _pill('Customized', kDexMint),
            ],
          ),
        ],
      ],
    );
  }

  Widget _exclusive(String notes) {
    final raw = Game.getGameExclusiveBannerColor(notes);
    final color = raw is Color && raw != Colors.black ? raw : kDexWarn;
    return _pill(notes, color);
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
            color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _checkbox(Item pokemon, Color accent, bool compact) {
    return Transform.scale(
      scale: compact ? 1.15 : 1.3,
      child: Checkbox(
        value: pokemon.captured,
        onChanged: (value) => _setCaught(value ?? false),
        checkColor: kDexNavy,
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? accent
                : Colors.transparent),
        overlayColor: WidgetStatePropertyAll(accent.withValues(alpha: 0.16)),
        side: const BorderSide(color: Color(0x99FFFADE), width: 2),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }

  /// For Pokémon with forms: how many forms are caught, as a ring.
  Widget _formsProgress(Item pokemon, Color accent) {
    final total = pokemon.forms.length;
    final done = pokemon.forms.where((form) => form.captured).length;
    return Tooltip(
      message: '$done of $total forms caught',
      child: SizedBox.square(
        dimension: 42,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: total == 0 ? 0 : done / total,
              strokeWidth: 3,
              color: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
            ),
            Center(
              child: Text('$done/$total',
                  style: const TextStyle(
                      color: kDexCream,
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetails() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TrackerDetailsPage(
          indexes: widget.indexes,
          pokemons: widget.pokemons,
          trackerInfo: widget.trackerInfo,
          onStateChange: widget.onStateChange,
        ),
      ),
    );
  }

  Future<void> _openForms() async {
    await showDialog(
      barrierColor: const Color(0xB8080810),
      context: context,
      builder: (BuildContext context) => ShowItemForms(
        isLowerTile: true,
        pokemons: widget.pokemons,
        indexes: [...widget.indexes],
        onStateChange: widget.onStateChange,
        trackerInfo: widget.trackerInfo,
      ),
    );
    // Forms may have changed while the dialog was open.
    if (mounted) setState(() {});
  }
}
