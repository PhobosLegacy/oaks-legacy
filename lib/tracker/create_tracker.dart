import 'dart:convert';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:flutter/services.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/custom_tracker/custom_tracker_creation_screen.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/utils/functions.dart';
import 'package:oaks_legacy/utils/trackers_manager.dart';
import 'package:uuid/uuid.dart';

class CreateTrackerScreen extends StatefulWidget {
  const CreateTrackerScreen({
    super.key,
    required this.onTrackerCreation,
    this.onClosed,
  });

  /// [closeForm] is false when the create sheet is already gone.
  final void Function(Tracker tracker, {required bool closeForm})
      onTrackerCreation;

  /// Called after the custom-tracker screen closes, so the list can refresh.
  final VoidCallback? onClosed;

  @override
  State<CreateTrackerScreen> createState() => _CreateTrackerScreenState();
}

class _CreateTrackerScreenState extends State<CreateTrackerScreen> {
  String _game = '';
  String _dex = '';
  String _type = '';
  List<String> _dexes = [];
  List<String> _types = [];

  bool get _ready => _game.isNotEmpty && _dex.isNotEmpty && _type.isNotEmpty;

  void _pickGame(String value) {
    setState(() {
      _game = value;
      _dexes = Dex.availableDex(value);
      _dex = '';
      _type = '';
      _types = [];
    });
  }

  void _pickDex(String value) {
    setState(() {
      _dex = value;
      _types = Dex.availableTrackerType(value);
      _type = '';
    });
  }

