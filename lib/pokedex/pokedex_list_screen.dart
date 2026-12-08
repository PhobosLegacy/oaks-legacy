import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/components/pkm_warning_icon.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/pokedex_details_screen.dart';

class PokedexListScreen extends StatefulWidget {
  const PokedexListScreen({super.key, required this.pokemons});

  final List<Pokemon> pokemons;

  @override
  State<PokedexListScreen> createState() => _PokedexListScreenState();
}

class _PokedexListScreenState extends State<PokedexListScreen> {
  late final Future<void> _ready = DexData.ensure(widget.pokemons);
  final TextEditingController _search = TextEditingController();
  final Set<String> _gens = {};
  final Map<String, GlobalKey> _cardKeys = {};
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _chooserLayoutKey = GlobalKey();
  List<PokemonType> _types = [];
  bool _byName = false;
  bool _desc = false;
  DexForm? _chooserForm;
  GlobalKey? _chooserCardKey;
  double _chooserWidth = 160;
  bool _chooserAbove = false;
  double _chooserTail = 0;
  ScrollPosition? _chooserScroll;

  /// Card position in the scroll content, so the menu can stay put after the
  /// grid recycles the card.
  double? _chooserContentTop;
  double? _chooserCardHeight;
  double? _chooserContentLeft;
  double? _chooserViewTop;
  double? _chooserViewHeight;
  Drag? _chooserDrag;

  bool get _filtering =>
      _search.text.trim().isNotEmpty ||
      _gens.isNotEmpty ||
      _types.isNotEmpty ||
      _byName ||
      _desc;

