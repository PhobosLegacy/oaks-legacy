import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/evolution.dart';
import 'package:oaks_legacy/models/pokemon.dart';

const kDexNavy = Color(0xFF1D1E33);
const kDexPanel = Color(0xFF16172A);
const kDexSheet = Color(0xFF17182C);
const kDexCard = Color(0xFF644442);
const kDexShadow = Color(0xFF341818);
const kDexCream = Color(0xFFFFFADE);
const kDexMint = Color(0xFF87D6BC);
const kDexConfirm = Color(0xFF00C895);
const kDexConfirmInk = Color(0xFF2A3E59);
const kDexWarn = Color(0xFFF9F871);
const kDexMuted = Color(0xB8FFFFFF);
const kDexBallAsset = 'images/background/ball_light.png';

const List<PokemonType> kTypeOrder = [
  PokemonType.normal,
  PokemonType.fire,
  PokemonType.water,
  PokemonType.electric,
  PokemonType.grass,
  PokemonType.ice,
  PokemonType.fighting,
  PokemonType.poison,
  PokemonType.ground,
  PokemonType.flying,
  PokemonType.psychic,
  PokemonType.bug,
  PokemonType.rock,
  PokemonType.ghost,
  PokemonType.dragon,
  PokemonType.dark,
  PokemonType.steel,
  PokemonType.fairy,
];

const List<String> kRegionTags = ["Alolan", "Galarian", "Hisuian", "Paldean"];

final RegExp _gimmickPattern =
    RegExp(r'\b(Mega|Gigantamax|Primal|Eternamax)\b');

enum SpriteGender { male, female, both, genderless }

class DexSprite {
  final String file;
  final bool shiny;
  final SpriteGender gender;

  DexSprite(this.file)
      : shiny = file.contains('-shiny-'),
        gender = file.contains('-g.')
            ? SpriteGender.genderless
            : file.contains('-mf.')
                ? SpriteGender.both
                : file.contains('-f.')
                    ? SpriteGender.female
                    : file.contains('-m.')
                        ? SpriteGender.male
                        : SpriteGender.both;
}

class DexForm {
  final String id;
  final Pokemon pokemon;
  final DexSpecies species;
  final DexForm? parent;
  final bool isDefault;
  final String label;
  final String short;
  final String? tag;
  final List<DexSprite> sprites;
  final List<DexForm> children = [];

  DexForm._({
    required this.id,
    required this.pokemon,
    required this.species,
    required this.parent,
    required this.isDefault,
    required this.label,
    required this.short,
    required this.tag,
    required this.sprites,
  });

  int get speciesNumber => species.number;
  String get numberLabel => species.numberLabel;
  PokemonType get type1 => pokemon.type1;
  PokemonType? get type2 => pokemon.type2;
  bool get isGimmick => _gimmickPattern.hasMatch(label);
  bool get hasShiny => sprites.any((s) => s.shiny);
  bool get hasGenderSplit {
    final genders = sprites.map((s) => s.gender).toSet();
    return genders.contains(SpriteGender.male) &&
        genders.contains(SpriteGender.female);
  }

  int get gimmickRank {
    if (RegExp(r'\bMega\b').hasMatch(label)) return 0;
    if (label.contains('Gigantamax')) return 1;
    if (label.contains('Primal')) return 2;
    return 3;
  }

  String? sprite(
      {bool shiny = false, SpriteGender gender = SpriteGender.both}) {
    if (sprites.isEmpty) return null;
    final variant = sprites.where((s) => s.shiny == shiny).toList();
    final pool =
        variant.isNotEmpty ? variant : sprites.where((s) => !s.shiny).toList();
    final list = pool.isNotEmpty ? pool : sprites;
    final match = list.firstWhereOrNull((s) => s.gender == gender) ??
        list.firstWhereOrNull((s) =>
            s.gender == SpriteGender.both ||
            s.gender == SpriteGender.genderless) ??
        list.first;
    return '${kImageLocalPrefix}mons/${match.file}';
  }
}

