import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:oaks_legacy/components/catch_card.dart';
import 'package:oaks_legacy/components/dex_picker.dart';
import 'package:oaks_legacy/components/dex_ui.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/pokedex_details_screen.dart';
import 'package:oaks_legacy/tracker/tracker_list_screen.dart'
    show trackerAccent;

/// Details of a caught Pokémon in a tracker (or collection).
///
/// Every field is always editable and saved as soon as it changes, through
/// [onStateChange]. Ribbons and Marks have reserved sections for later.
class TrackerDetailsPage extends StatefulWidget {
  const TrackerDetailsPage({
    super.key,
    required this.pokemons,
    required this.indexes,
    required this.onStateChange,
    this.trackerInfo,
  });

  final List<Item> pokemons;
  final List<int> indexes;

  /// `[game, dex, type]` of the tracker; null when opened from a collection.
  final List<String>? trackerInfo;
  final Function()? onStateChange;

  @override
  State<TrackerDetailsPage> createState() => _TrackerDetailsPageState();
}

class _TrackerDetailsPageState extends State<TrackerDetailsPage> {
  static final Map<String, bool> _folds = {};

  late final Future<void> _ready = DexData.ensure(kPokedex);
  late List<int> _indexes = [...widget.indexes];
  final ScrollController _scroll = ScrollController();

  Item get _item => widget.pokemons.current(_indexes);

  Color get _accent => widget.trackerInfo == null
      ? kDexMint
      : trackerAccent(widget.trackerInfo!.first);

