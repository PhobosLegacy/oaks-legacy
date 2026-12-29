import 'dart:math' as math;
import 'package:collection/collection.dart';

import 'package:flutter/material.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

class _EvoNode {
  _EvoNode(this.form, {this.gimmick = false, this.anchor});

  final DexForm form;
  final bool gimmick;

  /// Chain node whose column a form-only node is drawn in.
  final String? anchor;

  String get key => form.id;
  int get number => form.speciesNumber;
  String? get tag => form.tag;
  bool sameLine(_EvoNode other) => number == other.number && tag == other.tag;
}

class _EvoLink {
  _EvoLink(this.key, this.method);
  final String key;
  final String method;
}

class _EvolutionGraph {
  final Map<String, _EvoNode> meta = {};
  final Map<String, List<_EvoLink>> children = {};
  final Map<String, String> _parents = {};
  final List<String> roots = [];

  /// Forms of one species with this many different methods or fewer each get
  /// their own spot (Lycanroc). Above it only one is shown (Alcremie has 63).
  static const _maxBranches = 4;

  late final List<EvoEdge> _edges;
  late final String? _variant;

  /// A non-default form that is the only one able to Mega Evolve, such as
  /// Eternal Flower Floette. Gigantamax forms nested under Urshifu's styles
  /// stay on the species node.
  static bool _ownsMega(DexForm? form) =>
      form != null &&
      !form.isDefault &&
      !form.isGimmick &&
      form.children.any((c) => c.isGimmick && c.gimmickRank == 0);

  static Set<int> _connected(int start) {
    final seen = {start};
    final queue = [start];
    while (queue.isNotEmpty) {
      final number = queue.removeLast();
      for (final edge in DexData.edges) {
        final from = edge.from.speciesNumber;
        final to = edge.to.speciesNumber;
        if (from == number && seen.add(to)) queue.add(to);
        if (to == number && seen.add(from)) queue.add(from);
      }
    }
    return seen;
  }

  /// Name of the variant a form represents across its line, such as
  /// "Sandy Cloak" or "East Sea".
  static String? _variantOf(DexForm form) {
    if (form.isGimmick) return null;
    final formName = form.pokemon.formName.trim();
    if (formName.isNotEmpty) return formName;
    return form.isDefault ? null : form.short;
  }

  /// The form that stands for [active] in its line: itself, the form it is a
  /// variant of, or another one of its species that evolves.
  DexForm _startFor(DexForm active) {
    bool evolves(DexForm f) => _edges.any((e) => e.from == f || e.to == f);
    for (DexForm? f = active; f != null; f = f.parent) {
      if (f.tag == active.tag && evolves(f)) return f;
    }
    final forms = active.species.forms.where((f) => f.tag == active.tag);
    return forms.firstWhereOrNull(evolves) ??
        forms.firstWhereOrNull((f) => !f.isGimmick && !_ownsMega(f)) ??
        active;
  }

  DexForm _pick(Iterable<DexForm> options) =>
      options.firstWhereOrNull((f) => meta.containsKey(f.id)) ??
      options.firstWhereOrNull((f) => _variantOf(f) == _variant) ??
      options.firstWhereOrNull((f) => f.isDefault) ??
      options.first;

  void _visit(DexForm form) {
    if (meta.containsKey(form.id)) return;
    meta[form.id] = _EvoNode(form);
    children[form.id] = [];

    final incoming = _edges.where((e) => e.to == form).map((e) => e.from);
    if (incoming.isNotEmpty && !incoming.any((f) => meta.containsKey(f.id))) {
      _visit(_pick(incoming));
    }

    final bySpecies = groupBy(_edges.where((e) => e.from == form),
        (e) => (e.to.speciesNumber, e.to.tag));
    for (final edges in bySpecies.values) {
      var groups = groupBy(edges, (e) => e.methods.join('|')).values;
      if (groups.length > _maxBranches) groups = [edges];
      for (final group in groups) {
        final to = _pick(group.map((e) => e.to));
        if (!_parents.containsKey(to.id)) {
          _parents[to.id] = form.id;
          final edge = group.firstWhere((e) => e.to == to);
          children[form.id]!.add(_EvoLink(to.id, edge.methods.join(' or ')));
        }
        _visit(to);
      }
    }
  }

