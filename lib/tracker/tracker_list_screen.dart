import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/export_button.dart';
import 'package:oaks_legacy/components/filter_by_type.dart';
import 'package:oaks_legacy/components/import_collection_button.dart';
import 'package:oaks_legacy/components/pkm_grid.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/components/pkm_warning_icon.dart';
import 'package:oaks_legacy/components/sort_list_by.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/tracker/tracker_tiles.dart';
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
  List<String> _drawerByTypesSelected = [];
  final TextEditingController editingController = TextEditingController();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  /// Last state known to be persisted, used to roll back a failed save.
  late String _lastSavedPokemons;
  bool _saving = false;
  bool _saveQueued = false;

  bool get _filtering =>
      searchQuery.trim().isNotEmpty ||
      _exclusiveOnly ||
      _flatList ||
      _drawerByTypesSelected.isNotEmpty ||
      filters.any((filter) =>
          filter == FilterType.numAsc ||
          filter == FilterType.numDesc ||
          filter == FilterType.nameAsc ||
          filter == FilterType.nameDesc);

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
                builder: (context) => _FiltersButton(
                  active: _filtering,
                  onTap: () => Scaffold.of(context).openEndDrawer(),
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
                '${widget.collection.dex}  ${widget.collection.percentage()}%',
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
    return PkmGrid(
      scrollbarColor: accent,
      itemBuilder: (context, index) {
        return TrackerTile(
          pokemons: filteredList,
          trackerInfo: widget.collection.trackerInfo(),
          indexes: [index],
          isLowerTile: false,
          onStateChange: _onTrackerChanged,
        );
      },
      itemCount: filteredList.length,
    );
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: kDexPanel,
        content: Text(
          "Couldn't save your change, so it was undone. ($error)",
          style: const TextStyle(color: kDexCream),
        ),
      ),
    );
  }

  void _selectTab(int index) {
    setState(() {
      switch (index) {
        case 0:
          removeFilters([FilterType.captured, FilterType.notCaptured]);
          break;
        case 1:
          removeFilters([FilterType.notCaptured]);
          addFilter(FilterType.captured);
          break;
        case 2:
          removeFilters([FilterType.captured]);
          addFilter(FilterType.notCaptured);
          break;
      }
      _selectedIndex = index;
      applyFilters();
    });
  }

  void applyFilters() {
    setState(() {
      (searchQuery == "")
          ? removeFilters([FilterType.byValue])
          : addFilter(FilterType.byValue);
      filteredList = widget.collection
          .applyAllFilters(filters, searchQuery, _drawerByTypesSelected);
    });
  }

  void addFilter(FilterType filter) {
    if (!filters.contains(filter)) filters.add(filter);
  }

  void removeFilters(List<FilterType> filtersToRemove) {
    for (var element in filtersToRemove) {
      filters.remove(element);
    }
  }

  Widget _filtersDrawer() {
    final width = math.min(420.0, MediaQuery.sizeOf(context).width * 0.92);
    return Drawer(
      width: width,
      backgroundColor: kDexPanel,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filters',
                    style: TextStyle(
                      color: kDexCream,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close filters',
                  color: kDexCream,
                  icon: const Icon(Icons.close),
                  onPressed: () => scaffoldKey.currentState?.closeEndDrawer(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: editingController,
              onChanged: (value) {
                searchQuery = value;
                applyFilters();
              },
              style: const TextStyle(color: Color(0xFFF1EDFF)),
              cursorColor: kDexMint,
              decoration: InputDecoration(
                hintText: 'Name',
                hintStyle: const TextStyle(color: kDexMuted),
                isDense: true,
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.28),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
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
            const SizedBox(height: 8),
            _switch(
              'Show Exclusive Only',
              _exclusiveOnly,
              (value) {
                setState(() {
                  _exclusiveOnly = value;
                  value
                      ? addFilter(FilterType.exclusiveOnly)
                      : removeFilters([FilterType.exclusiveOnly]);
                  applyFilters();
                });
              },
            ),
            if (_hasForms)
              _switch(
                'Flat List (show forms)',
                _flatList,
                (value) {
                  setState(() {
                    _flatList = value;
                    value
                        ? addFilter(FilterType.flatList)
                        : removeFilters([FilterType.flatList]);
                    applyFilters();
                  });
                },
              ),
            FilterByType(
              selectedTypes: _drawerByTypesSelected,
              onTypeSelected: (list) {
                setState(() {
                  _drawerByTypesSelected = list;
                  list.isEmpty
                      ? removeFilters([FilterType.byType])
                      : addFilter(FilterType.byType);
                  applyFilters();
                });
              },
              onClearPressed: () {
                setState(() {
                  _drawerByTypesSelected.clear();
                  removeFilters([FilterType.byType]);
                  applyFilters();
                });
              },
            ),
            SortListBy(
              currentFilters: filters,
              onSortSelected: (filter) {
                setState(() {
                  removeFilters([
                    FilterType.numAsc,
                    FilterType.numDesc,
                    FilterType.nameAsc,
                    FilterType.nameDesc,
                  ]);
                  if (filter != null) addFilter(filter);
                  applyFilters();
                });
              },
            ),
            const SizedBox(height: 12),
            ImportToCollectionButton(
              listToImport: filteredList
                  .where((element) =>
                      Tracker.isPokemonCaptured(element) == CaptureType.full ||
                      Tracker.isPokemonCaptured(element) == CaptureType.partial)
                  .toList(),
            ),
            if (kFlags.displayExport)
              ExportButton(data: jsonEncode(widget.collection.toJson())),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _filtering
                    ? () {
                        setState(() {
                          editingController.clear();
                          searchQuery = '';
                          _exclusiveOnly = false;
                          _flatList = false;
                          _drawerByTypesSelected.clear();
                          removeFilters([
                            FilterType.byValue,
                            FilterType.exclusiveOnly,
                            FilterType.flatList,
                            FilterType.byType,
                            FilterType.numAsc,
                            FilterType.numDesc,
                            FilterType.nameAsc,
                            FilterType.nameDesc,
                          ]);
                          applyFilters();
                        });
                      }
                    : null,
                style: TextButton.styleFrom(
                  foregroundColor: kDexMint,
                  disabledForegroundColor: const Color(0x59FFFADE),
                ),
                child: const Text(
                  'Clear',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switch(String title, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: kDexCream,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Switch(
          value: value,
          thumbColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? kDexNavy : kDexCream,
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? kDexMint
                : const Color(0x33FFFFFF),
          ),
          trackOutlineColor: const WidgetStatePropertyAll(Color(0x47FFFADE)),
          onChanged: onChanged,
        ),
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

class _FiltersButton extends StatelessWidget {
  const _FiltersButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Filters',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Stack(
              children: [
                const Center(
                  child: Icon(Icons.tune, color: kDexCream, size: 22),
                ),
                if (active)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: kDexMint,
                        shape: BoxShape.circle,
                        border: Border.all(color: kDexNavy, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
