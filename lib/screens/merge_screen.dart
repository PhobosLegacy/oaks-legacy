import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/data_store.dart';
import 'package:oaks_legacy/data/server_store.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/utils/functions.dart';

/// Offers to copy this device's trackers and lists into the account. Shown
/// after signing in ([onlyIfNeeded]) and from the account panel.
Future<void> openMerge(BuildContext context, {bool onlyIfNeeded = false}) async {
  final account = DataManager.account;
  if (account == null) return;
  final navigator = Navigator.of(context);
  final toast = DexToast.of(context);
  final List<OpenedList> lists;
  final List<String> names;
  try {
    lists = await DataManager.device.export();
    names = [
      for (final name in (await DataManager.device.preferences()).trainerNames)
        if (!kPreferences.trainerNames.contains(name)) name
    ];
  } catch (error) {
    toast.show(errorText(error), kind: DexToastKind.error);
    return;
  }
  if (lists.isEmpty && names.isEmpty) {
    if (!onlyIfNeeded) toast.show('There is nothing on this device to add.');
    return;
  }
  if (onlyIfNeeded && names.isEmpty) {
    try {
      // Nobody has to look at data they added the last time they signed in.
      final plans = await account.previewMerge(lists);
      if (plans.every(_changesNothing)) return;
    } catch (_) {
      // The screen shows the problem and can try again.
    }
  }
  await navigator.push(MaterialPageRoute<void>(
    builder: (_) =>
        MergeScreen(account: account, lists: lists, trainerNames: names),
  ));
}

bool _changesNothing(MergePlan plan) =>
    plan.action != 'create' && plan.add == 0 && plan.update == 0;

/// Shows what would change, list by list, before anything is copied.
class MergeScreen extends StatefulWidget {
  const MergeScreen({
    super.key,
    required this.account,
    required this.lists,
    required this.trainerNames,
  });

  final ServerStore account;
  final List<OpenedList> lists;
  final List<String> trainerNames;

  @override
  State<MergeScreen> createState() => _MergeScreenState();
}

class _MergeScreenState extends State<MergeScreen> {
  /// The person's choices: "new" or "skip" per list. Without one, the
  /// server's suggestion is used.
  final Map<String, String> _into = {};
  final Set<String> _keepDevice = {};

