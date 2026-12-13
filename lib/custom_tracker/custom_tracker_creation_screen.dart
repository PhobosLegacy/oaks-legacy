import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_filters.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/components/pkm_scrollbar.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/custom_tracker/custom_tracker_tile.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/pokedex_list_screen.dart';
import 'package:oaks_legacy/tracker/create_tracker.dart'
    show TrackerNameDialog;
import 'package:oaks_legacy/utils/trackers_manager.dart';

/// Builds a custom tracker: pick any Pokémon or forms from the Pokédex,
/// give each a number, mark shiny or costume, then save.
class CustomTrackerScreen extends StatefulWidget {
  const CustomTrackerScreen({
    required this.tracker,
    required this.onTrackerCreation,
    super.key,
  });

  final Tracker tracker;

  /// Called once the tracker is saved (the caller closes this screen).
  final Function(Tracker) onTrackerCreation;

  @override
  State<CustomTrackerScreen> createState() => _CustomTrackerScreenState();
}

enum _Bulk { shinyOn, shinyOff, numberInOrder, removeAll }

class _CustomTrackerScreenState extends State<CustomTrackerScreen> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  bool _dirty = false;
  bool _saving = false;

  List<Item> get _items => widget.tracker.pokemons;

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _changed([VoidCallback? change]) {
    setState(() {
      change?.call();
      _dirty = true;
    });
  }

  List<Item> get _shown {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _items;
    final number = int.tryParse(query);
    return _items.where((item) {
      if (number != null) {
        return int.tryParse(item.number) == number ||
            int.tryParse(item.natDexNumber) == number;
      }
      return item.displayName.toLowerCase().contains(query) ||
          item.name.toLowerCase().contains(query);
    }).toList();
  }

  // ---------------------------------------------------------------- adding

  /// A tracker entry for one Pokédex form (its own forms are not included).
  Item _itemFor(DexForm form) {
    final item = Item.fromDex(
      Pokemon.copy(form.pokemon, false),
      Game(name: 'Unknown', dex: '', number: '', notes: '', shinyLocked: ''),
      '',
      useGameDexNumber: true,
    );
    // Start from the National Dex number; it can be edited on the card.
    item.number = item.natDexNumber;
    item.displayName = form.label;
    item.currentLocation = 'Unknown';
    return item;
  }

  /// Opens the Pokédex as a picker; every pick adds an entry.
  Future<void> _add() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PokedexListScreen(
          pokemons: kPokedex,
          title: 'Add to ${widget.tracker.name}',
          onPick: (form) async {
            if (!mounted) return;
            _changed(() => _items.add(_itemFor(form)));
            final count = _items
                .where((item) => item.ref.startsWith('${form.pokemon.ref}_'))
                .length;
            showDexToast(
              context,
              count == 1
                  ? '${form.label} added.'
                  : '${form.label} added · $count in this tracker.',
              kind: DexToastKind.success,
            );
          },
        ),
      ),
    );
  }

  void _remove(Item item) {
    final index = _items.indexOf(item);
    if (index == -1) return;
    _changed(() => _items.removeAt(index));
    showDexToast(
      context,
      '${item.displayName} removed.',
      actionLabel: 'Undo',
      onAction: () {
        if (!mounted) return;
        _changed(() => _items.insert(math.min(index, _items.length), item));
      },
    );
  }

  // ------------------------------------------------------------ bulk edits

  Future<void> _bulk(_Bulk action) async {
    switch (action) {
      case _Bulk.shinyOn:
      case _Bulk.shinyOff:
        final on = action == _Bulk.shinyOn;
        _changed(() {
          for (final item in _items) {
            final has = item.attributes.contains(PokemonAttributes.isShiny);
            if (has == on) continue;
            item.attributes = on
                ? [...item.attributes, PokemonAttributes.isShiny]
                : item.attributes
                    .where((a) => a != PokemonAttributes.isShiny)
                    .toList();
            try {
              item.displayImage = item.updateDisplayImage();
            } catch (_) {}
          }
        });
      case _Bulk.numberInOrder:
        _changed(() {
          for (var i = 0; i < _items.length; i++) {
            _items[i].number = '${i + 1}'.padLeft(3, '0');
          }
        });
      case _Bulk.removeAll:
        final sure = await _confirm(
          title: 'Remove all Pokémon?',
          body: 'This empties the tracker you are building.',
          confirm: 'Remove all',
        );
        if (sure) _changed(_items.clear);
    }
  }

  // ------------------------------------------------------- rename & save

  Future<void> _rename() async {
    final name = await showDialog<String>(
      context: context,
      barrierColor: const Color(0x9E080812),
      builder: (_) => TrackerNameDialog(initial: widget.tracker.name),
    );
    if (name != null) _changed(() => widget.tracker.name = name);
  }

  Future<void> _save() async {
    if (_saving || _items.isEmpty) return;
    setState(() => _saving = true);
    final toast = DexToast.of(context);
    try {
      await saveTracker(widget.tracker);
      _dirty = false;
      toast.show('${widget.tracker.name} saved.', kind: DexToastKind.success);
      widget.onTrackerCreation(widget.tracker);
    } catch (error) {
      toast.show("Couldn't save the tracker. ($error)",
          kind: DexToastKind.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirm,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x9E080812),
      builder: (dialogContext) => Dialog(
        backgroundColor: kDexSheet,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: kDexCream,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(body, style: const TextStyle(color: kDexMuted)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      style: TextButton.styleFrom(foregroundColor: kDexCream),
                      child: const Text('Keep editing',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE5484D),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(confirm,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return result ?? false;
  }

  // ---------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirm(
          title: 'Discard this tracker?',
          body: "You haven't saved it yet.",
          confirm: 'Discard',
        );
        if (leave && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: kDexNavy,
        appBar: AppBar(
          backgroundColor: kDexNavy,
          surfaceTintColor: Colors.transparent,
          foregroundColor: kDexCream,
          elevation: 0,
          centerTitle: true,
          title: _title(),
          actions: [
            if (_items.isNotEmpty) _menu(),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: FilledButton(
                onPressed: _items.isEmpty || _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: kDexConfirm,
                  foregroundColor: kDexConfirmInk,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
                  disabledForegroundColor: kDexMuted,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Save',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
        floatingActionButton: _items.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: _add,
                backgroundColor: kDexConfirm,
                foregroundColor: kDexConfirmInk,
                icon: const Icon(Icons.add),
                label: const Text('Add Pokémon',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
        body: Stack(
          children: [
            const Positioned(
              left: -48,
              top: -36,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.07,
                  child: Image(
                    image: AssetImage('images/background/ball_piece_4.png'),
                    width: 260,
                    height: 260,
                  ),
                ),
              ),
            ),
            Positioned.fill(child: _items.isEmpty ? _empty() : _list()),
          ],
        ),
      ),
    );
  }

  Widget _title() {
    final count = _items.length;
    return Tooltip(
      message: 'Rename',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _rename,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(widget.tracker.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: kDexCream,
                            fontWeight: FontWeight.w800,
                            fontSize: 18)),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit, size: 16, color: kDexMuted),
                ],
              ),
              Text(count == 1 ? '1 Pokémon' : '$count Pokémon',
                  style: const TextStyle(
                      color: kDexMuted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu() {
    PopupMenuItem<_Bulk> item(_Bulk value, IconData icon, String label) =>
        PopupMenuItem<_Bulk>(
          value: value,
          child: Row(
            children: [
              Icon(icon, size: 20, color: kDexMint),
              const SizedBox(width: 12),
              Text(label,
                  style: const TextStyle(
                      color: kDexCream, fontWeight: FontWeight.w700)),
            ],
          ),
        );
    return PopupMenuButton<_Bulk>(
      tooltip: 'More',
      color: kDexPanel,
      icon: const Icon(Icons.more_vert, color: kDexCream),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0x24FFFADE)),
      ),
      onSelected: _bulk,
      itemBuilder: (_) => [
        item(_Bulk.shinyOn, Icons.auto_awesome, 'Make all shiny'),
        item(_Bulk.shinyOff, Icons.auto_awesome_outlined, 'Make none shiny'),
        item(_Bulk.numberInOrder, Icons.format_list_numbered,
            'Number in order'),
        item(_Bulk.removeAll, Icons.delete_outline, 'Remove all'),
      ],
    );
  }

  Widget _empty() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('images/custom_tracker.png',
                  width: 88, height: 88, fit: BoxFit.cover),
            ),
            const SizedBox(height: 16),
            const Text('Build your own tracker',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'SigmarOne',
                    color: kDexCream,
                    fontSize: 24,
                    height: 1.1)),
            const SizedBox(height: 8),
            const Text(
              'Add any Pokémon or form from the Pokédex, then give each a '
              'number and mark the shiny or costumed ones.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kDexMuted, fontSize: 14),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Add Pokémon',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              style: FilledButton.styleFrom(
                backgroundColor: kDexConfirm,
                foregroundColor: kDexConfirmInk,
                minimumSize: const Size(180, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list() {
    final shown = _shown;
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final compact = box.maxWidth <= 860;
      final inner = math.min(box.maxWidth, 1180.0) - 28;
      final columns = math.max(1, ((inner + gap) / (300 + gap)).floor());
      final side = math.max(14.0, (box.maxWidth - 1180) / 2 + 14);
      return PkmScrollbar(
        scrollController: _scroll,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 8, side, 4),
              sliver: SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: DexSearchField(
                      controller: _search,
                      hint: 'Search this tracker',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ),
              ),
            ),
            if (shown.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text('No Pokémon match.',
                      style: TextStyle(color: kDexMuted, fontSize: 16)),
                ),
              )
            else
              SliverPadding(
                // Bottom room so the last row clears the Add button.
                padding: EdgeInsets.fromLTRB(side, 8, side, 96),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: gap,
                    crossAxisSpacing: gap,
                    mainAxisExtent: compact ? 104 : 116,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = shown[index];
                      return CustomTrackerTile(
                        key: ValueKey(item.ref),
                        item: item,
                        onChanged: () => _changed(),
                        onRemove: () => _remove(item),
                      );
                    },
                    childCount: shown.length,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}