  Future<void> _start() async {
    final suggested = '$_game-$_dex-$_type'
        .replaceAll('Pokemon ', '')
        .replaceAll(' ', '');
    final name = await showDialog<String>(
      context: context,
      barrierColor: const Color(0x9E080812),
      builder: (_) => TrackerNameDialog(initial: suggested),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final navigator = Navigator.of(context);
    final toast = DexToast.of(context);
    final notify = widget.onTrackerCreation;
    final game = _game;
    final dex = _dex;
    final type = _type;
    navigator.pop();
    navigator.push(dexBallLoadingRoute(label: 'Creating tracker'));
    await WidgetsBinding.instance.endOfFrame;
    try {
      final tracker = await createTracker(name, game, dex, type);
      navigator.pop();
      notify(tracker, closeForm: false);
    } catch (error) {
      navigator.pop();
      toast.show(error.toString(), kind: DexToastKind.error);
    }
  }

  void _makeYourOwn() {
    final navigator = Navigator.of(context);
    final notify = widget.onTrackerCreation;
    navigator.pop();
    navigator
        .push(MaterialPageRoute(
          builder: (_) => CustomTrackerScreen(
            tracker: Tracker.custom(),
            // Once saved, leave the builder and open the new tracker.
            onTrackerCreation: (tracker) {
              navigator.pop();
              notify(tracker, closeForm: false);
            },
          ),
        ))
        .then((_) => widget.onClosed?.call());
  }

  Future<void> _import() async {
    final data = await importFile();
    if (data.isEmpty) return;
    final tracker = Tracker.fromJson(json.decode(data));
    tracker.ref = kTrackerPrefix + const Uuid().v4().toString();
    await saveTracker(tracker);
    widget.onTrackerCreation(tracker, closeForm: true);
  }

  @override
  Widget build(BuildContext context) {
    final games = Dex.availableGames();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Create a tracker',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'SigmarOne',
              color: kDexCream,
              fontSize: 26,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 18),
          _Menu(
            hint: 'Select a game',
            value: _game,
            search: true,
            items: [
              for (final game in games)
                DropdownMenuItem(
                  value: game,
                  child: _GameLabel(game: game),
                ),
            ],
            onChanged: _pickGame,
          ),
          const SizedBox(height: 10),
          _Menu(
            hint: 'Select a dex',
            value: _dex,
            items: [
              for (final dex in _dexes)
                DropdownMenuItem(value: dex, child: Text(dex)),
            ],
            onChanged: _dexes.isEmpty ? null : _pickDex,
          ),
          const SizedBox(height: 10),
          _Menu(
            hint: 'Select a tracker',
            value: _type,
            items: [
              for (final type in _types)
                DropdownMenuItem(value: type, child: Text(type)),
            ],
            onChanged: _types.isEmpty ? null : (value) => setState(() => _type = value),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _ready ? kDexConfirm : Colors.white.withValues(alpha: 0.06),
              foregroundColor: _ready ? kDexConfirmInk : kDexMuted,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.06),
              disabledForegroundColor: kDexMuted,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _ready ? _start : null,
            child: const Text(
              'Start tracking',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          if (kFlags.displayImport) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _import,
              style: TextButton.styleFrom(foregroundColor: kDexCream),
              child: const Text(
                'Import one',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 6),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: kDexCream,
              side: const BorderSide(color: Color(0x47FFFADE)),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _makeYourOwn,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                  child: Image(
                    image: AssetImage('images/custom_tracker.png'),
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                  ),
                ),
                SizedBox(width: 10),
                Text(
                  'Make your own',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GameLabel extends StatelessWidget {
  const _GameLabel({required this.game});

  final String game;

  @override
  Widget build(BuildContext context) {
    final icon = Game.gameIcon(game);
    final path = icon is String && icon.contains('.') ? icon : null;
    return Row(
      children: [
        if (path != null) ...[
          Image.network(
            '$kImageLocalPrefix$path',
            width: 28,
            height: 28,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox(width: 28, height: 28),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            game,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: kDexCream,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _Menu extends StatefulWidget {
  const _Menu({
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    this.search = false,
  });

  final String hint;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String>? onChanged;
  final bool search;

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    return DropdownButtonHideUnderline(
      child: DropdownButton2<String>(
        isExpanded: true,
        value: widget.value.isEmpty ? null : widget.value,
        hint: Text(
          widget.hint,
          style: TextStyle(
            color: enabled ? kDexCream : kDexMuted,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        items: widget.items,
        onChanged: widget.onChanged == null
            ? null
            : (value) {
                if (value != null) widget.onChanged!(value);
              },
        style: const TextStyle(
          color: kDexCream,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        buttonStyleData: ButtonStyleData(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled ? const Color(0x47FFFADE) : const Color(0x24FFFADE),
            ),
          ),
        ),
        iconStyleData: IconStyleData(
          iconEnabledColor: enabled ? kDexCream : kDexMuted,
          iconDisabledColor: kDexMuted,
          iconSize: 22,
        ),
        dropdownStyleData: DropdownStyleData(
          maxHeight: 320,
          decoration: BoxDecoration(
            color: kDexPanel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x24FFFADE)),
          ),
          scrollbarTheme: ScrollbarThemeData(
            thumbColor: const WidgetStatePropertyAll(kDexMint),
            radius: const Radius.circular(8),
            thickness: WidgetStateProperty.all(4),
          ),
        ),
        menuItemStyleData: const MenuItemStyleData(
          height: 48,
          overlayColor: WidgetStatePropertyAll(Color(0x1F87D6BC)),
        ),
        dropdownSearchData: widget.search
            ? DropdownSearchData(
                searchController: _search,
                searchInnerWidgetHeight: 52,
                searchInnerWidget: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                  child: TextField(
                    controller: _search,
                    style: const TextStyle(color: kDexCream, fontSize: 15),
                    cursorColor: kDexMint,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search',
                      hintStyle: const TextStyle(color: kDexMuted),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0x47FFFADE)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: kDexMint, width: 2),
                      ),
                    ),
                  ),
                ),
                searchMatchFn: (item, search) => item.value
                    .toString()
                    .toLowerCase()
                    .contains(search.toLowerCase()),
              )
            : null,
        onMenuStateChange: (open) {
          if (!open) _search.clear();
        },
      ),
    );
  }
}

/// Asks for a tracker name; resolves to the trimmed name, or null.
class TrackerNameDialog extends StatefulWidget {
  const TrackerNameDialog({super.key, required this.initial});

  final String initial;

  @override
  State<TrackerNameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<TrackerNameDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.initial);

  @override
  void initState() {
    super.initState();
    _name.selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _close(bool save) {
    final text = _name.text.trim();
    Navigator.pop(context, save && text.isNotEmpty ? text : null);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Material(
          color: kDexPanel,
          elevation: 16,
          shadowColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0x24FFFADE)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Tracker name',
                  style: TextStyle(
                    fontFamily: 'SigmarOne',
                    color: kDexCream,
                    fontSize: 24,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  autofocus: true,
                  cursorColor: kDexMint,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _close(true),
                  inputFormatters: [LengthLimitingTextInputFormatter(50)],
                  style: const TextStyle(color: kDexCream, fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Name',
                    hintStyle: const TextStyle(color: kDexMuted),
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.28),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0x47FFFADE)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kDexMint, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => _close(false),
                      style: TextButton.styleFrom(foregroundColor: kDexCream),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: kDexConfirm,
                        foregroundColor: kDexConfirmInk,
                      ),
                      onPressed: () => _close(true),
                      child: const Text(
                        'Start',
                        style: TextStyle(fontWeight: FontWeight.w800),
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