  String get _trackerType => widget.trackerInfo?.last ?? '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  DexForm? get _form {
    final entry = DexData.byNumber[int.tryParse(_item.natDexNumber) ?? -1];
    if (entry == null) return null;
    return entry.forms
            .firstWhereOrNull((f) => _item.ref.startsWith('${f.pokemon.ref}_')) ??
        entry.base;
  }

  List<DetailsLock> get _locks {
    final item = _item;
    return [
      if (item.gender == PokemonGender.genderless ||
          item.gender == PokemonGender.femaleOnly ||
          item.gender == PokemonGender.maleOnly)
        DetailsLock.gender,
      if (item.hasGenderDiff() && _trackerType.contains('Living'))
        DetailsLock.gender,
      if (_trackerType.contains('Shiny')) DetailsLock.attributesShiny,
    ];
  }

  bool _locked(DetailsLock lock) => _locks.contains(lock);

  /// Applies [change] and saves straight away.
  void _update(VoidCallback change) {
    setState(change);
    widget.onStateChange?.call();
  }

  /// Keeps the sprite in step with shiny/gender, when the art exists.
  void _refreshSprite() {
    try {
      _item.displayImage = _item.updateDisplayImage();
    } catch (_) {}
  }

  DateTime? get _catchDate => DateTime.tryParse(_item.catchDate);

  /// Caught leaf entries of the list, in order, for previous/next.
  List<List<int>> _caughtPaths() {
    final paths = <List<int>>[];
    void walk(List<Item> list, List<int> prefix) {
      for (var i = 0; i < list.length; i++) {
        final path = [...prefix, i];
        final entry = list[i];
        if (entry.forms.isEmpty) {
          if (entry.captured) paths.add(path);
        } else {
          walk(entry.forms, path);
        }
      }
    }

    walk(widget.pokemons, []);
    return paths;
  }

  void _goTo(List<int> path) {
    setState(() => _indexes = path);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  // -------------------------------------------------------------- layout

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
            builder: (context, snapshot) {
              final form = snapshot.connectionState == ConnectionState.done
                  ? _form
                  : null;
              if (form == null) return const SizedBox.shrink();
              return TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PokedexDetailsPage.form(
                      form: form,
                      shiny: _item.attributes
                          .contains(PokemonAttributes.isShiny),
                    ),
                  ),
                ),
                style: TextButton.styleFrom(foregroundColor: kDexCream),
                icon: const Icon(Icons.menu_book_outlined, size: 20),
                label: const Text('Pokédex',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: ColoredBox(
            color: _accent,
            child: const SizedBox(height: 3, width: double.infinity),
          ),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: DexCornerBalls())),
          FutureBuilder<void>(
            future: _ready,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Center(child: CircularProgressIndicator(color: _accent));
              }
              return _content(_form);
            },
          ),
        ],
      ),
    );
  }

  Widget _content(DexForm? form) {
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _hero(form),
              const SizedBox(height: 12),
              DexFold(
                title: 'Catch Data',
                open: _folds['catch'] ?? true,
                onToggle: (v) => setState(() => _folds['catch'] = v),
                child: _catchData(form),
              ),
              DexFold(
                title: 'Attributes',
                open: _folds['attributes'] ?? true,
                onToggle: (v) => setState(() => _folds['attributes'] = v),
                child: _attributes(),
              ),
              DexFold(
                title: 'Ribbons & Marks',
                open: _folds['extras'] ?? true,
                onToggle: (v) => setState(() => _folds['extras'] = v),
                child: _comingSoon(),
              ),
              if (widget.trackerInfo != null) ...[
                const SizedBox(height: 12),
                _pager(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- hero

  Widget _hero(DexForm? form) {
    final item = _item;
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
            child: TypeBall.types(
                type1: item.type1, type2: item.type2, size: 302),
          ),
          Hero(
            tag: item.ref,
            child: dexSprite(
                '${kImageLocalPrefix}mons/${item.displayImage}', 240),
          ),
        ],
      ),
    );
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 640;
      final info = _info(form, wide);
      if (wide) {
        return Row(
          children: [halo, const SizedBox(width: 28), Expanded(child: info)],
        );
      }
      return Column(children: [halo, const SizedBox(height: 12), info]);
    });
  }

  Widget _info(DexForm? form, bool wide) {
    final item = _item;
    final align = wide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final rowAlign = wide ? MainAxisAlignment.start : MainAxisAlignment.center;
    final number = item.number.isNotEmpty ? item.number : item.natDexNumber;
    final dex = widget.trackerInfo != null ? widget.trackerInfo![1] : '';
    final badges = [
      if (item.attributes.contains(PokemonAttributes.isShiny))
        _badge(Icons.auto_awesome, 'Shiny', kDexWarn),
      if (item.attributes.contains(PokemonAttributes.isAlpha))
        _badge(Icons.bolt, 'Alpha', const Color(0xFFFF7A7A)),
      if (item.attributes.contains(PokemonAttributes.hasCostume))
        _badge(Icons.checkroom, 'Costume', kDexMint),
    ];
    return Column(
      crossAxisAlignment: align,
      children: [
        Text.rich(
          TextSpan(
            text: '#$number',
            style: TextStyle(
                color: _accent,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3),
            children: [
              if (dex.isNotEmpty)
                TextSpan(
                  text: '  ·  $dex',
                  style: const TextStyle(
                      color: kDexMuted,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0),
                ),
            ],
          ),
          textAlign: wide ? TextAlign.start : TextAlign.center,
        ),
        Text(
          item.displayName,
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: TextStyle(
            fontFamily: 'SigmarOne',
            color: kDexCream,
            fontSize: wide ? 48 : 36,
            height: 1.05,
          ),
        ),
        if (form != null && form.pokemon.species.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(form.pokemon.species,
              style: const TextStyle(
                  color: kDexMuted, fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: rowAlign,
          children: [
            for (final type in [item.type1, item.type2])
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
        if (badges.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            alignment: wide ? WrapAlignment.start : WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: badges,
          ),
        ],
      ],
    );
  }

  Widget _badge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- catch data

  Widget _catchData(DexForm? form) {
    final item = _item;
    final date = _catchDate;
    final core = [
      _field('Poké Ball', _ballFace(), _pickBall),
      _field(
        'Level',
        _text(item.level == kValueNotFound ? 'Not set' : 'Lv. ${item.level}',
            empty: item.level == kValueNotFound),
        _pickLevel,
      ),
      _field('Gender', _genderFace(),
          _locked(DetailsLock.gender) ? null : _pickGender),
      _field('Ability', _abilityFace(form), () => _pickAbility(form)),
      _field(
        'Method',
        _iconFace(dexMethodIcon(item.capturedMethod),
            item.capturedMethod.getMethodName(),
            empty: item.capturedMethod == CaptureMethod.unknown),
        _pickMethod,
      ),
      _field(
        'Caught on',
        _text(date == null ? 'Not set' : DateFormat('d MMM yyyy').format(date),
            empty: date == null),
        _pickDate,
      ),
    ];
    final origin = [
      _field(
        'Trainer (OT)',
        _text(item.trainerName.isEmpty ? 'Not set' : item.trainerName,
            empty: item.trainerName.isEmpty),
        _pickTrainer,
      ),
      _field('Original game', _gameFace(item.originalLocation),
          () => _pickGame(original: true)),
      _field('Current game', _gameFace(item.currentLocation),
          () => _pickGame(original: false)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _grid(core, (w) => w < 460 ? 2 : 3),
        const SizedBox(height: 8),
        _grid(origin, (w) => w < 640 ? 1 : 3),
      ],
    );
  }

  Widget _grid(List<Widget> tiles, int Function(double width) columnsFor) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final columns = columnsFor(box.maxWidth);
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: width, child: t)],
      );
    });
  }

  /// One editable value. A null [onTap] shows it locked.
  Widget _field(String label, Widget face, VoidCallback? onTap) {
    final locked = onTap == null;
    return Material(
      color: Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: _accent.withValues(alpha: 0.24),
        highlightColor: _accent.withValues(alpha: 0.12),
        hoverColor: _accent.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: kDexMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                  if (locked)
                    const Tooltip(
                      message: 'Set by this tracker',
                      child: Icon(Icons.lock_outline,
                          size: 14, color: kDexMuted),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 32,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Opacity(opacity: locked ? 0.7 : 1, child: face),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _text(String text, {bool empty = false, Color? color}) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: empty ? const Color(0x73FFFADE) : (color ?? Colors.white),
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _iconFace(String image, String text, {bool empty = false}) {
    return Row(
      children: [
        dexPickerIcon(image, 26),
        const SizedBox(width: 8),
        Flexible(child: _text(text, empty: empty)),
      ],
    );
  }

  Widget _ballFace() {
    final ball = _item.ball;
    if (ball == PokeballType.undefined) return _text('Not set', empty: true);
    return _iconFace(ball.getImagePath(), ball.getBallName());
  }

  static const _genderLabels = {
    PokemonGender.undefinied: 'Unknown',
    PokemonGender.male: 'Male',
    PokemonGender.female: 'Female',
    PokemonGender.maleOnly: 'Male',
    PokemonGender.femaleOnly: 'Female',
    PokemonGender.genderless: 'Genderless',
  };

  Widget _genderFace() {
    final gender = _item.gender;
    return Row(
      children: [
        gender.getIcon(),
        const SizedBox(width: 6),
        Flexible(
          child: _text(_genderLabels[gender]!,
              empty: gender == PokemonGender.undefinied),
        ),
      ],
    );
  }

  Widget _gameFace(String game) {
    if (game.isEmpty || game == 'Unknown') {
      return _text('Not set', empty: true);
    }
    return _iconFace('$kImageLocalPrefix${Game.gameIcon(game)}',
        game.replaceFirst(RegExp(r'^Pokemon '), ''));
  }

  Widget _abilityText(String ability, bool hidden) {
    return Text.rich(
      TextSpan(
        text: ability,
        style: TextStyle(
            color: hidden ? kDexWarn : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15),
        children: [
          if (hidden)
            const TextSpan(
                text: ' (Hidden)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  bool _isHidden(DexForm? form, String ability) {
    if (form == null) return false;
    return ability == form.pokemon.hiddenAbility &&
        !form.pokemon.abilities.contains(ability);
  }

  Widget _abilityFace(DexForm? form) {
    final ability = _item.ability;
    if (ability.isEmpty || ability == kValueNotFound) {
      return _text('Unknown', empty: true);
    }
    return _abilityText(ability, _isHidden(form, ability));
  }

  // -------------------------------------------------------------- pickers

  Future<void> _pickBall() async {
    final value = await showDexPicker<PokeballType>(
      context,
      title: 'Poké Ball',
      current: _item.ball,
      choices: [
        DexChoice(PokeballType.undefined, const Text('Not set')),
        for (final ball
            in PokeballType.values.where((b) => b != PokeballType.undefined))
          DexChoice(ball, Text(ball.getBallName()),
              image: ball.getImagePath()),
      ],
    );
    if (value != null) _update(() => _item.ball = value.value);
  }

  Future<void> _pickLevel() async {
    final value = await showDialog<String>(
      context: context,
      barrierColor: const Color(0xB8080810),
      builder: (_) => _LevelDialog(level: _item.level, accent: _accent),
    );
    if (value != null) _update(() => _item.level = value);
  }

  Future<void> _pickGender() async {
    final value = await showDexPicker<PokemonGender>(
      context,
      title: 'Gender',
      current: _item.gender,
      choices: [
        for (final gender in [
          PokemonGender.undefinied,
          PokemonGender.male,
          PokemonGender.female,
        ])
          DexChoice(
            gender,
            Row(children: [
              gender.getIcon(),
              const SizedBox(width: 10),
              Text(_genderLabels[gender]!),
            ]),
          ),
      ],
    );
    if (value != null) {
      _update(() {
        _item.gender = value.value;
        _refreshSprite();
      });
    }
  }

  Future<void> _pickAbility(DexForm? form) async {
    final abilities = <String>[];
    var hidden = '';
    if (form != null) {
      abilities.addAll([
        for (final a in form.pokemon.abilities)
          if ('$a'.isNotEmpty) '$a',
      ]);
      hidden = form.pokemon.hiddenAbility ?? '';
    } else {
      abilities.addAll([
        for (final a in _item.allAbilities())
          if ('$a'.isNotEmpty && a != kValueNotFound) '$a',
      ]);
    }
    final value = await showDexPicker<String>(
      context,
      title: 'Ability',
      current: _item.ability,
      choices: [
        DexChoice(kValueNotFound, const Text('Unknown')),
        for (final a in abilities) DexChoice(a, _abilityText(a, false)),
        if (hidden.isNotEmpty && !abilities.contains(hidden))
          DexChoice(hidden, _abilityText(hidden, true)),
      ],
    );
    if (value != null) _update(() => _item.ability = value.value);
  }

  Future<void> _pickMethod() async {
    final value = await showDexPicker<CaptureMethod>(
      context,
      title: 'Method',
      current: _item.capturedMethod,
      choices: [
        for (final method in CaptureMethod.values)
          DexChoice(method, Text(method.getMethodName()),
              image: dexMethodIcon(method)),
      ],
    );
    if (value != null) _update(() => _item.capturedMethod = value.value);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = _catchDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(1996),
      lastDate: now.add(const Duration(days: 1)),
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: ColorScheme.dark(
            primary: _accent,
            onPrimary: kDexNavy,
            surface: kDexSheet,
            onSurface: kDexCream,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      // Keep the original time of day so ordering by catch time still works.
      final keep = _catchDate ?? now;
      _update(() => _item.catchDate = DateTime(picked.year, picked.month,
              picked.day, keep.hour, keep.minute, keep.second)
          .toString());
    }
  }

  Future<void> _pickTrainer() async {
    final value = await showDexPicker<String>(
      context,
      title: 'Trainer',
      current: _item.trainerName,
      allowNew: true,
      choices: [
        DexChoice('', const Text('Not set')),
        for (final name in kPreferences.trainerNames)
          DexChoice(name, Text(name)),
      ],
    );
    if (value != null) _update(() => _item.trainerName = value.value);
  }

  Future<void> _pickGame({required bool original}) async {
    final value = await showDexPicker<String>(
      context,
      title: original ? 'Original game' : 'Current game',
      current: original ? _item.originalLocation : _item.currentLocation,
      choices: [
        for (final game in Dex.allGames())
          DexChoice(game, Text(game.replaceFirst(RegExp(r'^Pokemon '), '')),
              image: '$kImageLocalPrefix${Game.gameIcon(game)}'),
      ],
    );
    if (value == null) return;
    _update(() {
      if (original) {
        _item.originalLocation = value.value;
      } else {
        _item.currentLocation = value.value;
      }
    });
  }

  // ----------------------------------------------------------- attributes

  Widget _attributes() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final attribute in PokemonAttributes.values)
          _attribute(
            attribute,
            locked: attribute == PokemonAttributes.isShiny &&
                _locked(DetailsLock.attributesShiny),
          ),
      ],
    );
  }

  Widget _attribute(PokemonAttributes attribute, {required bool locked}) {
    final on = _item.attributes.contains(attribute);
    return Material(
      color: on
          ? _accent.withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.04),
      shape: StadiumBorder(
        side: BorderSide(
          color: on ? _accent : const Color(0x24FFFADE),
          width: on ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: locked
            ? null
            : () => _update(() {
                  // A new list: Item.copy shares it between ♂/♀ entries.
                  _item.attributes = on
                      ? _item.attributes.where((a) => a != attribute).toList()
                      : [..._item.attributes, attribute];
                  if (attribute == PokemonAttributes.isShiny) _refreshSprite();
                }),
        splashColor: _accent.withValues(alpha: 0.24),
        highlightColor: _accent.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                locked
                    ? Icons.lock_outline
                    : on
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                size: 18,
                color: on ? _accent : kDexMuted,
              ),
              const SizedBox(width: 8),
              Text(attribute.getAttributeName(),
                  style: TextStyle(
                      color: on ? kDexCream : kDexMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------- ribbons and marks

  Widget _comingSoon() {
    Widget slot(IconData icon, String title) {
      return DexPanel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(
          children: [
            Icon(icon, color: kDexMuted, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: kDexCream,
                          fontSize: 15,
                          fontWeight: FontWeight.w800)),
                  const Text('Coming soon',
                      style: TextStyle(color: kDexMuted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return _grid([
      slot(Icons.military_tech_outlined, 'Ribbons'),
      slot(Icons.verified_outlined, 'Marks'),
    ], (w) => w < 460 ? 1 : 2);
  }

  // ---------------------------------------------------------------- pager

  Widget _pager() {
    final paths = _caughtPaths();
    final at = paths.indexWhere(
        (path) => identical(widget.pokemons.current(path), _item));
    if (at == -1) return const SizedBox.shrink();
    final prev = at > 0 ? paths[at - 1] : null;
    final next = at < paths.length - 1 ? paths[at + 1] : null;

    Widget link(List<int> path, bool isNext) {
      final item = widget.pokemons.current(path);
      final copy = Flexible(
        child: Column(
          crossAxisAlignment:
              isNext ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(isNext ? 'Next' : 'Previous',
                style: const TextStyle(color: kDexMuted, fontSize: 12)),
            Text(item.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: kDexCream,
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );
      final sprite =
          dexSprite('${kImageLocalPrefix}mons/${item.displayImage}', 44);
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _goTo(path),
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

    // Each half pins its link to its own edge, so Next sits flush right
    // even when there is no Previous (and vice versa).
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: prev == null ? null : link(prev, false),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: next == null ? null : link(next, true),
          ),
        ),
      ],
    );
  }
}

/// Level 1–100 or unknown, with a slider and fine steppers.
class _LevelDialog extends StatefulWidget {
  const _LevelDialog({required this.level, required this.accent});

  final String level;
  final Color accent;

  @override
  State<_LevelDialog> createState() => _LevelDialogState();
}

class _LevelDialogState extends State<_LevelDialog> {
  late int _value = (int.tryParse(widget.level) ?? 50).clamp(1, 100);

  void _set(int value) => setState(() => _value = value.clamp(1, 100));

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    Widget step(IconData icon, int delta) => IconButton.filledTonal(
          onPressed: () => _set(_value + delta),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.06),
            foregroundColor: kDexCream,
            minimumSize: const Size(48, 48),
          ),
          icon: Icon(icon),
        );
    return Dialog(
      backgroundColor: kDexSheet,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Level',
                        style: TextStyle(
                            color: kDexCream,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: kDexCream),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  step(Icons.remove, -1),
                  SizedBox(
                    width: 120,
                    child: Text('$_value',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: kDexCream,
                            fontSize: 44,
                            fontWeight: FontWeight.w800)),
                  ),
                  step(Icons.add, 1),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: accent,
                  thumbColor: accent,
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
                  overlayColor: accent.withValues(alpha: 0.16),
                ),
                child: Slider(
                  value: _value.toDouble(),
                  min: 1,
                  max: 100,
                  divisions: 99,
                  onChanged: (v) => _set(v.round()),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, kValueNotFound),
                        style: TextButton.styleFrom(
                          foregroundColor: kDexMuted,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Unknown',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context, '$_value'),
                        style: FilledButton.styleFrom(
                          backgroundColor: kDexConfirm,
                          foregroundColor: kDexConfirmInk,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Done',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
