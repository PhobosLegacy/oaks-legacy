import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/pokedex/add_to_list_sheet.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/evolution_line.dart';

class PokedexDetailsPage extends StatefulWidget {
  const PokedexDetailsPage({
    super.key,
    required List<Pokemon> this.pokemons,
    required List<int> this.indexes,
  })  : form = null,
        shiny = false,
        gender = null;

  const PokedexDetailsPage.form({
    super.key,
    required DexForm this.form,
    this.shiny = false,
    this.gender,
  })  : pokemons = null,
        indexes = null;

  final List<Pokemon>? pokemons;
  final List<int>? indexes;
  final DexForm? form;
  final bool shiny;
  final SpriteGender? gender;

  @override
  State<PokedexDetailsPage> createState() => _PokedexDetailsPageState();
}

class _PokedexDetailsPageState extends State<PokedexDetailsPage> {
  static final Map<String, bool> _folds = {};

  late final Future<void> _ready = DexData.ensure(kPokedex);
  DexForm? _form;
  late bool _shiny = widget.shiny;
  SpriteGender? _gender;
  Future<Map<String, int>>? _saved;

  DexForm get form => _form!;

  void _resolve() {
    if (_form != null) return;
    _form = widget.form ??
        DexData.formFor(widget.pokemons!.current(widget.indexes!));
    _gender = widget.gender;
    _saved = savedCounts(form);
  }

  SpriteGender get _shownGender {
    if (!form.hasGenderSplit) return SpriteGender.both;
    return _gender == SpriteGender.female
        ? SpriteGender.female
        : SpriteGender.male;
  }

  Future<void> _addToList() async {
    final added = await showAddToListSheet(context,
        form: form, shiny: _shiny, gender: _shownGender);
    if (added == true && mounted) {
      setState(() => _saved = savedCounts(form));
    }
  }

  void _show(DexForm target) {
    if (target.id == form.id) return;
    setState(() {
      _form = target;
      _saved = savedCounts(target);
    });
  }

