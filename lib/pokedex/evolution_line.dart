import 'dart:math' as math;
import 'package:collection/collection.dart';

import 'package:flutter/material.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

class _EvoNode {
  final String key;
  final int number;
  final String? tag;
  final DexForm? form;
  final bool placeholder;
  final bool gimmick;
  final String? label;

  /// Chain node whose column a form-only node is drawn in.
  final String? anchor;

  _EvoNode({
    required this.key,
    required this.number,
    required this.tag,
    required this.form,
    this.placeholder = false,
    this.gimmick = false,
    this.label,
    this.anchor,
  });
}

class _EvoLink {
  final String key;
  String method;
  _EvoLink(this.key, this.method);
}

class _EvolutionGraph {
  final Map<String, _EvoNode> meta = {};
  final Map<String, List<_EvoLink>> children = {};
  final List<String> roots = [];

  static String _nodeKey(int number, String? tag) => '$number:${tag ?? ''}';

  static String formKey(DexForm form) => 'form:${form.id}';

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
      final number = queue.removeAt(0);
      for (final edge in DexData.edges) {
        if (edge.from != number && edge.to != number) continue;
        final other = edge.from == number ? edge.to : edge.from;
        if (!DexData.byNumber.containsKey(other) || seen.contains(other)) {
          continue;
        }
        seen.add(other);
        queue.add(other);
      }
    }
    return seen;
  }

  /// Name of the variant a form represents across its line, such as
  /// "Sandy Cloak" or "East Sea". Some forms keep it in `name` instead of
  /// `formName`.
  static String? _variant(DexForm form) {
    if (form.isGimmick) return null;
    final formName = form.pokemon.formName.trim();
    if (formName.isNotEmpty) return formName;
    return form.isDefault ? null : form.short;
  }

  static DexForm? _chainForm(int number, String? tag, String? variant) {
    final species = DexData.byNumber[number];
    if (species == null) return null;
    final match = variant == null
        ? null
        : species.forms.firstWhereOrNull(
            (f) => f.tag == tag && !_ownsMega(f) && _variant(f) == variant);
    if (match != null) return match;
    if (tag == null) return species.base;
    return species.forms
            .firstWhereOrNull((f) => f.tag == tag && !f.isGimmick) ??
        species.forms.firstWhereOrNull((f) => f.tag == tag) ??
        species.base;
  }

  _EvolutionGraph(DexForm active) {
    final numbers = _connected(active.speciesNumber);
    final related = DexData.edges
        .where((e) => numbers.contains(e.from) && numbers.contains(e.to))
        .toList();
    final parents = <String, String>{};
    final variants = <int, String?>{active.speciesNumber: _variant(active)};
    final pending = [active.speciesNumber];
    while (pending.isNotEmpty) {
      final number = pending.removeAt(0);
      final variant = variants[number];
      for (final edge in related) {
        if (edge.from == number && !variants.containsKey(edge.to)) {
          variants[edge.to] = edge.forms[variant] ?? variant;
          pending.add(edge.to);
        } else if (edge.to == number && !variants.containsKey(edge.from)) {
          variants[edge.from] = edge.forms.entries
                  .firstWhereOrNull((e) => e.value == variant)
                  ?.key ??
              variant;
          pending.add(edge.from);
        }
      }
    }

    String ensure(int number, String? tag) {
      final key = _nodeKey(number, tag);
      meta.putIfAbsent(key, () {
        children[key] = [];
        return _EvoNode(
            key: key,
            number: number,
            tag: tag,
            form: _chainForm(number, tag, variants[number]));
      });
      return key;
    }

    if (related.isEmpty) ensure(active.speciesNumber, active.tag);
    for (final edge in related) {
      final from = ensure(edge.from, edge.fromTag);
      final to = ensure(edge.to, edge.toTag);
      final list = children[from]!;
      final existing = list.firstWhereOrNull((l) => l.key == to);
      if (existing != null) {
        if (edge.method.isNotEmpty && !existing.method.contains(edge.method)) {
          existing.method += ' or ${edge.method}';
        }
      } else {
        list.add(_EvoLink(to, edge.method));
        parents.putIfAbsent(to, () => from);
      }
    }
    for (final list in children.values) {
      list.sort((a, b) {
        final left = meta[a.key]!;
        final right = meta[b.key]!;
        final tagOrder =
            (left.tag != null ? 1 : 0) - (right.tag != null ? 1 : 0);
        return tagOrder != 0 ? tagOrder : left.number - right.number;
      });
    }

    for (final key in meta.keys.toList()) {
      final node = meta[key]!;
      for (final f in DexData.byNumber[node.number]?.forms ?? <DexForm>[]) {
        if (f.tag != node.tag || !_ownsMega(f)) continue;
        meta[formKey(f)] = _EvoNode(
            key: formKey(f),
            number: f.speciesNumber,
            tag: f.tag,
            form: f,
            anchor: key);
        children[formKey(f)] = [];
      }
    }

    for (final key in meta.keys.toList()) {
      final node = meta[key]!;
      if (node.gimmick || node.placeholder) continue;
      final species = DexData.byNumber[node.number];
      final gimmicks = (node.anchor != null
              ? node.form!.children.where((f) => f.isGimmick)
              : (species?.forms ?? []).where((f) =>
                  f.tag == node.tag && f.isGimmick && !_ownsMega(f.parent)))
          .toList()
        ..sort((a, b) => a.gimmickRank != b.gimmickRank
            ? a.gimmickRank - b.gimmickRank
            : a.label.compareTo(b.label));
      final slots = <_EvoNode>[
        for (final f in gimmicks)
          _EvoNode(
              key: 'gimmick:${f.id}',
              number: f.speciesNumber,
              tag: f.tag,
              form: f,
              gimmick: true),
      ];
      if (slots.isEmpty && node.number == 26 && node.tag == null) {
        for (final label in ['Mega X', 'Mega Y']) {
          slots.add(_EvoNode(
              key: 'mock:$key:$label',
              number: 26,
              tag: null,
              form: null,
              placeholder: true,
              gimmick: true,
              label: label));
        }
      }
      for (final slot in slots) {
        meta[slot.key] = slot;
        children[slot.key] = [];
        children[key]!.add(_EvoLink(slot.key, ''));
        parents[slot.key] = key;
      }
    }

    roots.addAll(meta.keys.where((k) => !parents.containsKey(k)));
    roots.sort((a, b) {
      final anchored =
          (meta[a]!.anchor != null ? 1 : 0) - (meta[b]!.anchor != null ? 1 : 0);
      if (anchored != 0) return anchored;
      final diff = meta[a]!.number - meta[b]!.number;
      return diff != 0
          ? diff
          : (meta[a]!.tag ?? '').compareTo(meta[b]!.tag ?? '');
    });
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

  static const _pitch = 164.0;
  static const _column = 130.0;
  static const _dot = 78.0;

  /// Room under each sprite for a two-line name and a two-line method.
  static const _caption = 76.0;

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
    final height = maxRow * _pitch + _dot + _caption;

    Offset origin(String key) =>
        Offset(depth[key]! * _column, row[key]! * _pitch);

    final activeOwnNode =
        graph.meta.containsKey(_EvolutionGraph.formKey(active));
    final cards = <Widget>[];
    for (final key in graph.meta.keys) {
      final node = graph.meta[key]!;
      final form = node.form;
      final current = form != null &&
          (node.gimmick || node.anchor != null
              ? form.id == active.id
              : active.speciesNumber == node.number &&
                  active.tag == node.tag &&
                  !active.isGimmick &&
                  !activeOwnNode);
      final name = node.placeholder
          ? node.label!
          : (node.gimmick ? form!.short : form!.label);
      final method = methodOf[key] ?? '';
      final at = origin(key);
      cards.add(Positioned(
        left: at.dx - 15,
        top: at.dy,
        width: _dot + 30,
        child: Column(
          children: [
            _dotWidget(node, current),
            const SizedBox(height: 4),
            Text(name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    height: 1.15,
                    fontWeight: FontWeight.w700)),
            if (method.isNotEmpty)
              Text(method,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: kDexMuted,
                      fontSize: 11,
                      fontStyle: FontStyle.italic)),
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
    if (node.placeholder) {
      return Tooltip(
        message: 'Placeholder, not in the current data',
        child: Container(
          width: _dot,
          height: _dot,
          decoration: decoration,
          alignment: Alignment.center,
          child:
              const Text('+', style: TextStyle(color: kDexMuted, fontSize: 22)),
        ),
      );
    }
    return GestureDetector(
      onTap: () => onOpen(node.form!),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          width: _dot,
          height: _dot,
          decoration: decoration,
          alignment: Alignment.center,
          child: dexSprite(node.form!.sprite(shiny: shiny, gender: gender), 64),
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
