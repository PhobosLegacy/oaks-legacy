import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/components/dex_icon_button.dart';
import 'package:oaks_legacy/components/pkm_warning_icon.dart';
import 'package:oaks_legacy/components/progress_bar.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/tracker/create_tracker.dart';
import 'package:oaks_legacy/tracker/tracker_list_screen.dart';
import 'package:oaks_legacy/utils/colors.dart';
import 'package:oaks_legacy/utils/functions.dart';
import 'package:oaks_legacy/utils/trackers_manager.dart';

class YourTrackersScreen extends StatefulWidget {
  const YourTrackersScreen({super.key});

  @override
  State<YourTrackersScreen> createState() => _YourTrackersScreenState();
}

class _YourTrackersScreenState extends State<YourTrackersScreen> {
  final TextEditingController _search = TextEditingController();
  List<TrackerSummary> _trackers = [];
  bool _loading = true;
  String? _error;
  String? _game;
  bool _onlyComplete = false;

  bool get _filtering =>
      _search.text.trim().isNotEmpty || _game != null || _onlyComplete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Reloads behind the list that is already on screen.
  Future<void> _load() async {
    setState(() {
      _loading = _trackers.isEmpty;
      _error = null;
    });
    try {
      final list = await getAllTrackers();
      if (!mounted) return;
      setState(() {
        _trackers = list;
        _loading = false;
        if (_game != null && !list.any((tracker) => tracker.game == _game)) {
          _game = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = errorText(error);
        _loading = false;
      });
    }
  }

  void _refresh() {
    _load();
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _game = null;
      _onlyComplete = false;
    });
  }

  void _open(Tracker tracker) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TrackerListScreen(
          callBackAction: _refresh,
          collection: tracker,
        ),
      ),
    );
  }

  Future<void> _openSaved(TrackerSummary summary) async {
    final navigator = Navigator.of(context);
    final toast = DexToast.of(context);
    navigator.push(dexBallLoadingRoute(label: 'Opening tracker'));
    await WidgetsBinding.instance.endOfFrame;
    try {
      final tracker = await getTracker(summary.id);
      navigator.pop();
      if (mounted) _open(tracker);
    } catch (error) {
      navigator.pop();
      toast.show(errorText(error), kind: DexToastKind.error);
    }
  }

  Future<void> _confirmDelete(TrackerSummary tracker) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x9E080812),
      builder: (dialogContext) => _DeleteDialog(name: tracker.name),
    );
    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context);
    final toast = DexToast.of(context);
    navigator.push(dexBallLoadingRoute(label: 'Deleting tracker'));
    await WidgetsBinding.instance.endOfFrame;
    try {
      await deleteTracker(tracker.id);
      navigator.pop();
      _refresh();
    } catch (error) {
      navigator.pop();
      toast.show(errorText(error), kind: DexToastKind.error);
    }
  }

  void _create() {
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x9E080812),
      builder: (dialogContext) {
        final height = MediaQuery.sizeOf(dialogContext).height;
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 560, maxHeight: height * 0.86),
            child: Material(
              color: kDexPanel,
              elevation: 16,
              shadowColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0x24FFFADE)),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 20),
                child: CreateTrackerScreen(
                  onTrackerCreation: (tracker, {required bool closeForm}) {
                    if (closeForm) Navigator.pop(dialogContext);
                    _open(tracker);
                    _refresh();
                  },
                  onClosed: _refresh,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown(_trackers);
    final games = _trackers.map((tracker) => tracker.game).toSet().toList()
      ..sort();
    return Scaffold(
      backgroundColor: kDexNavy,
      drawerScrimColor: const Color(0x9E080812),
      endDrawer: _filtersDrawer(games),
      appBar: AppBar(
        backgroundColor: kDexNavy,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kDexCream,
        elevation: 0,
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PkmWarningIcon(),
            Text(
              'Trackers',
              style: TextStyle(
                color: kDexCream,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
          ],
        ),
        actions: [
          Builder(
            builder: (context) => _FiltersButton(
              active: _filtering,
              onTap: () => Scaffold.of(context).openEndDrawer(),
            ),
          ),
          DexIconButton(
            icon: Icons.add,
            tooltip: 'New tracker',
            onTap: _create,
          ),
          const SizedBox(width: 4),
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
          _body(shown),
        ],
      ),
    );
  }

  Widget _body(List<TrackerSummary> shown) {
    if (_loading) {
      return const Center(child: DexSpinningBall(size: 64));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Error: $_error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kDexMuted, fontSize: 16),
          ),
        ),
      );
    }
    if (_trackers.isEmpty) {
      return const Center(
        child: Text(
          'No trackers available.',
          style: TextStyle(color: kDexMuted, fontSize: 18),
        ),
      );
    }
    if (shown.isEmpty) {
      return const Center(
        child: Text(
          'No trackers match.',
          style: TextStyle(color: kDexMuted, fontSize: 18),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 2 : 1;
        Widget card(TrackerSummary tracker, {required bool fill}) => _TrackerCard(
              tracker: tracker,
              percentage: tracker.percentage,
              fill: fill,
              onOpen: () => _openSaved(tracker),
              onDelete: () => _confirmDelete(tracker),
            );
        const padding = EdgeInsets.fromLTRB(16, 12, 16, 32);
        // One column: each card is as tall as its content.
        // Two columns: rows share a height that fits the tallest case
        // (two-line name and "Complete"), so little space is left over.
        final Widget list = columns == 1
            ? ListView.separated(
                padding: padding,
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    card(shown[index], fill: false),
              )
            : GridView.builder(
                padding: padding,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: (124 *
                          MediaQuery.textScalerOf(context).scale(1))
                      .clamp(124.0, 190.0),
                ),
                itemCount: shown.length,
                itemBuilder: (context, index) =>
                    card(shown[index], fill: true),
              );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: list,
          ),
        );
      },
    );
  }

  List<TrackerSummary> _shown(List<TrackerSummary> trackers) {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final tracker in trackers)
        if ((query.isEmpty || tracker.name.toLowerCase().contains(query)) &&
            (_game == null || tracker.game == _game) &&
            (!_onlyComplete || tracker.percentage >= 100))
          tracker,
    ];
  }

  Widget _filtersDrawer(List<String> games) {
    final width = math.min(320.0, MediaQuery.sizeOf(context).width * 0.88);
    return Drawer(
      width: width,
      backgroundColor: kDexPanel,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Color(0xFFF1EDFF)),
                cursorColor: kDexMint,
                decoration: InputDecoration(
                  hintText: 'Tracker name',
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
              const SizedBox(height: 16),
              const Text(
                'Game',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                initialValue: _game,
                dropdownColor: kDexPanel,
                iconEnabledColor: kDexCream,
                style: const TextStyle(
                  color: kDexCream,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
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
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text(
                      'All games',
                      style: TextStyle(
                        color: kDexCream,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (final game in games)
                    DropdownMenuItem<String?>(
                      value: game,
                      child: Text(
                        game,
                        style: const TextStyle(
                          color: kDexCream,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _game = value),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Only completed',
                      style: TextStyle(
                        color: kDexCream,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Switch(
                    value: _onlyComplete,
                    thumbColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? kDexNavy
                          : kDexCream,
                    ),
                    trackColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? kDexMint
                          : const Color(0x33FFFFFF),
                    ),
                    trackOutlineColor:
                        const WidgetStatePropertyAll(Color(0x47FFFADE)),
                    onChanged: (value) => setState(() => _onlyComplete = value),
                  ),
                ],
              ),
              const Spacer(),
              Center(
                child: TextButton(
                  onPressed: _filtering ? _clearFilters : null,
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
      ),
    );
  }
}

class _TrackerCard extends StatelessWidget {
  const _TrackerCard({
    required this.tracker,
    required this.percentage,
    required this.onOpen,
    required this.onDelete,
    this.fill = false,
  });

  final TrackerSummary tracker;
  final double percentage;

  /// In a fixed-height grid cell, push the progress bar to the bottom so
  /// bars line up across a row; otherwise size to the content.
  final bool fill;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  /// A finished tracker stays finished in this line when its dex grows.
  String? _status(bool complete) {
    final done = tracker.completedAt;
    if (complete) {
      return done == null ? 'Complete' : 'Complete · ${_day(done)}';
    }
    final parts = [
      if (done != null) 'Completed ${_day(done)}',
      if (tracker.added > 0)
        '${tracker.added} new Pokémon'
      else if (done != null)
        '${tracker.missing} missing now',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _day(DateTime date) =>
      DateFormat('d MMM y').format(date.toLocal());

  @override
  Widget build(BuildContext context) {
    final detail = [tracker.game, tracker.dex, tracker.type]
        .where((part) => part.trim().isNotEmpty)
        .join('  ');
    final complete = percentage >= 100;
    final status = _status(complete);
    return Material(
      color: complete
          ? const Color(0x14F9F871)
          : Colors.black.withValues(alpha: 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: complete ? kDexWarn : const Color(0x14FFFFFF),
          width: complete ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: onDelete,
        splashColor: const Color(0x4787D6BC),
        highlightColor: const Color(0x3387D6BC),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
          child: Column(
            mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (tracker.game == 'Custom') ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'images/custom_tracker.png',
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    dexNetworkImage(
                        Catalog.current.gameImage(tracker.game), 40),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tracker.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kDexCream,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            height: 1.2,
                          ),
                        ),
                        if (status != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: complete ? kDexWarn : kDexMint,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                        if (detail.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: kDexMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const Icon(Icons.close, color: kDexMuted, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (fill) const Spacer(),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ProgressBar(percentage: percentage),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteDialog extends StatelessWidget {
  const _DeleteDialog({required this.name});

  final String name;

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
                  'Delete Tracker',
                  style: TextStyle(
                    fontFamily: 'SigmarOne',
                    color: kDexCream,
                    fontSize: 24,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Remove $name?',
                  style: const TextStyle(
                    color: kDexCream,
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(foregroundColor: kDexCream),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: cErrorTextColor,
                        foregroundColor: kDexCream,
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(
                        'Delete',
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