  _EvolutionGraph(DexForm active) {
    final numbers = _connected(active.speciesNumber);
    _edges = DexData.edges
        .where((e) => numbers.contains(e.from.speciesNumber))
        .toList();
    _variant = _variantOf(active);
    _visit(_startFor(active));

    // The other lines of the same species, such as Alolan Meowth's.
    for (final edge in _edges) {
      bool same(DexForm f) =>
          f.speciesNumber == edge.from.speciesNumber && f.tag == edge.from.tag;
      if (meta.values.any((n) => same(n.form))) continue;
      _visit(_pick(_edges.map((e) => e.from).where(same)));
    }

    final chain = meta.values.toList();
    for (final node in chain) {
      for (final f in node.form.species.forms) {
        if (f.tag != node.tag || !_ownsMega(f) || meta.containsKey(f.id)) {
          continue;
        }
        meta[f.id] = _EvoNode(f, anchor: node.key);
        children[f.id] = [];
      }
    }

    for (final node in meta.values.toList()) {
      // A Mega or Gigantamax goes on the form it belongs to, or on the first
      // one shown for its species.
      final isFirst = node == chain.firstWhereOrNull((n) => n.sameLine(node));
      final gimmicks = node.form.species.forms
          .where((f) =>
              f.isGimmick &&
              f.tag == node.tag &&
              (f.parent == node.form ||
                  (isFirst && !meta.containsKey(f.parent?.id))))
          .sorted((a, b) => a.gimmickRank != b.gimmickRank
              ? a.gimmickRank - b.gimmickRank
              : a.label.compareTo(b.label));
      for (final f in gimmicks) {
        if (meta.containsKey(f.id)) continue;
        meta[f.id] = _EvoNode(f, gimmick: true);
        children[f.id] = [];
        children[node.key]!.add(_EvoLink(f.id, ''));
        _parents[f.id] = node.key;
      }
    }

    // Plain before regional, then dex order; Megas and Gigantamax last.
    int order(_EvoNode a, _EvoNode b) {
      final byKind = (a.gimmick ? 1 : 0) - (b.gimmick ? 1 : 0);
      if (byKind != 0 || a.gimmick) return byKind;
      final byTag = (a.tag != null ? 1 : 0) - (b.tag != null ? 1 : 0);
      if (byTag != 0) return byTag;
      final byNumber = a.number - b.number;
      if (byNumber != 0) return byNumber;
      final forms = a.form.species.forms;
      return forms.indexOf(a.form) - forms.indexOf(b.form);
    }

    for (final list in children.values) {
      mergeSort(list, compare: (a, b) => order(meta[a.key]!, meta[b.key]!));
    }

    roots.addAll(meta.keys.where((k) => !_parents.containsKey(k)));
    mergeSort(roots, compare: (a, b) {
      final left = meta[a]!;
      final right = meta[b]!;
      final anchored =
          (left.anchor != null ? 1 : 0) - (right.anchor != null ? 1 : 0);
      if (anchored != 0) return anchored;
      final diff = left.number - right.number;
      return diff != 0 ? diff : (left.tag ?? '').compareTo(right.tag ?? '');
    });
  }

  /// The spot to highlight for [active].
  String? currentKey(DexForm active) {
    if (meta.containsKey(active.id)) return active.id;
    if (active.isGimmick) return null;
    return meta.values
        .firstWhereOrNull((n) =>
            !n.gimmick &&
            n.number == active.speciesNumber &&
            n.tag == active.tag)
        ?.key;
  }

  String nameOf(_EvoNode node) {
    final form = node.form;
    if (node.gimmick) return form.short;
    final formName = form.pokemon.formName.trim();
    final several = meta.values
            .where((n) => !n.gimmick && n.sameLine(node))
            .length >
        1;
    return several && form.isDefault && formName.isNotEmpty
        ? '${form.label} ($formName)'
        : form.label;
  }
}

class EvolutionLine extends StatelessWidget {
  const EvolutionLine({
    super.key,
    required this.active,
    required this.shiny,
    required this.gender,
    required this.onOpen,
  });

  final DexForm active;
  final bool shiny;
  final SpriteGender gender;
  final ValueChanged<DexForm> onOpen;

  static const _column = 130.0;
  static const _dot = 78.0;

  static const _nameStyle = TextStyle(
      color: Colors.white,
      fontSize: 12,
      height: 1.15,
      fontWeight: FontWeight.w700);
  static const _methodStyle = TextStyle(
      color: kDexMuted, fontSize: 11, fontStyle: FontStyle.italic);

  static double _textHeight(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
          text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: _dot + 30);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  static bool hasLine(DexForm active) =>
      _EvolutionGraph(active).meta.length >= 2;

