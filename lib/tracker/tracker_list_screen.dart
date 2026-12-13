import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/components/dex_filters.dart';
import 'package:oaks_legacy/components/pkm_scrollbar.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/components/pkm_warning_icon.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/tracker/tracker_tiles.dart';
import 'package:oaks_legacy/utils/functions.dart';
import 'package:oaks_legacy/utils/items_manager.dart';
import 'package:oaks_legacy/utils/trackers_manager.dart';

class TrackerListScreen extends StatefulWidget {
  const TrackerListScreen({
    super.key,
    required this.collection,
    required this.callBackAction,
  });

  final Tracker collection;

  /// Keeps the tracker list percentage current when this screen closes.
  final VoidCallback callBackAction;

  @override
  State<TrackerListScreen> createState() => _TrackerListScreenState();
}

class _TrackerListScreenState extends State<TrackerListScreen> {
  List<Item> filteredList = [];
  List<FilterType> filters = [];
  String searchQuery = "";
  int _selectedIndex = 0;
  bool _exclusiveOnly = false;
  bool _flatList = false;
  List<PokemonType> _types = [];
  bool _byName = false;
  bool _desc = false;
  final TextEditingController editingController = TextEditingController();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _gridScroll = ScrollController();

  /// Last state known to be persisted, used to roll back a failed save.
  late String _lastSavedPokemons;
  bool _saving = false;
  bool _saveQueued = false;

  bool get _filtering =>
      searchQuery.trim().isNotEmpty ||
      _exclusiveOnly ||
      _flatList ||
      _types.isNotEmpty ||
      _byName ||
      _desc;

  /// Number ascending is the tracker's own order, so it needs no filter.
  FilterType? get _sort => _byName
      ? (_desc ? FilterType.nameDesc : FilterType.nameAsc)
      : (_desc ? FilterType.numDesc : null);

  bool get _hasForms =>
      widget.collection.pokemons.any((element) => element.forms.isNotEmpty);

  @override
  void initState() {
    filteredList.addAll(widget.collection.pokemons.toList());
    _lastSavedPokemons = jsonEncode(widget.collection.pokemons);
    super.initState();
  }