  void _open(DexForm target) {
    if (target.species == form.species) {
      _show(target);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PokedexDetailsPage.form(
            form: target, shiny: _shiny, gender: _gender),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kDexNavy,
      appBar: AppBar(
        backgroundColor: kDexNavy,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kDexCream,
        elevation: 0,
        actions: [
          FutureBuilder<void>(
            future: _ready,
            builder: (context, snapshot) =>
                snapshot.connectionState == ConnectionState.done
                    ? _AddButton(onTap: _addToList)
                    : const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: _CornerBalls())),
          _content(),
        ],
      ),
    );
  }

  Widget _content() {
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
              child: CircularProgressIndicator(color: kDexMint));
        }
        _resolve();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(),
                  const SizedBox(height: 22),
                  _facts(),
                  ..._sections(),
                  const SizedBox(height: 12),
                  _pager(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _hero() {
    final halo = SizedBox(
      width: 280,
      height: 280,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            left: -11,
            top: -11,
            right: -11,
            bottom: -11,
            child: TypeBall(form: form, size: 302),
          ),
          dexSprite(form.sprite(shiny: _shiny, gender: _shownGender), 240),
        ],
      ),
    );
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 640;
      final info = _info(wide);
      if (wide) {
        return Row(
          children: [halo, const SizedBox(width: 28), Expanded(child: info)],
        );
      }
      return Column(children: [halo, const SizedBox(height: 12), info]);
    });
  }

  Widget _info(bool wide) {
    final align = wide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final rowAlign = wide ? MainAxisAlignment.start : MainAxisAlignment.center;
    return Column(
      crossAxisAlignment: align,
      children: [
        Text('#${form.numberLabel}',
            style: const TextStyle(
                color: kDexMint,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3)),
        Text(
          form.label,
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: TextStyle(
            fontFamily: 'SigmarOne',
            color: kDexCream,
            fontSize: wide ? 48 : 36,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 6),
        Text(form.pokemon.species,
            style:
                const TextStyle(color: kDexMuted, fontStyle: FontStyle.italic)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: rowAlign,
          children: [
            for (final type in [form.type1, form.type2])
              if (type != null) ...[
                typeIcon(type, 22),
                const SizedBox(width: 6),
                Text(typeName(type),
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(width: 14),
              ],
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: rowAlign,
          children: [
            if (form.hasGenderSplit) ...[
              _GenderSwitch(
                female: _shownGender == SpriteGender.female,
                onTap: () => setState(() => _gender =
                    _shownGender == SpriteGender.female
                        ? SpriteGender.male
                        : SpriteGender.female),
              ),
              const SizedBox(width: 10),
            ],
            if (form.hasShiny)
              _ShinyToggle(
                on: _shiny,
                onTap: () => setState(() => _shiny = !_shiny),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: wide ? WrapAlignment.start : WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            FutureBuilder<Map<String, int>>(
              future: _saved,
              builder: (context, snapshot) {
                final counts = snapshot.data ?? {};
                final bits = [
                  for (final entry in kDexListLabels.entries)
                    if ((counts[entry.key] ?? 0) > 0)
                      '${counts[entry.key]} in ${entry.value.toLowerCase()}',
                ];
                if (bits.isEmpty) return const SizedBox.shrink();
                return Text(bits.join(' · '),
                    style: const TextStyle(
                        color: kDexMint,
                        fontSize: 14,
                        fontWeight: FontWeight.w800));
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _facts() {
    final p = form.pokemon;
    final groups = p.breeding.groups.isEmpty
        ? ['Undiscovered']
        : p.breeding.groups.map((g) => '$g').toList();
    Widget stat(Widget value, String label) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            value,
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: kDexMuted, fontSize: 13)),
          ],
        );
    Text big(String text) => Text(text,
        style:
            const TextStyle(color: Colors.white, fontSize: 22, height: 1.15));
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 28,
        runSpacing: 20,
        children: [
          stat(big(p.height), 'Height'),
          stat(big(p.weight), 'Weight'),
          stat(big(p.breeding.cycles.isEmpty ? '?' : p.breeding.cycles),
              'Egg cycles'),
          stat(
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                color: Colors.white.withValues(alpha: 0.06),
                child: IntrinsicHeight(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < groups.length; i++) ...[
                        if (i > 0)
                          const VerticalDivider(
                              width: 1, thickness: 1, color: Color(0x66FFFADE)),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          child: Text(groups[i],
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            'Egg group',
          ),
          stat(_genderGraph(), 'Gender Dist.'),
        ],
      ),
    );
  }

  Widget _genderGraph() {
    final ratio = form.pokemon.genderRatio;
    final male = double.tryParse(ratio.male) ?? 0;
    final female = double.tryParse(ratio.female) ?? 0;
    final none = double.tryParse(ratio.genderless) ?? 0;
    final genderless = none == 100 || (male == 0 && female == 0);
    return SizedBox(
      width: 148,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: genderless
                  ? Container(color: const Color(0xFF8B978F))
                  : Row(children: [
                      if (male > 0)
                        Expanded(
                            flex: (male * 10).round(),
                            child: Container(color: const Color(0xFF3B82F6))),
                      if (female > 0)
                        Expanded(
                            flex: (female * 10).round(),
                            child: Container(color: const Color(0xFFE23B4A))),
                    ]),
            ),
          ),
          const SizedBox(height: 6),
          genderless
              ? const Text('None',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(male > 0 ? '${ratio.male}%' : '',
                            style: const TextStyle(
                                color: Color(0xFF7EB6FF),
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(female > 0 ? '${ratio.female}%' : '',
                            style: const TextStyle(
                                color: Color(0xFFFF5C6A),
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  List<Widget> _sections() {
    final versions = form.species.forms.where((f) => !f.isGimmick).toList();
    final extras = versions.length > 1 ? versions : <DexForm>[];
    final p = form.pokemon;
    final abilities = [
      for (final a in p.abilities)
        if ('$a'.isNotEmpty) '$a',
    ];
    final hidden = p.hiddenAbility ?? '';
    final matchups = _matchupRows();
    return [
      if (extras.isNotEmpty)
        _Fold(
          title: 'Alternative Versions',
          open: _folds['versions'] ?? false,
          onToggle: (v) => setState(() => _folds['versions'] = v),
          child: _Panel(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 232),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 14,
                  children: [
                    for (final f in extras) _versionTile(f),
                  ],
                ),
              ),
            ),
          ),
        ),
      if (EvolutionLine.hasLine(form))
        _Fold(
          title: 'Evolution Line',
          open: _folds['evolution'] ?? false,
          onToggle: (v) => setState(() => _folds['evolution'] = v),
          child: _Panel(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: EvolutionLine(
              active: form,
              shiny: _shiny,
              gender: _shownGender,
              onOpen: _show,
            ),
          ),
        ),
      if (abilities.isNotEmpty || hidden.isNotEmpty)
        _Fold(
          title: 'Abilities',
          open: _folds['abilities'] ?? false,
          onToggle: (v) => setState(() => _folds['abilities'] = v),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in abilities) _abilityRow(a, false),
              if (hidden.isNotEmpty) _abilityRow(hidden, true),
            ],
          ),
        ),
      if (matchups.isNotEmpty)
        _Fold(
          title: 'Matchups',
          open: _folds['matchups'] ?? false,
          onToggle: (v) => setState(() => _folds['matchups'] = v),
          child: _Panel(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: matchups,
            ),
          ),
        ),
      if (p.games.isNotEmpty)
        _Fold(
          title: 'Available In',
          open: _folds['games'] ?? false,
          onToggle: (v) => setState(() => _folds['games'] = v),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final reserveNote = p.games
                  .any((g) => g.notes.isNotEmpty || g.shinyLocked == 'LOCKED');
              final columns = constraints.maxWidth < 460
                  ? 1
                  : constraints.maxWidth < 680
                      ? 2
                      : constraints.maxWidth < 900
                          ? 3
                          : 4;
              const gap = 8.0;
              final tileWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final g in p.games)
                    SizedBox(
                      width: tileWidth,
                      child: _gameTile(g,
                          single: columns == 1, reserveNote: reserveNote),
                    ),
                ],
              );
            },
          ),
        ),
    ];
  }

  Widget _versionTile(DexForm f) {
    final current = f.id == form.id;
    return Tooltip(
      message: f.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(f),
        child: SizedBox(
          width: 84,
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: current ? kDexMint : const Color(0x24FFFADE),
                    width: current ? 2 : 1,
                  ),
                ),
                child: dexSprite(f.sprite(shiny: _shiny), 64),
              ),
              const SizedBox(height: 4),
              Text(f.short,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: current ? kDexCream : kDexMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _abilityRow(String ability, bool hidden) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text.rich(TextSpan(
        text: ability,
        style: TextStyle(
            color: hidden ? kDexWarn : Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800),
        children: [
          if (hidden)
            const TextSpan(
                text: ' (Hidden)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      )),
    );
  }

  List<Widget> _matchupRows() {
    final w = form.pokemon.weakness;
    final map = <String, double>{};
    void fill(List<dynamic> list, double mult) {
      for (final t in list) {
        map['$t'.toLowerCase()] = mult;
      }
    }

    fill(w.quarter, 0.25);
    fill(w.half, 0.5);
    fill(w.none, 0);
    fill(w.double, 2);
    fill(w.quadruple, 4);
    final buckets = {4.0: '×4', 2.0: '×2', 0.5: '×½', 0.25: '×¼', 0.0: '×0'};
    return [
      for (final mult in buckets.keys)
        if (kTypeOrder.any((t) => (map[t.name] ?? 1) == mult))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(buckets[mult]!,
                      style: const TextStyle(
                          color: kDexMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                ),
                for (final t in kTypeOrder)
                  if ((map[t.name] ?? 1) == mult)
                    Tooltip(message: typeName(t), child: typeIcon(t, 28)),
              ],
            ),
          ),
    ];
  }

  Widget _gameTile(Game game,
      {required bool single, required bool reserveNote}) {
    final note = game.notes.isNotEmpty
        ? game.notes
        : game.shinyLocked == 'LOCKED'
            ? 'Shiny locked'
            : '';
    final name = game.name.replaceFirst(RegExp(r'^Pokemon '), '');
    final dex = game.dex.isEmpty ? 'Dex' : game.dex;
    final number = game.number.isEmpty ? '' : '#${game.number}';
    const nameStyle = TextStyle(
        color: Colors.white,
        fontSize: 13,
        height: 1.15,
        fontWeight: FontWeight.w800);
    const dexStyle = TextStyle(
        color: kDexMuted,
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w700);
    const noteStyle = TextStyle(
        color: kDexWarn,
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w700);
    const numberStyle = TextStyle(
        color: kDexMint,
        fontSize: 12,
        height: 1.15,
        fontWeight: FontWeight.w800);

    Widget line(double height, Widget child) => SizedBox(
          height: height,
          child: Align(alignment: Alignment.centerLeft, child: child),
        );

    final title = Text(name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: nameStyle,
        strutStyle: const StrutStyle(
            fontSize: 13, height: 1.15, forceStrutHeight: true));
    final dexText = Text(dex,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: dexStyle,
        strutStyle: const StrutStyle(
            fontSize: 11, height: 1.2, forceStrutHeight: true));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          dexNetworkImage('$kImageLocalPrefix${Game.gameIcon(game.name)}',
              single ? 32 : 26),
          const SizedBox(width: 8),
          Expanded(
            child: single
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      line(13 * 1.15, title),
                      const SizedBox(height: 2),
                      line(
                        11 * 1.2,
                        Text.rich(
                          TextSpan(
                            text: dex,
                            style: dexStyle,
                            children: [
                              if (note.isNotEmpty)
                                TextSpan(text: ' · $note', style: noteStyle),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          strutStyle: const StrutStyle(
                              fontSize: 11,
                              height: 1.2,
                              forceStrutHeight: true),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      line(13 * 1.15, title),
                      const SizedBox(height: 2),
                      line(
                        11 * 1.2,
                        Row(
                          children: [
                            if (number.isNotEmpty) ...[
                              Text(number,
                                  style: numberStyle.copyWith(fontSize: 11)),
                              const Text(' · ', style: dexStyle),
                            ],
                            Flexible(child: dexText),
                          ],
                        ),
                      ),
                      if (reserveNote)
                        line(
                          11 * 1.2,
                          Text(note,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: noteStyle,
                              strutStyle: const StrutStyle(
                                  fontSize: 11,
                                  height: 1.2,
                                  forceStrutHeight: true)),
                        ),
                    ],
                  ),
          ),
          if (single && number.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(number, style: numberStyle),
          ],
        ],
      ),
    );
  }

  Widget _pager() {
    final prev = DexData.byNumber[form.speciesNumber - 1];
    final next = DexData.byNumber[form.speciesNumber + 1];
    Widget link(DexSpecies species, bool isNext) {
      final copy = Column(
        crossAxisAlignment:
            isNext ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(isNext ? 'Next' : 'Previous',
              style: const TextStyle(color: kDexMuted, fontSize: 12)),
          Text(species.name,
              style: const TextStyle(
                  color: kDexCream, fontSize: 15, fontWeight: FontWeight.w800)),
        ],
      );
      final sprite = dexSprite(species.base.sprite(), 44);
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(species.base),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: isNext
                ? [copy, const SizedBox(width: 8), sprite]
                : [sprite, const SizedBox(width: 8), copy],
          ),
        ),
      );
    }

    return Row(
      children: [
        if (prev != null) link(prev, false),
        const Spacer(),
        if (next != null) link(next, true),
      ],
    );
  }
}

