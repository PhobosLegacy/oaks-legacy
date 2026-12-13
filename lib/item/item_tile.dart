import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/catch_card.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// One saved Pokémon in Collection, Looking For or For Trade.
///
/// Every detail has a fixed slot (gender, shiny/alpha/costume, ball,
/// level, ability, game). Unset details keep their slot with a faint
/// placeholder, so the same detail sits in the same place on every card.
/// Long-press removes the Pokémon (the screen offers Undo).
class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onDelete,
    this.lookingFor = false,
  });

  final Item item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// On Looking For, unset details mean "any", so the placeholders say so.
  final bool lookingFor;

  static const _faint = Color(0x26FFFADE);
  static const _placeholderText = Color(0x73FFFADE);

  @override
  Widget build(BuildContext context) {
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
        child: InkWell(
          onTap: onTap,
          onLongPress: onDelete,
          splashColor: kDexMint.withValues(alpha: 0.20),
          highlightColor: kDexMint.withValues(alpha: 0.10),
          hoverColor: kDexMint.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 10, 8),
            child: Row(
              children: [
                Hero(
                  tag: item.ref,
                  child: dexSprite(
                      '${kImageLocalPrefix}mons/${item.displayImage}',
                      spriteSize),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _nameRow(compact),
                      const SizedBox(height: 2),
                      _numberRow(compact),
                      const SizedBox(height: 6),
                      _infoBar(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  // Row 1: name, then the gender slot.
  Widget _nameRow(bool compact) {
    return Row(
      children: [
        Expanded(
          child: Text(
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
        ),
        const SizedBox(width: 6),
        SizedBox.square(dimension: 20, child: _gender()),
      ],
    );
  }

  Widget? _gender() {
    switch (item.gender) {
      case PokemonGender.male:
      case PokemonGender.maleOnly:
        return const Tooltip(
            message: 'Male',
            child: Icon(Icons.male, color: Color(0xFF7EB6FF), size: 20));
      case PokemonGender.female:
      case PokemonGender.femaleOnly:
        return const Tooltip(
            message: 'Female',
            child: Icon(Icons.female, color: Color(0xFFFF5C6A), size: 20));
      default:
        return null;
    }
  }

  // Row 2: number and types, then the three attribute slots.
  Widget _numberRow(bool compact) {
    final number = item.natDexNumber.isNotEmpty ? item.natDexNumber : item.number;
    Widget slot(PokemonAttributes attribute, IconData icon, Color color,
        String label) {
      final on = item.attributes.contains(attribute);
      return SizedBox.square(
        dimension: 18,
        child: on
            ? Tooltip(
                message: label, child: Icon(icon, size: 16, color: color))
            : null,
      );
    }

    return Row(
      children: [
        if (number.isNotEmpty) ...[
          Text('#$number',
              style: const TextStyle(
                  color: kDexMuted, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
        ],
        typeIcon(item.type1, compact ? 16 : 18),
        if (item.type2 != null) ...[
          const SizedBox(width: 3),
          typeIcon(item.type2, compact ? 16 : 18),
        ],
        const Spacer(),
        slot(PokemonAttributes.isShiny, Icons.auto_awesome, kDexWarn, 'Shiny'),
        const SizedBox(width: 2),
        slot(PokemonAttributes.isAlpha, Icons.bolt, const Color(0xFFFF7A7A),
            'Alpha'),
        const SizedBox(width: 2),
        slot(PokemonAttributes.hasCostume, Icons.checkroom, kDexMint,
            'Costume'),
      ],
    );
  }

  // Row 3: ball · level · ability · game, each in a fixed place.
  Widget _infoBar() {
    final ball = item.ball;
    final hasBall = ball != PokeballType.undefined;
    final hasLevel = item.level.isNotEmpty && item.level != kValueNotFound;
    final hasAbility =
        item.ability.isNotEmpty && item.ability != kValueNotFound;
    final game = item.currentLocation;
    final hasGame = game.isNotEmpty && game != 'Unknown';

    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Tooltip(
            message: hasBall ? ball.getBallName() : 'No Poké Ball set',
            child: SizedBox.square(
              dimension: 22,
              child: hasBall
                  ? dexNetworkImage(ball.getImagePath(), 22)
                  : _emptySlot(circle: true),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 50,
            child: Text(
              hasLevel
                  ? 'Lv. ${item.level}'
                  : (lookingFor ? 'Any Lv.' : 'Lv. —'),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                color: hasLevel ? Colors.white : _placeholderText,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              hasAbility
                  ? item.ability
                  : (lookingFor ? 'Any ability' : 'Ability —'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: hasAbility ? Colors.white : _placeholderText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontStyle: hasAbility ? FontStyle.normal : FontStyle.italic,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: hasGame
                ? game.replaceFirst(RegExp(r'^Pokemon '), '')
                : 'No game set',
            child: SizedBox.square(
              dimension: 22,
              child: hasGame
                  ? dexNetworkImage(
                      '$kImageLocalPrefix${Game.gameIcon(game)}', 22)
                  : _emptySlot(circle: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptySlot({required bool circle}) {
    return Center(
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(4),
          border: Border.all(color: _faint, width: 1.5),
        ),
      ),
    );
  }
}