  @override
  void dispose() {
    editingController.dispose();
    _gridScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = trackerAccent(widget.collection.game);
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth > 860;
        return Scaffold(
          key: scaffoldKey,
          backgroundColor: kDexNavy,
          drawerScrimColor: const Color(0x9E080812),
          endDrawer: _filtersDrawer(),
          appBar: AppBar(
            backgroundColor: kDexNavy,
            surfaceTintColor: Colors.transparent,
            foregroundColor: kDexCream,
            elevation: 0,
            centerTitle: true,
            title: _title(accent),
            actions: [
              Builder(
                builder: (context) => Padding(
                  padding: const EdgeInsets.all(6),
                  child: SizedBox.square(
                    dimension: 44,
                    child: DexFiltersButton(
                      active: _filtering,
                      onTap: () => Scaffold.of(context).openEndDrawer(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(3),
              child: ColoredBox(
                color: accent,
                child: const SizedBox(height: 3, width: double.infinity),
              ),
            ),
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
              Column(
                children: [
                  if (desktop)
                    _CaptureTabs(
                      index: _selectedIndex,
                      accent: accent,
                      captured: widget.collection.capturedTotal(),
                      missing: widget.collection.missingTotal(),
                      total: widget.collection.total(),
                      onTap: _selectTab,
                    ),
                  Expanded(child: _grid(accent)),
                ],
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : _CaptureTabs(
                  index: _selectedIndex,
                  accent: accent,
                  captured: widget.collection.capturedTotal(),
                  missing: widget.collection.missingTotal(),
                  total: widget.collection.total(),
                  onTap: _selectTab,
                  docked: true,
                ),
        );
      },
    );
  }

  Widget _title(Color accent) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isUserLogged) const PkmWarningIcon(),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.collection.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: kDexCream,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              Text(
                widget.collection.game == 'Custom'
                    ? '${widget.collection.percentage()}%'
                    : '${widget.collection.dex}  ${widget.collection.percentage()}%',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _grid(Color accent) {
    if (filteredList.isEmpty) {
      return const Center(
        child: Text(
          'No Pokémon match.',
          style: TextStyle(color: kDexMuted, fontSize: 16),
        ),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      // Same responsive grid as the Pokédex: as many columns as fit,
      // centred and capped at 1180px; one column on phones.
      const gap = 10.0;
      final compact = box.maxWidth <= 860;
      final inner = math.min(box.maxWidth, 1180.0) - 28;
      final minCard = compact ? 300.0 : 280.0;
      final columns = math.max(1, ((inner + gap) / (minCard + gap)).floor());
      final side = math.max(14.0, (box.maxWidth - 1180) / 2 + 14);
      return PkmScrollbar(
        scrollController: _gridScroll,
        thumbColor: accent,
        child: GridView.builder(
          controller: _gridScroll,
          padding: EdgeInsets.fromLTRB(side, 10, side, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: compact ? 92 : 112,
          ),
          itemCount: filteredList.length,
          itemBuilder: (context, index) => TrackerTile(
            pokemons: filteredList,
            trackerInfo: widget.collection.trackerInfo(),
            indexes: [index],
            isLowerTile: false,
            onStateChange: _onTrackerChanged,
          ),
        ),
      );
    });
  }

  /// The tile has already changed the item in memory: refresh the list,
  /// tab counts and percentage right away, then persist in the background.
  void _onTrackerChanged() {
    if (mounted) applyFilters();
    widget.callBackAction();
    _persist();
  }

  /// Saves one at a time; changes made while a save is in flight are folded
  /// into one follow-up save so the latest state always wins.
  Future<void> _persist() async {
    if (_saving) {
      _saveQueued = true;
      return;
    }
    _saving = true;
    try {
      do {
        _saveQueued = false;
        final snapshot = jsonEncode(widget.collection.pokemons);
        await saveTracker(widget.collection);
        _lastSavedPokemons = snapshot;
      } while (_saveQueued);
    } catch (error) {
      _saveQueued = false;
      _rollback(error);
    } finally {
      _saving = false;
    }
  }

  void _rollback(Object error) {
    widget.collection.pokemons = List<Item>.from(
      (jsonDecode(_lastSavedPokemons) as List)
          .map((model) => Item.fromJson(model)),
    );
    widget.callBackAction();
    if (!mounted) return;
    applyFilters();
    showDexToast(context, "Couldn't save your change, so it was undone. ($error)",
        kind: DexToastKind.error);
  }

  void _selectTab(int index) {
    _selectedIndex = index;
    applyFilters();
  }

  /// Rebuilds the visible list from the current tab and drawer settings.
  /// Flattening and the search/type matches run first, so the capture tabs
  /// and sorting apply to what is actually shown.
  void applyFilters() {
    final query = searchQuery.trim();
    setState(() {
      filters = [
        if (_flatList) FilterType.flatList,
        if (query.isNotEmpty) FilterType.byValue,
        if (_types.isNotEmpty) FilterType.byType,
        if (_exclusiveOnly) FilterType.exclusiveOnly,
        if (_selectedIndex == 1) FilterType.captured,
        if (_selectedIndex == 2) FilterType.notCaptured,
        if (_sort != null) _sort!,
      ];
      filteredList = widget.collection.applyAllFilters(
          filters, query, _types.map((t) => t.name).toList());
    });
  }

  /// Same cycle as the Pokédex: tap adds a type, tapping it again means
  /// "only that type", a third tap removes it; at most two types.
  void _cycleType(PokemonType type) {
    if (_types.length == 2 && _types[0] == type && _types[1] == type) {
      _types = [];
    } else if (_types.contains(type)) {
      _types = [type, type];
    } else {
      final mono = _types.length == 2 && _types[0] == _types[1];
      final next = [
        ...(mono ? [_types[0]] : _types),
        type
      ];
      _types = next.length > 2 ? next.sublist(next.length - 2) : next;
    }
  }

  void _change(VoidCallback change) {
    change();
    applyFilters();
  }

  void _clearFilters() => _change(() {
        editingController.clear();
        searchQuery = '';
        _exclusiveOnly = false;
        _flatList = false;
        _types = [];
        _byName = false;
        _desc = false;
      });

  List<Item> get _caughtShown => filteredList
      .where((element) =>
          Tracker.isPokemonCaptured(element) == CaptureType.full ||
          Tracker.isPokemonCaptured(element) == CaptureType.partial)
      .toList();

  Future<void> _sendToCollection() async {
    final caught = _caughtShown;
    final toast = DexToast.of(context);
    scaffoldKey.currentState?.closeEndDrawer();
    await addItems(kCollectionKey, caught);
    toast.show(
        caught.length == 1
            ? 'Sent 1 Pokémon to your collection.'
            : 'Sent ${caught.length} Pokémon to your collection.',
        kind: DexToastKind.success);
  }

  Widget _filtersDrawer() {
    final caught = _caughtShown.length;
    return DexFiltersDrawer(
      onClear: _filtering ? _clearFilters : null,
      children: [
        DexSearchField(
          controller: editingController,
          onChanged: (value) => _change(() => searchQuery = value),
        ),
        dexFilterGroup('Type', [
          for (final type in kTypeOrder)
            DexTypeFilter(
              type: type,
              depth: _types.where((t) => t == type).length,
              onTap: () => _change(() => _cycleType(type)),
            ),
        ]),
        dexFilterGroup('Sort', [
          DexFilterChip(
            label: 'Number',
            pressed: !_byName,
            onTap: () => _change(() => _byName = false),
          ),
          DexFilterChip(
            label: 'Name',
            pressed: _byName,
            onTap: () => _change(() => _byName = true),
          ),
          DexFilterChip(
            label: _desc ? 'Z–A' : 'A–Z',
            pressed: _desc,
            onTap: () => _change(() => _desc = !_desc),
          ),
        ]),
        dexFilterGroup('Show', [
          DexFilterSwitch(
            label: 'Exclusives only',
            hint: 'Version-exclusive Pokémon',
            value: _exclusiveOnly,
            onChanged: (value) => _change(() => _exclusiveOnly = value),
          ),
          if (_hasForms)
            DexFilterSwitch(
              label: 'Forms as separate entries',
              hint: 'List each form instead of grouping',
              value: _flatList,
              onChanged: (value) => _change(() => _flatList = value),
            ),
        ]),
        dexFilterGroup('Actions', [
          DexDrawerAction(
            icon: Icons.move_to_inbox_outlined,
            label: 'Send caught to Collection',
            hint: caught == 0
                ? 'No caught Pokémon in this view'
                : '$caught shown ${caught == 1 ? 'entry' : 'entries'}',
            onTap: caught == 0 ? null : _sendToCollection,
          ),
          if (kFlags.displayExport)
            DexDrawerAction(
              icon: Icons.file_download_outlined,
              label: 'Export tracker',
              hint: 'Save a .oak backup file',
              onTap: () => exportFile(
                  widget.collection.name, jsonEncode(widget.collection.toJson())),
            ),
        ]),
      ],
    );
  }
}

/// A game hue pulled into a mid lightness so it can tint the screen
/// without painting the bars or disappearing next to the icons.
Color trackerAccent(String game) {
  if (game == 'Custom') return kDexMint;
  if (game == 'Pokemon Legends: Z-A') return const Color(0xFF8ED44A);
  final hsl = HSLColor.fromColor(Game.gameColor(game));
  var light = hsl.lightness;
  if (light > 0.62) light = 0.46;
  if (light < 0.28) light = 0.42;
  var sat = hsl.saturation;
  if (sat < 0.28) sat = 0.42;
  if (sat > 0.78) sat = 0.64;
  return hsl.withLightness(light).withSaturation(sat).toColor();
}

class _CaptureTabs extends StatelessWidget {
  const _CaptureTabs({
    required this.index,
    required this.accent,
    required this.captured,
    required this.missing,
    required this.total,
    required this.onTap,
    this.docked = false,
  });

  final int index;
  final Color accent;
  final int captured;
  final int missing;
  final int total;
  final ValueChanged<int> onTap;
  final bool docked;

  @override
  Widget build(BuildContext context) {
    final labels = ['All', '$captured/$total', '$missing/$total'];
    final icons = [
      Icons.grid_view_rounded,
      Icons.check_box_outlined,
      Icons.check_box_outline_blank,
    ];
    final bar = Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onTap(i),
              // Game-tinted press/hover instead of Material's grey.
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return accent.withValues(alpha: 0.18);
                }
                if (states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)) {
                  return accent.withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: index == i ? accent : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icons[i],
                      size: 22,
                      color: index == i ? kDexCream : kDexMuted,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      labels[i],
                      style: TextStyle(
                        color: index == i ? kDexCream : kDexMuted,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    if (!docked) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Material(color: Colors.transparent, child: bar),
        ),
      );
    }
    return Material(
      color: kDexNavy,
      child: SafeArea(top: false, child: bar),
    );
  }
}
