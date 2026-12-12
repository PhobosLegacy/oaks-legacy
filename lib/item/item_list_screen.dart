import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/button_screenshot.dart';
import 'package:oaks_legacy/components/dex_filters.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/components/pkm_scrollbar.dart';
import 'package:oaks_legacy/components/pkm_warning_icon.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/item/item_tile.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/pokedex/add_to_list_sheet.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/pokedex_list_screen.dart';
import 'package:oaks_legacy/tracker/tracker_details_screen.dart';
import 'package:oaks_legacy/utils/items_manager.dart';
import 'package:screenshot/screenshot.dart';

/// Collection, Looking For and For Trade: the same screen over a different
/// saved list ([screenKey]).
class BaseCollectionScreen extends StatefulWidget {
  final String screenKey;
  final String title;

  const BaseCollectionScreen({
    required this.screenKey,
    required this.title,
    super.key,
  });

  @override
  State<BaseCollectionScreen> createState() => _BaseCollectionScreenState();
}

enum _Sort { number, name, date }

class _BaseCollectionScreenState extends State<BaseCollectionScreen> {
  final ScreenshotController _shot = ScreenshotController();
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();

  List<Item> _all = [];
  bool _loaded = false;
  Object? _loadError;

  List<PokemonType> _types = [];
  bool _shinyOnly = false;
  String? _game;
  _Sort _sort = _Sort.number;
  bool _desc = false;
  CollectionDisplayType _grouping = CollectionDisplayType.flatList;

  bool get _lookingFor => widget.screenKey == kLookingFor;

  bool get _filtering =>
      _search.text.trim().isNotEmpty ||
      _types.isNotEmpty ||
      _shinyOnly ||
      _game != null ||
      _sort != _Sort.number ||
      _desc ||
      _grouping != CollectionDisplayType.flatList;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  Future<void> _load() async {
    try {
      final List<Item> items = await retrieveItems(widget.screenKey);
      if (!mounted) return;
      setState(() {
        _all = List<Item>.of(items);
        _loaded = true;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _loadError = error;
      });
    }
  }

  Future<void> _save() async {
    try {
      await saveItems(widget.screenKey, _all);
    } catch (error) {
      if (mounted) {
        showDexToast(context, "Couldn't save your list. ($error)",
            kind: DexToastKind.error);
      }
    }
  }

  /// Called by the details screen after every edit.
  void _changed(Item item) {
    try {
      item.displayImage = item.updateDisplayImage();
    } catch (_) {}
    if (mounted) setState(() {});
    _save();
  }

  void _delete(Item item) {
    final index = _all.indexOf(item);
    if (index == -1) return;
    setState(() => _all.removeAt(index));
    _save();
    showDexToast(
      context,
      '${item.displayName} removed from ${widget.title}.',
      actionLabel: 'Undo',
      onAction: () {
        if (!mounted) return;
        setState(() => _all.insert(math.min(index, _all.length), item));
        _save();
      },
    );
  }

