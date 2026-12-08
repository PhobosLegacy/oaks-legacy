import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oaks_legacy/components/catch_card.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/utils/items_manager.dart';

const Map<String, String> kDexListLabels = {
  kCollectionKey: 'Collection',
  kLookingFor: 'Looking for',
  kForTrade: 'For trade',
};

/// Items saved from the Pokédex for [form], counted per list.
Future<Map<String, int>> savedCounts(DexForm form) async {
  final counts = <String, int>{};
  for (final key in kDexListLabels.keys) {
    final List<Item> items = await retrieveItems(key);
    counts[key] = items
        .where((item) =>
            item.ref.startsWith('${form.pokemon.ref}_') &&
            item.name == form.pokemon.name &&
            item.formName == form.pokemon.formName)
        .length;
  }
  return counts;
}

Future<bool?> showAddToListSheet(
  BuildContext context, {
  required DexForm form,
  required bool shiny,
  required SpriteGender gender,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: const Color(0xB8080810),
    builder: (_) => AddToListSheet(form: form, shiny: shiny, gender: gender),
  );
}

class AddToListSheet extends StatefulWidget {
  const AddToListSheet({
    super.key,
    required this.form,
    required this.shiny,
    required this.gender,
  });

  final DexForm form;
  final bool shiny;
  final SpriteGender gender;

  @override
  State<AddToListSheet> createState() => _AddToListSheetState();
}

class _AddToListSheetState extends State<AddToListSheet> {
  final _nickname = TextEditingController();
  final _level = TextEditingController();
  String _destination = kCollectionKey;
  late PokemonGender _gender;
  PokeballType _ball = PokeballType.undefined;
  late bool _shiny = widget.shiny;
  bool _alpha = false;
  bool _costume = false;
  bool _more = false;
  String _ability = '';
  CaptureMethod _method = CaptureMethod.unknown;
  DateTime _catchDate = DateTime.now();
  String _originalGame = '';
  String _currentGame = '';
  String _trainer = '';
  bool _saving = false;

  Pokemon get _pokemon => widget.form.pokemon;
  bool get _genderless => _pokemon.genderRatio.genderless == '100';

  @override
  void initState() {
    super.initState();
    _gender = _genderless
        ? PokemonGender.genderless
        : widget.gender == SpriteGender.female
            ? PokemonGender.female
            : widget.gender == SpriteGender.male
                ? PokemonGender.male
                : PokemonGender.undefinied;
  }

  @override
  void dispose() {
    _nickname.dispose();
    _level.dispose();
    super.dispose();
  }

  SpriteGender get _spriteGender => _gender == PokemonGender.female
      ? SpriteGender.female
      : _gender == PokemonGender.male
          ? SpriteGender.male
          : SpriteGender.both;