  @override
  void dispose() {
    _chooserDrag?.cancel();
    _chooserScroll?.removeListener(_onChooserScroll);
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _search.clear();
      _gens.clear();
      _types = [];
      _byName = false;
      _desc = false;
    });
  }

  void _cycleType(PokemonType type) {
    setState(() {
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
    });
  }

  bool _typeOk(DexForm form) {
    if (_types.isEmpty) return true;
    final owned = [form.type1, if (form.type2 != null) form.type2!];
    if (_types.length == 2 && _types[0] == _types[1]) {
      return owned.length == 1 && owned[0] == _types[0];
    }
    return _types.every(owned.contains);
  }

  List<DexForm> _rows() {
    final q = _search.text.trim();
    final qLower = q.toLowerCase();
    final numeric = RegExp(r'^\d+$').hasMatch(q);
    final rows = <DexForm>[];
    for (final species in DexData.species) {
      if (_gens.isNotEmpty && !_gens.contains(species.generation)) continue;
      if (q.isEmpty && _types.isEmpty) {
        rows.add(species.base);
        continue;
      }
      if (numeric) {
        if (species.number == int.parse(q) && _typeOk(species.base)) {
          rows.add(species.base);
        }
        continue;
      }
      if (q.isEmpty) {
        final matching = species.forms.where(_typeOk).toList();
        if (matching.any((f) => f.isDefault)) rows.add(species.base);
        for (final form in matching) {
          if (form.isDefault) continue;
          if (form.type1 != species.base.type1 ||
              form.type2 != species.base.type2) {
            rows.add(form);
          }
        }
        continue;
      }
      final speciesHit = species.name.toLowerCase().contains(qLower);
      for (final form in species.forms) {
        if (!_typeOk(form)) continue;
        final extra = form.label
            .toLowerCase()
            .replaceFirst(species.name.toLowerCase(), '');
        if (speciesHit && form.isDefault) {
          rows.add(form);
        } else if (extra.contains(qLower)) {
          rows.add(form);
        }
      }
    }
    rows.sort((a, b) {
      final diff = _byName
          ? a.label.compareTo(b.label)
          : (a.speciesNumber - b.speciesNumber) != 0
              ? a.speciesNumber - b.speciesNumber
              : a.label.compareTo(b.label);
      return _desc ? -diff : diff;
    });
    return rows;
  }

  void _openDetail(DexForm form) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PokedexDetailsPage.form(form: form)),
    );
  }

  double _estimateChooserHeight(DexForm form) =>
      (1 + form.children.length) * 52.0 + 12;

  void _captureChooserAnchor() {
    final cardContext = _chooserCardKey?.currentContext;
    final card = cardContext?.findRenderObject() as RenderBox?;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final scrollable =
        cardContext == null ? null : Scrollable.maybeOf(cardContext);
    final viewport = scrollable?.context.findRenderObject() as RenderBox?;
    final position = scrollable?.position;
    if (card == null ||
        stack == null ||
        viewport == null ||
        position == null ||
        !card.hasSize ||
        !card.attached ||
        !viewport.hasSize ||
        !stack.hasSize ||
        !position.hasPixels) {
      return;
    }
    final inViewport = card.localToGlobal(Offset.zero, ancestor: viewport);
    _chooserContentTop = position.pixels + inViewport.dy;
    _chooserCardHeight = card.size.height;
    _chooserContentLeft = card.localToGlobal(Offset.zero, ancestor: stack).dx;
    _chooserViewTop = viewport.localToGlobal(Offset.zero, ancestor: stack).dy;
    _chooserViewHeight = viewport.size.height;
  }

  _ChooserSpot? _chooserSpot() {
    _captureChooserAnchor();
    final position = _chooserScroll;
    if (_chooserContentTop == null ||
        _chooserCardHeight == null ||
        _chooserContentLeft == null ||
        _chooserViewTop == null ||
        _chooserViewHeight == null ||
        position == null ||
        !position.hasPixels) {
      return null;
    }
    final cardTop = _chooserViewTop! + (_chooserContentTop! - position.pixels);
    final cardBottom = cardTop + _chooserCardHeight!;
    final viewTop = _chooserViewTop!;
    final viewBottom = viewTop + _chooserViewHeight!;
    return _ChooserSpot(
      cardTop: cardTop,
      cardBottom: cardBottom,
      cardLeft: _chooserContentLeft!,
      spaceAbove: math.max(0, cardTop - viewTop),
      spaceBelow: math.max(0, viewBottom - cardBottom),
      extentAfter: math.max(0, position.maxScrollExtent - position.pixels),
    );
  }

  /// Open upward only when the card sits low on the screen. A last result
  /// that is still at the top of the viewport opens downward.
  bool _placeChooserAbove(double height) {
    final spot = _chooserSpot();
    if (spot == null) return false;
    if (spot.spaceBelow >= 96 || spot.spaceBelow >= height + 8) return false;
    return spot.spaceAbove > spot.spaceBelow;
  }

  RenderViewport? _chooserViewport() {
    RenderViewport? visit(RenderObject? object) {
      if (object is RenderViewport) return object;
      RenderViewport? found;
      object?.visitChildren((child) {
        found ??= visit(child);
      });
      return found;
    }

    final context = _chooserScroll?.context.notificationContext;
    return visit(context?.findRenderObject());
  }

  /// Extra list length so the last form can sit fully on screen.
  double _tailFor(double height) {
    final position = _chooserScroll;
    final viewport = _chooserViewport();
    if (position == null ||
        !position.hasPixels ||
        viewport == null ||
        _chooserContentTop == null ||
        _chooserCardHeight == null) {
      return _chooserTail;
    }
    final extent = viewport.firstChild?.geometry?.scrollExtent;
    if (extent == null) return _chooserTail;
    final baseExtent = math.max(0.0, extent - _chooserTail);
    const gap = 8.0;
    final endPadding = 24.0 + MediaQuery.paddingOf(context).bottom;
    final neededScroll = _chooserContentTop! +
        _chooserCardHeight! +
        gap +
        height +
        endPadding -
        position.viewportDimension;
    if (neededScroll <= 0) return 0;
    final slack = baseExtent - position.viewportDimension;
    return math.max(0.0, neededScroll - slack);
  }

  void _onChooserHeight(double height) {
    final above = _placeChooserAbove(height);
    final tail = above ? 0.0 : _tailFor(height);
    if (!mounted ||
        (above == _chooserAbove && (tail - _chooserTail).abs() < 1)) {
      return;
    }
    setState(() {
      _chooserAbove = above;
      _chooserTail = tail;
    });
  }

  void _onChooserScroll() {
    _chooserLayoutKey.currentContext?.findRenderObject()?.markNeedsLayout();
  }

  void _watchChooserScroll() {
    final cardContext = _chooserCardKey?.currentContext;
    final position = cardContext == null
        ? _chooserScroll
        : Scrollable.maybeOf(cardContext)?.position ?? _chooserScroll;
    if (position == null || identical(position, _chooserScroll)) return;
    _chooserScroll?.removeListener(_onChooserScroll);
    _chooserScroll = position;
    _chooserScroll?.addListener(_onChooserScroll);
  }

  void _closeChooser() {
    _chooserDrag?.cancel();
    _chooserDrag = null;
    _chooserScroll?.removeListener(_onChooserScroll);
    _chooserScroll = null;
    if (_chooserForm == null && _chooserTail == 0) return;
    setState(() {
      _chooserForm = null;
      _chooserTail = 0;
      _chooserContentTop = null;
      _chooserCardHeight = null;
      _chooserContentLeft = null;
      _chooserViewTop = null;
      _chooserViewHeight = null;
    });
  }

  void _openChooser(DexForm form, GlobalKey cardKey, bool compact) {
    final box = cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    if (compact) {
      if (_chooserForm?.id == form.id) {
        _closeChooser();
        return;
      }
      _chooserCardKey = cardKey;
      _captureChooserAnchor();
      _watchChooserScroll();
      final above = _placeChooserAbove(_estimateChooserHeight(form));
      setState(() {
        _chooserForm = form;
        _chooserWidth = box.size.width;
        _chooserAbove = above;
        _chooserTail = 0;
      });
      return;
    }
    final rect = box.localToGlobal(Offset.zero) & box.size;
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close forms',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dialogContext, _, __) => _FormChooser(
        form: form,
        anchor: rect,
        card: _DexCard(form: form, compact: compact, anchored: true),
        onPick: (picked) {
          Navigator.pop(dialogContext);
          _openDetail(picked);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'Pokédex',
                  style: TextStyle(
                      color: kDexCream,
                      fontWeight: FontWeight.w800,
                      fontSize: 22),
                ),
              ),
            ),
          ],
        ),
        actions: [
          Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.all(6),
              child: SizedBox.square(
                dimension: 44,
                child: _FiltersButton(
                  active: _filtering,
                  onTap: () => Scaffold.of(context).openEndDrawer(),
                ),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth <= 860;
          final spot = compact && _chooserForm != null ? _chooserSpot() : null;
          if (compact && _chooserForm != null) _watchChooserScroll();
          return Stack(
            key: _stackKey,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -48,
                top: -36,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.07,
                    child: Image.asset('images/background/ball_piece_4.png',
                        width: 260, height: 260),
                  ),
                ),
              ),
              Positioned(
                left: constraints.maxWidth / 2 - 220,
                top: constraints.maxHeight * 0.46 - 176,
                child: const IgnorePointer(
                  child: TypeBall(size: 440, tint: 0),
                ),
              ),
              FutureBuilder<void>(
                future: _ready,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                        child: CircularProgressIndicator(color: kDexMint));
                  }
                  return _grid(compact, constraints.maxWidth);
                },
              ),
              if (compact && _chooserForm != null) ...[
                Positioned.fill(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const IgnorePointer(
                        child: ColoredBox(color: Color(0x9E000000)),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: _closeChooser,
                      ),
                    ],
                  ),
                ),
                if (spot != null)
                  Positioned.fill(
                    child: CustomSingleChildLayout(
                      key: _chooserLayoutKey,
                      delegate: _ChooserMenuDelegate(
                        position: _chooserScroll!,
                        contentTop: _chooserContentTop!,
                        cardHeight: _chooserCardHeight!,
                        viewTop: _chooserViewTop!,
                        cardLeft: spot.cardLeft,
                        width: _chooserWidth,
                        above: _chooserAbove,
                      ),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragStart: (details) {
                          final position = _chooserScroll;
                          if (position == null || !position.hasPixels) return;
                          _chooserDrag =
                              position.drag(details, () => _chooserDrag = null);
                        },
                        onVerticalDragUpdate: (details) {
                          _chooserDrag?.update(details);
                        },
                        onVerticalDragEnd: (details) {
                          _chooserDrag?.end(DragEndDetails(
                            velocity: Velocity(
                              pixelsPerSecond:
                                  Offset(0, details.primaryVelocity ?? 0),
                            ),
                            primaryVelocity: details.primaryVelocity,
                          ));
                          _chooserDrag = null;
                        },
                        onVerticalDragCancel: () {
                          _chooserDrag?.cancel();
                          _chooserDrag = null;
                        },
                        child: SizedBox(
                          width: _chooserWidth,
                          child: _FormChooser.inline(
                            form: _chooserForm!,
                            onHeight: _onChooserHeight,
                            onPick: (picked) {
                              _closeChooser();
                              _openDetail(picked);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _grid(bool compact, double width) {
    final rows = _rows();
    if (rows.isEmpty) {
      return const Center(
        child: Text('No Pokémon match.', style: TextStyle(color: kDexMuted)),
      );
    }
    const gap = 10.0;
    final inner = math.min(width, 1180.0) - 28;
    final minCard = compact ? 160.0 : 210.0;
    final columns = math.max(1, ((inner + gap) / (minCard + gap)).floor());
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: GridView.builder(
          padding: EdgeInsets.fromLTRB(14, 8, 14,
              24 + (compact && _chooserForm != null ? _chooserTail : 0)),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: compact ? 112 : 122,
          ),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final form = rows[index];
            final key = _cardKeys.putIfAbsent(form.id, GlobalKey.new);
            final card = _DexCard(
              key: key,
              form: form,
              compact: compact,
              onTap: () => form.children.isNotEmpty
                  ? _openChooser(form, key, compact)
                  : _openDetail(form),
            );
            return card;
          },
        ),
      ),
    );
  }

  Widget _filtersDrawer() {
    final width = math.min(320.0, MediaQuery.sizeOf(context).width * 0.88);
    final gens = DexData.species.map((s) => s.generation).toSet().toList()
      ..sort((a, b) => int.parse(a).compareTo(int.parse(b)));
    return Drawer(
      width: width,
      backgroundColor: kDexPanel,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: StatefulBuilder(
          builder: (context, setDrawer) {
            void update(VoidCallback change) {
              setState(change);
              setDrawer(() {});
            }

            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Filters',
                            style: TextStyle(
                                color: kDexCream,
                                fontSize: 18,
                                fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        tooltip: 'Close filters',
                        color: kDexCream,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView(
                      children: [
                        TextField(
                          controller: _search,
                          onChanged: (_) => update(() {}),
                          style: const TextStyle(color: Color(0xFFF1EDFF)),
                          cursorColor: kDexMint,
                          decoration: InputDecoration(
                            hintText: 'Name or number',
                            hintStyle: const TextStyle(color: kDexMuted),
                            isDense: true,
                            filled: true,
                            fillColor: Colors.black.withValues(alpha: 0.28),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: Color(0x47FFFADE)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: kDexMint, width: 2),
                            ),
                          ),
                        ),
                        _group('Generation', [
                          for (final gen in gens)
                            _Chip(
                              label: gen,
                              pressed: _gens.contains(gen),
                              onTap: () => update(() => _gens.contains(gen)
                                  ? _gens.remove(gen)
                                  : _gens.add(gen)),
                            ),
                        ]),
                        _group('Type', [
                          for (final type in kTypeOrder)
                            _TypeFilter(
                              type: type,
                              depth: _types.where((t) => t == type).length,
                              onTap: () => update(() => _cycleType(type)),
                            ),
                        ]),
                        _group('Sort', [
                          _Chip(
                            label: 'Number',
                            pressed: !_byName,
                            onTap: () => update(() => _byName = false),
                          ),
                          _Chip(
                            label: 'Name',
                            pressed: _byName,
                            onTap: () => update(() => _byName = true),
                          ),
                          _Chip(
                            label: _desc ? 'Z–A' : 'A–Z',
                            pressed: _desc,
                            onTap: () => update(() => _desc = !_desc),
                          ),
                        ]),
                      ],
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: _filtering ? () => update(_clear) : null,
                      style: TextButton.styleFrom(
                        foregroundColor: kDexMint,
                        disabledForegroundColor: const Color(0x59FFFADE),
                      ),
                      child: const Text('Clear',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _group(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ),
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
          child: Stack(
            children: [
              const Center(child: Icon(Icons.tune, color: kDexCream, size: 22)),
              if (active)
                Positioned(
                  top: 6,
                  right: 6,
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
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
      {required this.label, required this.pressed, required this.onTap});

  final String label;
  final bool pressed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: pressed ? kDexConfirm : Colors.black.withValues(alpha: 0.28),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: pressed ? kDexConfirmInk : kDexCream,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeFilter extends StatelessWidget {
  const _TypeFilter(
      {required this.type, required this.depth, required this.onTap});

  final PokemonType type;
  final int depth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = depth >= 2 ? '${typeName(type)} only' : typeName(type);
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: depth == 2 ? const Color(0x29F9F871) : Colors.transparent,
            border: depth == 0
                ? Border.all(color: Colors.transparent, width: 3)
                : Border.all(
                    color: depth == 2 ? kDexWarn : kDexConfirm, width: 3),
          ),
          child: typeIcon(type, 32),
        ),
      ),
    );
  }
}

class _DexCard extends StatelessWidget {
  const _DexCard({
    super.key,
    required this.form,
    required this.compact,
    this.onTap,
    this.anchored = false,
  });

  final DexForm form;
  final bool compact;
  final VoidCallback? onTap;
  final bool anchored;

  @override
  Widget build(BuildContext context) {
    final spriteSize = compact ? 72.0 : 96.0;
    final sprite = dexSprite(form.sprite(), spriteSize);
    final extra = form.children.length;
    return Material(
      color: anchored
          ? const Color(0xFF15162A)
          : Colors.black.withValues(alpha: 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: anchored
            ? const BorderSide(color: kDexMint, width: 2)
            : const BorderSide(color: Color(0x0AFFFFFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
          child: Row(
            children: [
              sprite,
              const SizedBox(width: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: box.maxWidth,
                      child: _identity(extra),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _identity(int extra) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            form.label,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: compact ? 16 : 20,
              height: 1.15,
            ),
          ),
        ),
        Text('#${form.numberLabel}',
            textAlign: TextAlign.center,
            style:
                const TextStyle(color: kDexMuted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            typeIcon(form.type1, compact ? 26 : 32),
            if (form.type2 != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('·',
                    style: TextStyle(
                        color: Colors.white, fontSize: 22, height: 1)),
              ),
              typeIcon(form.type2, compact ? 26 : 32),
            ],
          ],
        ),
        if (extra > 0)
          Text('▾ +$extra',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontStyle: FontStyle.italic,
                  fontSize: 13)),
      ],
    );
  }
}

class _FormChooser extends StatefulWidget {
  const _FormChooser({
    required this.form,
    required this.anchor,
    required this.card,
    required this.onPick,
  })  : inline = false,
        onHeight = null;

  const _FormChooser.inline({
    required this.form,
    required this.onPick,
    required this.onHeight,
  })  : inline = true,
        anchor = null,
        card = null;

  final DexForm form;
  final Rect? anchor;
  final Widget? card;
  final ValueChanged<DexForm> onPick;
  final bool inline;
  final ValueChanged<double>? onHeight;

  @override
  State<_FormChooser> createState() => _FormChooserState();
}

class _FormChooserState extends State<_FormChooser> {
  final Set<String> _expanded = {};

  @override
  Widget build(BuildContext context) {
    final forms = Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(widget.form, false),
          ..._rows(widget.form),
        ],
      ),
    );
    final panel = Material(
      color: kDexPanel,
      elevation: 16,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0x24FFFADE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: widget.inline
          ? forms
          : IntrinsicWidth(child: SingleChildScrollView(child: forms)),
    );
    if (widget.inline) {
      return _HeightReporter(onHeight: widget.onHeight!, child: panel);
    }
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.width <= 860;
    return Stack(
      children: [
        Positioned.fromRect(rect: widget.anchor!, child: widget.card!),
        CustomSingleChildLayout(
          delegate: _PopLayout(anchor: widget.anchor!, compact: compact),
          child: panel,
        ),
      ],
    );
  }

  List<Widget> _rows(DexForm form) {
    final out = <Widget>[];
    for (final child in form.children) {
      final branch = child.children.isNotEmpty;
      out.add(_row(child, branch));
      if (branch && _expanded.contains(child.id)) {
        out.add(Container(
          margin: const EdgeInsets.only(left: 16, bottom: 4),
          padding: const EdgeInsets.only(left: 8),
          decoration: const BoxDecoration(
            border:
                Border(left: BorderSide(color: Color(0x8087D6BC), width: 2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_row(child, false), ..._rows(child)],
          ),
        ));
      }
    }
    return out;
  }

  Widget _row(DexForm form, bool branch) {
    final open = branch && _expanded.contains(form.id);
    return Material(
      color: open ? const Color(0x1F87D6BC) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          if (!branch) return widget.onPick(form);
          setState(
              () => open ? _expanded.remove(form.id) : _expanded.add(form.id));
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                dexSprite(form.sprite(), 36),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(form.label,
                          style: const TextStyle(
                              color: kDexCream,
                              fontSize: 14,
                              height: 1.15,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        typeIcon(form.type1, 16),
                        if (form.type2 != null) ...[
                          const SizedBox(width: 2),
                          typeIcon(form.type2, 16),
                        ],
                      ]),
                    ],
                  ),
                ),
                if (branch) ...[
                  const SizedBox(width: 12),
                  Text(
                    '${open ? '▾' : '▸'} +${form.children.length}',
                    style: TextStyle(
                      color: open ? kDexWarn : kDexMint,
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChooserSpot {
  const _ChooserSpot({
    required this.cardTop,
    required this.cardBottom,
    required this.cardLeft,
    required this.spaceAbove,
    required this.spaceBelow,
    required this.extentAfter,
  });

  final double cardTop;
  final double cardBottom;
  final double cardLeft;
  final double spaceAbove;
  final double spaceBelow;
  final double extentAfter;
}

class _ChooserMenuDelegate extends SingleChildLayoutDelegate {
  _ChooserMenuDelegate({
    required this.position,
    required this.contentTop,
    required this.cardHeight,
    required this.viewTop,
    required this.cardLeft,
    required this.width,
    required this.above,
  });

  final ScrollPosition position;
  final double contentTop;
  final double cardHeight;
  final double viewTop;
  final double cardLeft;
  final double width;
  final bool above;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints.tightFor(width: width);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final cardTop = viewTop + (contentTop - position.pixels);
    final cardBottom = cardTop + cardHeight;
    final left = cardLeft
        .clamp(8.0, math.max(8.0, size.width - childSize.width - 8.0))
        .toDouble();
    final top = above ? cardTop - 8 - childSize.height : cardBottom + 8;
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_ChooserMenuDelegate oldDelegate) =>
      oldDelegate.position != position ||
      oldDelegate.contentTop != contentTop ||
      oldDelegate.cardHeight != cardHeight ||
      oldDelegate.viewTop != viewTop ||
      oldDelegate.cardLeft != cardLeft ||
      oldDelegate.width != width ||
      oldDelegate.above != above;
}

class _HeightReporter extends StatefulWidget {
  const _HeightReporter({required this.onHeight, required this.child});

  final ValueChanged<double> onHeight;
  final Widget child;

  @override
  State<_HeightReporter> createState() => _HeightReporterState();
}

class _HeightReporterState extends State<_HeightReporter> {
  double? _last;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = context.size?.height;
      if (height == null || height == _last) return;
      _last = height;
      widget.onHeight(height);
    });
    return widget.child;
  }
}

class _PopLayout extends SingleChildLayoutDelegate {
  _PopLayout({required this.anchor, required this.compact});

  final Rect anchor;
  final bool compact;
  static const gap = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final maxHeight = compact
        ? math.max(120.0, size.height - anchor.bottom - gap * 2)
        : math.min(size.height * 0.7, 420.0);
    return BoxConstraints(maxWidth: size.width - gap * 2, maxHeight: maxHeight);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final fitsRight = anchor.right + gap + childSize.width <= size.width - gap;
    final fitsLeft = anchor.left - gap - childSize.width >= gap;
    if (!compact && (fitsRight || fitsLeft)) {
      final left =
          fitsRight ? anchor.right + gap : anchor.left - childSize.width - gap;
      var top = anchor.top;
      if (top + childSize.height > size.height - gap) {
        top = math.max(gap, size.height - childSize.height - gap);
      }
      return Offset(left, top);
    }
    var left = anchor.left + (anchor.width - childSize.width) / 2;
    left = math.max(gap, math.min(left, size.width - childSize.width - gap));
    return Offset(left, anchor.bottom + gap);
  }

  @override
  bool shouldRelayout(_PopLayout oldDelegate) =>
      oldDelegate.anchor != anchor || oldDelegate.compact != compact;
}