class DexSpecies {
  final int number;
  final String numberLabel;
  final String name;
  final String generation;
  final Pokemon pokemon;
  final List<DexForm> forms = [];
  late final DexForm base;

  DexSpecies(this.pokemon)
      : number = int.parse(pokemon.number),
        numberLabel = pokemon.number,
        name = pokemon.name,
        generation = pokemon.generation;
}

class EvoEdge {
  final int from;
  final int to;
  final String method;
  final String? fromTag;
  final String? toTag;
  final Map<String, String> forms;

  EvoEdge(this.from, Evolution evolution)
      : to = int.parse(evolution.to),
        method = evolution.method,
        fromTag = evolution.fromTag,
        toTag = evolution.toTag,
        forms = evolution.forms;
}

String? regionTag(String value) {
  if (value.isEmpty) return null;
  for (final tag in kRegionTags) {
    if (value == tag || value.startsWith('$tag ')) return tag;
  }
  return null;
}

String _formLabel(String speciesName, Pokemon raw, bool isDefault) {
  if (isDefault) return speciesName;
  final name = raw.name.isNotEmpty ? raw.name : speciesName;
  final formName = raw.formName.trim();
  if (formName.isNotEmpty && !name.contains(formName)) {
    return '$name ($formName)';
  }
  return name;
}

String _shortLabel(String speciesName, String label, bool isDefault) {
  if (isDefault) return 'Base';
  final short = label
      .replaceFirst(speciesName, '')
      .replaceAll(RegExp(r'[()]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return short.isEmpty ? label : short;
}

/// `Pokemon.createPokedex` prepends a copy of the parent to every list of
/// forms; the copy shares the parent's `image` list instance.
List<Pokemon> realForms(Pokemon pokemon) =>
    pokemon.forms.where((f) => !identical(f.image, pokemon.image)).toList();

String typeName(PokemonType type) =>
    type.name[0].toUpperCase() + type.name.substring(1);

class DexData {
  static List<DexSpecies> species = [];
  static final Map<int, DexSpecies> byNumber = {};
  static List<EvoEdge> edges = [];
  static List<Pokemon>? _source;

  static Future<void> ensure(List<Pokemon> pokedex) async {
    if (identical(_source, pokedex)) return;
    _ingest(pokedex);
    _source = pokedex;
  }

  static void _ingest(List<Pokemon> pokedex) {
    species = [];
    byNumber.clear();
    edges = [
      for (final pokemon in pokedex)
        for (final evolution in pokemon.evolutions)
          EvoEdge(int.parse(pokemon.number), evolution),
    ];
    for (final pokemon in pokedex) {
      final entry = DexSpecies(pokemon);
      final base = DexForm._(
        id: '${entry.numberLabel}:base',
        pokemon: pokemon,
        species: entry,
        parent: null,
        isDefault: true,
        label: entry.name,
        short: pokemon.formName.trim().isNotEmpty
            ? pokemon.formName.trim()
            : 'Base',
        tag: regionTag(pokemon.name) ?? regionTag(pokemon.formName),
        sprites: pokemon.image.map((f) => DexSprite('$f')).toList(),
      );
      entry.base = base;
      entry.forms.add(base);
      final children = realForms(pokemon);
      for (var i = 0; i < children.length; i++) {
        _walk(children[i], entry, '${entry.numberLabel}:f$i', base);
      }
      species.add(entry);
      byNumber[entry.number] = entry;
    }
  }

  static void _walk(Pokemon raw, DexSpecies entry, String id, DexForm parent) {
    final label = _formLabel(entry.name, raw, false);
    final form = DexForm._(
      id: id,
      pokemon: raw,
      species: entry,
      parent: parent,
      isDefault: false,
      label: label,
      short: _shortLabel(entry.name, label, false),
      tag: regionTag(raw.name) ?? regionTag(raw.formName),
      sprites: raw.image.map((f) => DexSprite('$f')).toList(),
    );
    entry.forms.add(form);
    parent.children.add(form);
    final children = realForms(raw);
    for (var i = 0; i < children.length; i++) {
      _walk(children[i], entry, '$id.$i', form);
    }
  }

  static DexForm? formFor(Pokemon pokemon) {
    final entry = byNumber[int.tryParse(pokemon.number) ?? -1];
    if (entry == null) return null;
    for (final form in entry.forms) {
      if (identical(form.pokemon, pokemon)) return form;
    }
    for (final form in entry.forms) {
      if (identical(form.pokemon.image, pokemon.image)) return form;
    }
    return entry.base;
  }
}

class TypeBall extends StatelessWidget {
  const TypeBall({super.key, this.form, this.size = 280, this.tint = 1})
      : type1 = null,
        type2 = null;

  /// Tinted by explicit types, for screens that show an [Item] rather
  /// than a [DexForm] (the tracker details hero).
  const TypeBall.types({
    super.key,
    required PokemonType this.type1,
    this.type2,
    this.size = 280,
    this.tint = 1,
  }) : form = null;

  final DexForm? form;
  final PokemonType? type1;
  final PokemonType? type2;
  final double size;

  /// 0 shows the faint untinted ball used behind the Pokédex list,
  /// 1 shows the type-tinted ball behind the detail sprite.
  final double tint;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(kDexBallAsset,
        width: size, height: size, fit: BoxFit.contain);
    final plain = Opacity(opacity: 0.1 * (1 - tint), child: image);
    final first = form?.type1 ?? type1;
    final second = form != null ? form!.type2 : type2;
    if (first == null || tint == 0) {
      return SizedBox(width: size, height: size, child: plain);
    }
    final glow = Pokemon.typeColor(first, false);
    final glow2 = second == null ? glow : Pokemon.typeColor(second, false);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (tint < 1) plain,
          Opacity(
            opacity: 0.82 * tint,
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (rect) => LinearGradient(
                begin: const Alignment(-0.79, -0.62),
                end: const Alignment(0.79, 0.62),
                colors: [glow, glow, glow2, glow2],
                stops: const [0, 0.4, 0.6, 1],
              ).createShader(rect),
              child: image,
            ),
          ),
        ],
      ),
    );
  }
}