  /// Opens the Pokédex as a picker; each pick opens the Add sheet preset to
  /// this list. The list reloads as items are added.
  Future<void> _add() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PokedexListScreen(
          pokemons: kPokedex,
          title: 'Add to ${widget.title}',
          onPick: (form) async {
            final added = await showAddToListSheet(
              context,
              form: form,
              shiny: false,
              gender: SpriteGender.both,
              destination: widget.screenKey,
            );
            if (added == true) await _load();
          },
        ),
      ),
    );
    await _load();
  }

  void _open(List<Item> list, int index) {
    final item = list[index];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrackerDetailsPage(
          pokemons: list,
          indexes: [index],
          onStateChange: () => _changed(item),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- filters

  List<Item> get _shown {
    final query = _search.text.trim().toLowerCase();
    final number = int.tryParse(query);
    final typeNames = _types.map((t) => t.name).toList();
    final list = _all.where((item) {
      if (query.isNotEmpty) {
        if (number != null) {
          if (int.tryParse(item.natDexNumber) != number &&
              int.tryParse(item.number) != number) {
            return false;
          }
        } else if (!item.displayName.toLowerCase().contains(query) &&
            !item.name.toLowerCase().contains(query)) {
          return false;
        }
      }
      if (typeNames.isNotEmpty && !matchesTypes(typeNames, item)) return false;
      if (_shinyOnly && !item.attributes.contains(PokemonAttributes.isShiny)) {
        return false;
      }
      if (_game != null && item.currentLocation != _game) return false;
      return true;
    }).toList();

    int byNumber(Item a, Item b) {
      final na = int.tryParse(a.natDexNumber) ?? 99999;
      final nb = int.tryParse(b.natDexNumber) ?? 99999;
      return na != nb ? na.compareTo(nb) : a.name.compareTo(b.name);
    }

    int compare(Item a, Item b) {
      switch (_sort) {
        case _Sort.name:
          final c = a.displayName
              .toLowerCase()
              .compareTo(b.displayName.toLowerCase());
          return c != 0 ? c : byNumber(a, b);
        case _Sort.date:
          final da = DateTime.tryParse(a.catchDate) ?? DateTime(1900);
          final db = DateTime.tryParse(b.catchDate) ?? DateTime(1900);
          // Newest first reads naturally for dates.
          return db.compareTo(da);
        case _Sort.number:
        default:
          return byNumber(a, b);
      }
    }

    list.sort(compare);
    return _desc ? list.reversed.toList() : list;
  }

  /// Games present in the list, for the Game filter.
  List<String> get _games {
    final games = _all
        .map((item) => item.currentLocation)
        .where((game) => game.isNotEmpty && game != 'Unknown')
        .toSet()
        .toList()
      ..sort();
    return games;
  }

  String _gameLabel(String game) => game.replaceFirst(RegExp(r'^Pokemon '), '');

  /// Groups keep the current sort order within and between groups.
  LinkedHashMap<String, List<Item>> _groups(List<Item> list) {
    final groups = LinkedHashMap<String, List<Item>>();
    for (final item in list) {
      final String key;
      switch (_grouping) {
        case CollectionDisplayType.groupByCurrentGame:
          key = item.currentLocation;
          break;
        case CollectionDisplayType.groupByOriginalGame:
          key = item.originalLocation;
          break;
        case CollectionDisplayType.groupByPokemon:
        default:
          key = item.name;
          break;
      }
      groups.putIfAbsent(key, () => []).add(item);
    }
    return groups;
  }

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

  void _clear() {
    setState(() {
      _search.clear();
      _types = [];
      _shinyOnly = false;
      _game = null;
      _sort = _Sort.number;
      _desc = false;
      _grouping = CollectionDisplayType.flatList;
    });
  }

  // -------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    final count = _all.length;
    return Scaffold(
      backgroundColor: kDexNavy,
      drawerScrimColor: const Color(0x9E080812),
      endDrawer: _filtersDrawer(),
      appBar: AppBar(
        backgroundColor: kDexNavy,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kDexCream,
        elevation: 0,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isUserLogged) const PkmWarningIcon(),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: kDexCream,
                          fontWeight: FontWeight.w800,
                          fontSize: 20)),
                  if (_loaded && _loadError == null)
                    Text(count == 1 ? '1 Pokémon' : '$count Pokémon',
                        style: const TextStyle(
                            color: kDexMuted,
                            fontWeight: FontWeight.w700,
                            fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (kFlags.screenshot && _all.isNotEmpty)
            ScreenShotButton(
              screenshotController: _shot,
              shouldTrim: false,
            ),
          _AddButton(onTap: _add),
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
        ],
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
          Positioned.fill(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_loaded) {
      return const Center(child: DexSpinningBall(size: 64));
    }
    if (_loadError != null) {
      return _message(
        title: "Couldn't load ${widget.title}.",
        body: 'Check your connection and try again.',
        action: 'Try again',
        onAction: () {
          setState(() => _loaded = false);
          _load();
        },
      );
    }
    if (_all.isEmpty) {
      return _message(
        title: _emptyTitle,
        body: _emptyBody,
        action: 'Add Pokémon',
        onAction: _add,
      );
    }
    final shown = _shown;
    if (shown.isEmpty) {
      return _message(
        title: 'No Pokémon match.',
        body: 'Try different filters.',
        action: 'Clear filters',
        onAction: _clear,
      );
    }
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final compact = box.maxWidth <= 860;
      final inner = math.min(box.maxWidth, 1180.0) - 28;
      final minCard = compact ? 300.0 : 300.0;
      final columns = math.max(1, ((inner + gap) / (minCard + gap)).floor());
      final side = math.max(14.0, (box.maxWidth - 1180) / 2 + 14);
      final extent = compact ? 104.0 : 116.0;

      SliverGrid grid(List<Item> list) => SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: gap,
              crossAxisSpacing: gap,
              mainAxisExtent: extent,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = list[index];
                return ItemTile(
                  key: ValueKey(item.ref),
                  item: item,
                  lookingFor: _lookingFor,
                  onTap: () => _open(list, index),
                  onDelete: () => _delete(item),
                );
              },
              childCount: list.length,
            ),
          );

      final slivers = <Widget>[];
      if (_grouping == CollectionDisplayType.flatList) {
        slivers.add(SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 10, side, 24),
          sliver: grid(shown),
        ));
      } else {
        final groups = _groups(shown);
        for (final entry in groups.entries) {
          slivers
            ..add(SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 18, side, 8),
              sliver: SliverToBoxAdapter(
                  child: _groupHeader(entry.key, entry.value)),
            ))
            ..add(SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: side),
              sliver: grid(entry.value),
            ));
        }
        slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 24)));
      }

      return PkmScrollbar(
        scrollController: _scroll,
        child: Screenshot(
          controller: _shot,
          child: ColoredBox(
            color: kDexNavy,
            child: CustomScrollView(controller: _scroll, slivers: slivers),
          ),
        ),
      );
    });
  }

  Widget _groupHeader(String key, List<Item> items) {
    final byGame = _grouping != CollectionDisplayType.groupByPokemon;
    final known = key.isNotEmpty && key != 'Unknown';
    return Row(
      children: [
        if (byGame && known) ...[
          dexNetworkImage('$kImageLocalPrefix${Game.gameIcon(key)}', 28),
          const SizedBox(width: 10),
        ],
        if (!byGame) ...[
          dexSprite('${kImageLocalPrefix}mons/${items.first.displayImage}', 32),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            byGame ? (known ? _gameLabel(key) : 'Unknown game') : key,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: kDexCream, fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text('${items.length}',
              style: const TextStyle(
                  color: kDexMuted, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  String get _emptyTitle {
    switch (widget.screenKey) {
      case kLookingFor:
        return 'Nothing on your list yet.';
      case kForTrade:
        return 'Nothing up for trade yet.';
      default:
        return 'Your collection is empty.';
    }
  }

  String get _emptyBody {
    switch (widget.screenKey) {
      case kLookingFor:
        return 'Add the Pokémon you are hunting for.';
      case kForTrade:
        return 'Add the Pokémon you are happy to trade.';
      default:
        return 'Add the Pokémon you own to keep track of them.';
    }
  }

  Widget _message({
    required String title,
    required String body,
    required String action,
    required VoidCallback onAction,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: 0.5,
              child: Image.asset(kDexBallAsset, width: 72, height: 72),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: kDexCream,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(body,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kDexMuted, fontSize: 14)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: kDexConfirm,
                foregroundColor: kDexConfirmInk,
                minimumSize: const Size(150, 46),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(action,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filtersDrawer() {
    final games = _games;
    void change(VoidCallback update) => setState(update);
    return DexFiltersDrawer(
      onClear: _filtering ? _clear : null,
      children: [
        DexSearchField(
          controller: _search,
          onChanged: (_) => change(() {}),
        ),
        dexFilterGroup('Group by', [
          for (final option in const [
            CollectionDisplayType.flatList,
            CollectionDisplayType.groupByPokemon,
            CollectionDisplayType.groupByCurrentGame,
            CollectionDisplayType.groupByOriginalGame,
          ])
            DexFilterChip(
              label: _groupingLabel(option),
              pressed: _grouping == option,
              onTap: () => change(() => _grouping = option),
            ),
        ]),
        dexFilterGroup('Sort', [
          DexFilterChip(
            label: 'Number',
            pressed: _sort == _Sort.number,
            onTap: () => change(() => _sort = _Sort.number),
          ),
          DexFilterChip(
            label: 'Name',
            pressed: _sort == _Sort.name,
            onTap: () => change(() => _sort = _Sort.name),
          ),
          DexFilterChip(
            label: _lookingFor ? 'Date added' : 'Catch date',
            pressed: _sort == _Sort.date,
            onTap: () => change(() => _sort = _Sort.date),
          ),
          DexFilterChip(
            label: 'Reverse',
            pressed: _desc,
            onTap: () => change(() => _desc = !_desc),
          ),
        ]),
        dexFilterGroup('Type', [
          for (final type in kTypeOrder)
            DexTypeFilter(
              type: type,
              depth: _types.where((t) => t == type).length,
              onTap: () => change(() => _cycleType(type)),
            ),
        ]),
        dexFilterGroup('Show', [
          DexFilterSwitch(
            label: 'Shiny only',
            value: _shinyOnly,
            onChanged: (value) => change(() => _shinyOnly = value),
          ),
        ]),
        if (games.isNotEmpty)
          dexFilterGroup('Current game', [
            DexFilterChip(
              label: 'All',
              pressed: _game == null,
              onTap: () => change(() => _game = null),
            ),
            for (final game in games)
              DexFilterChip(
                label: _gameLabel(game),
                pressed: _game == game,
                onTap: () => change(() => _game = _game == game ? null : game),
              ),
          ]),
      ],
    );
  }

  String _groupingLabel(CollectionDisplayType type) {
    switch (type) {
      case CollectionDisplayType.groupByPokemon:
        return 'Pokémon';
      case CollectionDisplayType.groupByCurrentGame:
        return 'Current game';
      case CollectionDisplayType.groupByOriginalGame:
        return 'Original game';
      case CollectionDisplayType.flatList:
      default:
        return 'None';
    }
  }
}

/// "+ Add" in the app bar, matching the Pokédex details "Add to a list".
class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Add Pokémon',
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: kDexCream,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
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
            const Text('Add', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class CollectionScreen extends BaseCollectionScreen {
  const CollectionScreen({super.key})
      : super(
          screenKey: kCollectionKey,
          title: 'My Collection',
        );
}

class LookingForScreen extends BaseCollectionScreen {
  const LookingForScreen({super.key})
      : super(
          screenKey: kLookingFor,
          title: 'Looking For',
        );
}

class ForTradeScreen extends BaseCollectionScreen {
  const ForTradeScreen({super.key})
      : super(
          screenKey: kForTrade,
          title: 'For Trade',
        );
}