  @override
  Widget build(BuildContext context) {
    final graph = _EvolutionGraph(active);
    final row = <String, double>{};
    final depth = <String, int>{};
    final parentOf = <String, String?>{};
    final methodOf = <String, String>{};
    var slot = 0;

    void walk(String key, int level, String? parent, String method) {
      depth[key] = level;
      parentOf[key] = parent;
      methodOf[key] = method;
      final kids = graph.children[key] ?? [];
      if (kids.isEmpty) {
        row[key] = slot.toDouble();
        slot += 1;
        return;
      }
      for (final kid in kids) {
        walk(kid.key, level + 1, key, kid.method);
      }
      row[key] =
          kids.fold<double>(0, (sum, kid) => sum + row[kid.key]!) / kids.length;
    }

    for (final root in graph.roots) {
      final anchor = graph.meta[root]!.anchor;
      walk(root, anchor != null ? depth[anchor] ?? 0 : 0, null, '');
    }

    final maxRow = row.values.fold<double>(0, math.max);
    final maxDepth = depth.values.fold<int>(0, math.max);
    final width = maxDepth * _column + _dot;
    // Some methods need several lines, so rows are as tall as the longest.
    final caption = graph.meta.values
        .map((node) =>
            _textHeight(context, graph.nameOf(node), _nameStyle) +
            ((methodOf[node.key] ?? '').isEmpty
                ? 0
                : _textHeight(context, methodOf[node.key]!, _methodStyle)))
        .fold<double>(0, math.max);
    final pitch = _dot + caption + 18;
    final height = maxRow * pitch + _dot + caption + 12;

    Offset origin(String key) =>
        Offset(depth[key]! * _column, row[key]! * pitch);

    final currentKey = graph.currentKey(active);
    final cards = <Widget>[];
    for (final key in graph.meta.keys) {
      final node = graph.meta[key]!;
      final name = graph.nameOf(node);
      final method = methodOf[key] ?? '';
      final at = origin(key);
      cards.add(Positioned(
        left: at.dx - 15,
        top: at.dy,
        width: _dot + 30,
        child: Column(
          children: [
            _dotWidget(node, key == currentKey),
            const SizedBox(height: 4),
            Text(name,
                textAlign: TextAlign.center,
                style: _nameStyle),
            if (method.isNotEmpty)
              Text(method,
                  textAlign: TextAlign.center,
                  style: _methodStyle),
          ],
        ),
      ));
    }

    final groups = <String, List<String>>{};
    for (final key in graph.meta.keys) {
      final parent = parentOf[key];
      if (parent == null) continue;
      groups.putIfAbsent(parent, () => []).add(key);
    }
    final wires = <List<Offset>>[];
    groups.forEach((parentKey, kids) {
      final p = origin(parentKey);
      final x1 = p.dx + _dot;
      final y1 = p.dy + _dot / 2;
      final points =
          kids.map((k) => origin(k) + const Offset(0, _dot / 2)).toList();
      if (points.length == 1) {
        wires.add([Offset(x1, y1), Offset(points[0].dx, y1)]);
        return;
      }
      final mid = x1 + (points[0].dx - x1) / 2;
      final top = points.map((p) => p.dy).reduce(math.min);
      final bottom = points.map((p) => p.dy).reduce(math.max);
      wires.add([Offset(x1, y1), Offset(mid, y1)]);
      wires.add([Offset(mid, top), Offset(mid, bottom)]);
      for (final point in points) {
        wires.add([Offset(mid, point.dy), point]);
      }
    });

    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: math.max(0, box.maxWidth - 16)),
          child: Center(
            child: SizedBox(
              width: width + 30,
              height: height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    left: 15,
                    child: CustomPaint(painter: _WirePainter(wires)),
                  ),
                  Positioned.fill(
                    left: 15,
                    child: Stack(clipBehavior: Clip.none, children: cards),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dotWidget(_EvoNode node, bool current) {
    final decoration = BoxDecoration(
      shape: BoxShape.circle,
      color: current ? kDexConfirmInk : const Color(0x0AFFFFFF),
      border: Border.all(
        color: current ? kDexMint : const Color(0x73FFFADE),
        width: current ? 2 : 1.5,
      ),
    );
    return GestureDetector(
      onTap: () => onOpen(node.form),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          width: _dot,
          height: _dot,
          decoration: decoration,
          alignment: Alignment.center,
          child: dexNetworkImage(node.form.sprite(shiny: shiny, gender: gender), 64),
        ),
      ),
    );
  }
}

class _WirePainter extends CustomPainter {
  _WirePainter(this.wires);

  final List<List<Offset>> wires;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xB3FFFADE)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final wire in wires) {
      canvas.drawLine(wire[0], wire[1], paint);
    }
  }

  @override
  bool shouldRepaint(_WirePainter oldDelegate) => oldDelegate.wires != wires;
}