  Future<void> _save() async {
    setState(() => _saving = true);
    final item = Item.fromDex(
      Pokemon.copy(_pokemon, false),
      Game(name: 'Unknown', dex: '', number: '', notes: '', shinyLocked: ''),
      _destination,
    );
    if (_gender != PokemonGender.undefinied ||
        item.gender == PokemonGender.undefinied) {
      item.gender = _gender;
    }
    final nickname = _nickname.text.trim();
    if (nickname.isNotEmpty) item.displayName = nickname;
    item.ball = _ball;
    item.level = _level.text.isEmpty ? kValueNotFound : _level.text;
    item.ability = _ability.isEmpty ? kValueNotFound : _ability;
    item.capturedMethod = _method;
    item.catchDate = _catchDate.toString();
    item.originalLocation = _originalGame.isEmpty ? 'Unknown' : _originalGame;
    item.currentLocation = _currentGame.isEmpty ? 'Unknown' : _currentGame;
    item.trainerName = _trainer;
    item.captured = _destination != kLookingFor;
    item.attributes = [
      if (_shiny) PokemonAttributes.isShiny,
      if (_alpha) PokemonAttributes.isAlpha,
      if (_costume) PokemonAttributes.hasCostume,
    ];
    try {
      item.displayImage = item.updateDisplayImage();
    } catch (_) {
      item.displayImage = item.image.first;
    }
    final List<Item> items = await retrieveItems(_destination);
    items.add(item);
    await saveItems(_destination, items);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context, true);
    messenger.showSnackBar(SnackBar(
      content: Text(
          '${widget.form.label} added to ${kDexListLabels[_destination]}.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: kDexSheet,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 440,
            maxHeight: size.height * 0.88 > 780 ? 780 : size.height * 0.88),
        child: Theme(
          data: Theme.of(context).copyWith(
            colorScheme:
                Theme.of(context).colorScheme.copyWith(primary: kDexMint),
            checkboxTheme: CheckboxThemeData(
              side: const BorderSide(color: kDexCream, width: 1.5),
              fillColor: WidgetStateProperty.resolveWith((states) =>
                  states.contains(WidgetState.selected)
                      ? kDexMint
                      : Colors.transparent),
              checkColor: const WidgetStatePropertyAll(kDexNavy),
            ),
            textSelectionTheme: const TextSelectionThemeData(
                cursorColor: kDexMint, selectionColor: Color(0x6687D6BC)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                const SizedBox(height: 10),
                _destinations(),
                const SizedBox(height: 10),
                _group([
                  _textField('Nickname', _nickname, 'Optional', maxLength: 24),
                  _genderField(),
                  _pickerField('Ball', _ballFace(), _pickBall,
                      empty: _ball == PokeballType.undefined),
                  _textField('Level', _level, '1–100',
                      digits: true, maxLength: 3),
                  _extras(),
                ]),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => setState(() => _more = !_more),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                    child: Row(
                      children: [
                        Icon(_more ? Icons.arrow_drop_down : Icons.arrow_right,
                            color: kDexMint),
                        const Text('More details',
                            style: TextStyle(
                                color: kDexMint, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
                if (_more)
                  _group([
                    _pickerField('Ability', _abilityFace(), _pickAbility,
                        empty: _ability.isEmpty),
                    _pickerField('Method', _methodFace(), _pickMethod,
                        empty: _method == CaptureMethod.unknown),
                    _pickerField('Catch date', _dateFace(), _pickDate),
                    _pickerField(
                        'Original game',
                        _gameFace(_originalGame),
                        () => _pickGame('Original game', _originalGame,
                            (v) => _originalGame = v),
                        empty: _originalGame.isEmpty),
                    _pickerField(
                        'Current game',
                        _gameFace(_currentGame),
                        () => _pickGame('Current game', _currentGame,
                            (v) => _currentGame = v),
                        empty: _currentGame.isEmpty),
                    _pickerField(
                        'Trainer',
                        Text(_trainer.isEmpty ? 'Not set' : _trainer,
                            style: _faceStyle(_trainer.isEmpty)),
                        _pickTrainer,
                        empty: _trainer.isEmpty),
                  ]),
                const SizedBox(height: 10),
                SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: kDexConfirm,
                      foregroundColor: kDexConfirmInk,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Save',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        dexSprite(widget.form.sprite(shiny: _shiny, gender: _spriteGender), 72),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.form.label,
                  style: const TextStyle(
                      color: kDexCream,
                      fontSize: 22,
                      fontWeight: FontWeight.w800)),
              Text('#${widget.form.numberLabel}',
                  style: const TextStyle(color: kDexMuted)),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, color: kDexCream),
        ),
      ],
    );
  }

  Widget _destinations() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final entry in kDexListLabels.entries)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                  color:
                      _destination == entry.key ? kDexCard : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _destination = entry.key),
                    child: SizedBox(
                      height: 40,
                      child: Center(
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            color: _destination == entry.key
                                ? kDexCream
                                : kDexMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> rows) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(top: BorderSide(color: Color(0x0FFFFFFF))),
              ),
              child: rows[i],
            ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Text(text,
            style: const TextStyle(
                color: kDexMuted, fontSize: 12, fontWeight: FontWeight.w800)),
      );