/// The corner half-balls of `BaseBackground`, without its centre ball,
/// which the detail hero already draws tinted by type.
class _CornerBalls extends StatelessWidget {
  const _CornerBalls();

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

class _Panel extends StatelessWidget {
  const _Panel({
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

class _Fold extends StatelessWidget {
  const _Fold({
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

class _GenderSwitch extends StatelessWidget {
  const _GenderSwitch({required this.female, required this.onTap});

  final bool female;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 240);
    const curve = Cubic(0.22, 0.8, 0.28, 1);
    return Semantics(
      toggled: female,
      label: female ? 'Female artwork' : 'Male artwork',
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            width: 78,
            height: 40,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: kDexConfirmInk,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x47FFFADE)),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: duration,
                  curve: curve,
                  alignment:
                      female ? Alignment.centerRight : Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: duration,
                    width: 34,
                    decoration: BoxDecoration(
                      color: female
                          ? const Color(0xFFE23B4A)
                          : const Color(0xFF3B82F6),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: Text('♂',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: female
                                    ? const Color(0x6BFFFADE)
                                    : Colors.white)),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text('♀',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: female
                                    ? Colors.white
                                    : const Color(0x6BFFFADE))),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShinyToggle extends StatelessWidget {
  const _ShinyToggle({required this.on, required this.onTap});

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

class _AddButton extends StatefulWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton> {
  bool _pressed = false;
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 80),
          opacity: _pressed ? 0.6 : (_hover ? 0.85 : 1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                      color: kDexCream, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: const Text('+',
                      style: TextStyle(
                          color: kDexShadow,
                          fontSize: 18,
                          height: 1,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                const Text('Add to a list',
                    style: TextStyle(
                        color: kDexCream, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