  /// The suggestion of the first preview, to be able to go back to it.
  final Map<String, MergePlan> _suggested = {};
  Map<String, MergePlan>? _plans;
  Object? _error;
  bool _busy = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _preview();
  }

  Future<void> _preview() async {
    final request = ++_request;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final plans = await widget.account
          .previewMerge(widget.lists, into: _into, keepDevice: _keepDevice);
      if (!mounted || request != _request) return;
      setState(() {
        _busy = false;
        _plans = {for (final plan in plans) plan.id: plan};
        for (final plan in plans) {
          if (_into[plan.id] == null) _suggested[plan.id] ??= plan;
        }
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  void _choose(VoidCallback change) {
    change();
    _preview();
  }

  Future<void> _merge() async {
    final navigator = Navigator.of(context);
    final toast = DexToast.of(context);
    setState(() => _busy = true);
    try {
      await widget.account.merge(widget.lists, widget.trainerNames,
          into: _into, keepDevice: _keepDevice);
      await DataManager.reload();
    } catch (error) {
      toast.show("Nothing was added. (${errorText(error)})",
          kind: DexToastKind.error);
      if (mounted) _preview();
      return;
    }
    navigator.pop();
    toast.show("This device's data is now in your account.",
        kind: DexToastKind.success);
  }

  bool get _nothingToDo =>
      widget.trainerNames.isEmpty &&
      (_plans?.values.every(_changesNothing) ?? true);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy || _plans == null,
      child: Scaffold(
        backgroundColor: kDexNavy,
        appBar: AppBar(
          backgroundColor: kDexNavy,
          surfaceTintColor: Colors.transparent,
          foregroundColor: kDexCream,
          elevation: 0,
          centerTitle: true,
          title: const Text("Add this device's data",
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
        ),
        body: _plans == null ? _waiting() : _review(),
      ),
    );
  }

  Widget _waiting() {
    return Center(
      child: _error == null
          ? const DexSpinningBall(size: 64)
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorText(_error!),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: kDexCream, fontSize: 16)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _preview,
                    style: _confirmStyle,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
    );
  }

  static final _confirmStyle = FilledButton.styleFrom(
      backgroundColor: kDexConfirm,
      foregroundColor: kDexConfirmInk,
      minimumSize: const Size(140, 46));

  Widget _review() {
    return Column(
      children: [
        SizedBox(
          height: 3,
          child: _busy
              ? const LinearProgressIndicator(
                  color: kDexMint, backgroundColor: Colors.transparent)
              : null,
        ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'These are saved on this device. Choose what to copy to '
                    'your account. Nothing is removed from this device.',
                    style: TextStyle(color: kDexMuted, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  for (final list in widget.lists) _card(list),
                  if (widget.trainerNames.isNotEmpty)
                    _box([
                      _heading('Trainer names'),
                      _text(widget.trainerNames.join(', ')),
                    ]),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null) ...[
                  Text(errorText(_error!),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFFF8A80))),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.maybePop(context),
                      style: TextButton.styleFrom(foregroundColor: kDexCream),
                      child: Text(_nothingToDo ? 'Close' : 'Not now',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    if (_error != null)
                      FilledButton(
                          onPressed: _preview,
                          style: _confirmStyle,
                          child: const Text('Try again'))
                    else
                      FilledButton(
                        onPressed: _busy || _nothingToDo ? null : _merge,
                        style: _confirmStyle,
                        child: Text(
                            _nothingToDo
                                ? 'Nothing to add'
                                : 'Add to my account',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _box(List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x14FFFFFF)),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _heading(String text) => Text(text,
      style: const TextStyle(
          color: kDexCream, fontSize: 16, fontWeight: FontWeight.w800));

  Widget _text(String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: const TextStyle(color: kDexMuted)),
      );

  Widget _choice(String label, bool on, VoidCallback change) => ChoiceChip(
        label: Text(label, overflow: TextOverflow.ellipsis),
        selected: on,
        showCheckmark: false,
        onSelected: (_) {
          if (!_busy && !on) _choose(change);
        },
        backgroundColor: kDexNavy,
        selectedColor: kDexMint,
        labelStyle: TextStyle(
            color: on ? kDexNavy : kDexCream, fontWeight: FontWeight.w700),
        side: const BorderSide(color: Color(0x47FFFADE)),
      );

  Widget _card(OpenedList list) {
    final info = list.info;
    final plan = _plans![info.id]!;
    final suggested = _suggested[info.id];
    final summary = TrackerSummary(info, total: 0, added: 0);
    final skipped = _into[info.id] == 'skip';
    // Merging into the same tracker again has no "keep separate".
    final canSeparate = suggested?.reason == 'same_dex';
    return _box([
      _heading(info.kind.isPersonal ? info.kind.label : info.name),
      if (!info.kind.isPersonal)
        _text(summary.isCustom
            ? 'Custom tracker'
            : '${summary.game}  ${summary.dex}  ${summary.type}'),
      _text(_outcome(info, plan)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _choice(
              canSeparate ? 'Merge into ${suggested!.into}' : 'Add',
              _into[info.id] == null,
              () => _into.remove(info.id)),
          if (canSeparate)
            _choice('Keep separate', _into[info.id] == 'new',
                () => _into[info.id] = 'new'),
          _choice('Skip', skipped, () => _into[info.id] = 'skip'),
        ],
      ),
      if (plan.conflicts > 0) ...[
        const SizedBox(height: 10),
        _text('${plan.conflicts} Pokémon ${plan.conflicts == 1 ? 'has' : 'have'} '
            'different details in your account. Which ones do you want?'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _choice("My account's", !_keepDevice.contains(info.id),
                () => _keepDevice.remove(info.id)),
            _choice("This device's", _keepDevice.contains(info.id),
                () => _keepDevice.add(info.id)),
          ],
        ),
      ],
    ]);
  }

  String _outcome(ListInfo info, MergePlan plan) {
    if (plan.action == 'skip') return 'Stays on this device only.';
    if (plan.action == 'create') {
      return plan.add == 0
          ? 'New tracker in your account, still empty.'
          : 'New tracker in your account with ${plan.add} logged Pokémon.';
    }
    final into = info.kind.isPersonal
        ? 'your ${info.kind.label} list'
        : 'your tracker "${plan.into}"';
    final parts = [
      if (plan.add > 0) '${plan.add} new',
      if (plan.update > 0) '${plan.update} updated',
    ];
    return parts.isEmpty
        ? 'Nothing new for $into.'
        : 'Into $into: ${parts.join(', ')}.';
  }
}