Widget dexSprite(String? url, double size, {BoxFit fit = BoxFit.contain}) {
  if (url == null) {
    return SizedBox(
      width: size,
      height: size,
      child: const Center(child: Text('—', style: TextStyle(color: kDexMuted))),
    );
  }
  return dexNetworkImage(url, size, fit: fit);
}

/// A network image that shows a spinning Poké Ball until its first frame.
Widget dexNetworkImage(String url, double size, {BoxFit fit = BoxFit.contain}) {
  return Image.network(
    url,
    width: size,
    height: size,
    fit: fit,
    gaplessPlayback: true,
    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
      if (wasSynchronouslyLoaded || frame != null) return child;
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: DexSpinningBall(size: (size * 0.42).clamp(16, 72))),
      );
    },
    errorBuilder: (_, __, ___) => SizedBox(width: size, height: size),
  );
}

/// Full-screen spinning Poké Ball. The route cannot be dismissed.
Route<void> dexBallLoadingRoute({String label = 'Please wait'}) {
  return PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: false,
    barrierColor: const Color(0xE6080812),
    barrierLabel: label,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, __, ___) => const PopScope(
      canPop: false,
      child: Center(child: DexSpinningBall(size: 112)),
    ),
  );
}

class DexSpinningBall extends StatefulWidget {
  const DexSpinningBall({super.key, required this.size});

  final double size;

  @override
  State<DexSpinningBall> createState() => _DexSpinningBallState();
}

class _DexSpinningBallState extends State<DexSpinningBall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _spin,
      child:
          Image.asset(kDexBallAsset, width: widget.size, height: widget.size),
    );
  }
}

Widget typeIcon(PokemonType? type, double size) {
  if (type == null) return const SizedBox.shrink();
  return SizedBox(
      width: size, height: size, child: Pokemon.typeImage(type, size: size));
}