  Widget _textField(String label, TextEditingController controller, String hint,
      {bool digits = false, int? maxLength}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(label),
        TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          keyboardType: digits ? TextInputType.number : TextInputType.text,
          inputFormatters: [
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
            if (digits) FilteringTextInputFormatter.digitsOnly,
            if (digits)
              TextInputFormatter.withFunction((oldValue, newValue) {
                final value = int.tryParse(newValue.text);
                if (value != null && value > 100) {
                  return newValue.copyWith(
                      text: '100',
                      selection: const TextSelection.collapsed(offset: 3));
                }
                return newValue;
              }),
          ],
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0x73FFFADE)),
            contentPadding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          ),
        ),
      ],
    );
  }

  Widget _genderField() {
    const labels = {
      PokemonGender.undefinied: 'Unknown',
      PokemonGender.male: 'Male',
      PokemonGender.female: 'Female',
      PokemonGender.genderless: 'Genderless',
    };
    final options = _genderless ? [PokemonGender.genderless] : labels.keys;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Gender'),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<PokemonGender>(
              value: _gender,
              isExpanded: true,
              dropdownColor: kDexPanel,
              iconEnabledColor: kDexCream,
              iconDisabledColor: kDexMuted,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              onChanged: _genderless
                  ? null
                  : (value) => setState(() => _gender = value!),
              disabledHint: Text(labels[_gender]!,
                  style: const TextStyle(color: kDexMuted)),
              items: [
                for (final gender in options)
                  DropdownMenuItem(value: gender, child: Text(labels[gender]!)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _extras() {
    Widget check(String label, bool value, ValueChanged<bool> onChanged) {
      return Expanded(
        child: InkWell(
          onTap: () => setState(() => onChanged(!value)),
          child: Row(
            children: [
              Checkbox(
                value: value,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => setState(() => onChanged(v ?? false)),
              ),
              Flexible(
                child: Text(label,
                    style: const TextStyle(color: kDexCream, fontSize: 14)),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Extras'),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 14, 6),
          child: Row(
            children: [
              check('Shiny', _shiny, (v) => _shiny = v),
              check('Alpha', _alpha, (v) => _alpha = v),
              check('Costume', _costume, (v) => _costume = v),
            ],
          ),
        ),
      ],
    );
  }

  TextStyle _faceStyle(bool empty) => TextStyle(
        color: empty ? const Color(0x73FFFADE) : Colors.white,
        fontWeight: FontWeight.w800,
      );

  Widget _pickerField(String label, Widget face, VoidCallback onTap,
      {bool empty = false}) {
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(label),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 28),
              child: Align(alignment: Alignment.centerLeft, child: face),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconFace(String? image, String text,
      {bool empty = false, TextStyle? style}) {
    return Row(
      children: [
        if (image != null) ...[
          _pickerIcon(image, 28),
          const SizedBox(width: 10),
        ],
        Flexible(child: Text(text, style: style ?? _faceStyle(empty))),
      ],
    );
  }

  Widget _ballFace() => _ball == PokeballType.undefined
      ? Text('Not set', style: _faceStyle(true))
      : _iconFace(_ball.getImagePath(), _ball.getBallName());

  Widget _methodFace() =>
      _iconFace(_methodIcon(_method), _method.getMethodName(),
          empty: _method == CaptureMethod.unknown);

  Widget _dateFace() {
    final d = _catchDate;
    final text =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return Text(text, style: _faceStyle(false));
  }

  Widget _gameFace(String game) => game.isEmpty
      ? Text('Not set', style: _faceStyle(true))
      : _iconFace('$kImageLocalPrefix${Game.gameIcon(game)}',
          game.replaceFirst(RegExp(r'^Pokemon '), ''));

  Widget _abilityText(String ability, bool hidden, {double size = 15}) {
    return Text.rich(
      TextSpan(
        text: ability,
        style: TextStyle(
            color: hidden ? kDexWarn : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: size),
        children: [
          if (hidden)
            TextSpan(
                text: ' (Hidden)',
                style: TextStyle(
                    fontSize: size * 0.72, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  bool _isHidden(String ability) =>
      ability.isNotEmpty &&
      ability == _pokemon.hiddenAbility &&
      !_pokemon.abilities.contains(ability);

  Widget _abilityFace() => _ability.isEmpty
      ? Text('Unknown', style: _faceStyle(true))
      : _abilityText(_ability, _isHidden(_ability));

  Future<void> _pickBall() async {
    final value = await _openPicker<PokeballType>(
      title: 'Poké Ball',
      current: _ball,
      choices: [
        _Choice(PokeballType.undefined, const Text('Not set')),
        for (final ball
            in PokeballType.values.where((b) => b != PokeballType.undefined))
          _Choice(ball, Text(ball.getBallName()), image: ball.getImagePath()),
      ],
    );
    if (value != null) setState(() => _ball = value.value);
  }

  Future<void> _pickMethod() async {
    final value = await _openPicker<CaptureMethod>(
      title: 'Method',
      current: _method,
      choices: [
        for (final method in CaptureMethod.values)
          _Choice(method, Text(method.getMethodName()),
              image: _methodIcon(method)),
      ],
    );
    if (value != null) setState(() => _method = value.value);
  }

  Future<void> _pickAbility() async {
    final abilities = [
      for (final a in _pokemon.abilities)
        if ('$a'.isNotEmpty) '$a',
    ];
    final hidden = _pokemon.hiddenAbility ?? '';
    final value = await _openPicker<String>(
      title: 'Ability',
      current: _ability,
      choices: [
        _Choice('', const Text('Unknown')),
        for (final a in abilities) _Choice(a, _abilityText(a, false)),
        if (hidden.isNotEmpty) _Choice(hidden, _abilityText(hidden, true)),
      ],
    );
    if (value != null) setState(() => _ability = value.value);
  }

  Future<void> _pickGame(
      String title, String current, ValueChanged<String> assign) async {
    final value = await _openPicker<String>(
      title: title,
      current: current,
      choices: [
        _Choice('', const Text('Not set')),
        for (final game in Dex.allGames())
          _Choice(game, Text(game.replaceFirst(RegExp(r'^Pokemon '), '')),
              image: '$kImageLocalPrefix${Game.gameIcon(game)}'),
      ],
    );
    if (value != null) setState(() => assign(value.value));
  }

  Future<void> _pickTrainer() async {
    final value = await _openPicker<String>(
      title: 'Trainer',
      current: _trainer,
      allowNew: true,
      choices: [
        _Choice('', const Text('Not set')),
        for (final name in kPreferences.trainerNames) _Choice(name, Text(name)),
      ],
    );
    if (value != null) setState(() => _trainer = value.value);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _catchDate,
      firstDate: DateTime(1996),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _catchDate = picked);
  }

  Future<_Choice<T>?> _openPicker<T>({
    required String title,
    required T current,
    required List<_Choice<T>> choices,
    bool allowNew = false,
  }) {
    return showDialog<_Choice<T>>(
      context: context,
      barrierColor: const Color(0xB8080810),
      builder: (_) => _PickerDialog<T>(
        title: title,
        current: current,
        choices: choices,
        allowNew: allowNew,
      ),
    );
  }
}

String _methodIcon(CaptureMethod method) =>
    '$kImageLocalPrefix${method.getMethodIcon()}';

/// Bundled assets live under `images/`; everything else is a storage URL.
Widget _pickerIcon(String path, double size) {
  Widget fallback(_, __, ___) => SizedBox(width: size);
  return path.startsWith('images/')
      ? Image.asset(path, width: size, height: size, errorBuilder: fallback)
      : dexNetworkImage(path, size);
}

class _Choice<T> {
  final T value;
  final Widget label;
  final String? image;
  _Choice(this.value, this.label, {this.image});
}

class _PickerDialog<T> extends StatefulWidget {
  const _PickerDialog({
    required this.title,
    required this.current,
    required this.choices,
    required this.allowNew,
  });

  final String title;
  final T current;
  final List<_Choice<T>> choices;
  final bool allowNew;

  @override
  State<_PickerDialog<T>> createState() => _PickerDialogState<T>();
}

class _PickerDialogState<T> extends State<_PickerDialog<T>> {
  final _newName = TextEditingController();

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  void _addTrainer() {
    final name = _newName.text.trim();
    if (name.isEmpty) return;
    if (!kPreferences.trainerNames.contains(name)) {
      kPreferences.trainerNames.add(name);
      kPreferences.save();
    }
    Navigator.pop(context, _Choice<T>(name as T, Text(name)));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: kDexSheet,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: size.height * 0.8 > 640 ? 640 : size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title,
                        style: const TextStyle(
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
            ),
            if (widget.allowNew)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newName,
                        style: const TextStyle(color: Colors.white),
                        inputFormatters: [LengthLimitingTextInputFormatter(24)],
                        onSubmitted: (_) => _addTrainer(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'New trainer',
                          hintStyle: const TextStyle(color: Color(0x73FFFADE)),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.04),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0x2EFFFADE)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: kDexMint),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 42,
                      child: FilledButton(
                        onPressed: _addTrainer,
                        style: FilledButton.styleFrom(
                          backgroundColor: kDexCard,
                          foregroundColor: kDexCream,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                children: [
                  for (final choice in widget.choices)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Material(
                        color: choice.value == widget.current
                            ? const Color(0x2987D6BC)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(context, choice),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              child: Row(
                                children: [
                                  if (choice.image != null) ...[
                                    _pickerIcon(choice.image!, 36),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: DefaultTextStyle(
                                      style: const TextStyle(
                                          color: kDexCream,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15),
                                      child: choice.label,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
