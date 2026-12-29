import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/components/pkm_warning_icon.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/models/preferences.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/utils/functions.dart';

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Applies [change] and saves it; a failed save is undone.
  Future<void> _change(VoidCallback change) async {
    final before = Preferences.fromJson(kPreferences.toJson());
    setState(change);
    try {
      await DataManager.savePreferences();
    } catch (error) {
      kPreferences = before;
      if (!mounted) return;
      setState(() {});
      showDexToast(context,
          "Couldn't save your change, so it was undone. (${errorText(error)})",
          kind: DexToastKind.error);
    }
  }

  void _setReveal(bool value) =>
      _change(() => kPreferences.revealUncaught = value);

  void _removeName(int index) =>
      _change(() => kPreferences.trainerNames.removeAt(index));

  void _addName() {
    _name.clear();
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x9E080812),
      builder: (dialogContext) => _NameDialog(
        controller: _name,
        onAdd: () {
          final name = _name.text.trim();
          final names = kPreferences.trainerNames;
          if (name.isEmpty || names.contains(name)) return;
          if (names.length >= 50) {
            showDexToast(context, 'You can keep up to 50 trainer names.');
            return;
          }
          _change(() => names.add(name));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = kPreferences.trainerNames;
    return Scaffold(
      backgroundColor: kDexNavy,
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
              'Settings',
              style: TextStyle(
                color: kDexCream,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
          ],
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
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  const Text(
                    'Trackers',
                    style: TextStyle(
                      color: kDexCream,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: Colors.black.withValues(alpha: 0.28),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0x14FFFFFF)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Display Uncaught on Trackers',
                              style: TextStyle(
                                color: kDexCream,
                                fontSize: 16,
                                height: 1.3,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch(
                            value: kPreferences.revealUncaught,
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
                            trackOutlineColor: const WidgetStatePropertyAll(
                              Color(0x47FFFADE),
                            ),
                            onChanged: _setReveal,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Your Trainer Names',
                    style: TextStyle(
                      color: kDexCream,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < names.length; i++)
                        _NameChip(
                          name: names[i],
                          onRemove: () => _removeName(i),
                        ),
                      _AddChip(onTap: _addName),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NameChip extends StatelessWidget {
  const _NameChip({required this.name, required this.onRemove});

  final String name;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0x24FFFADE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 2, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width - 96,
              ),
              child: Text(
                name,
                style: const TextStyle(
                  color: kDexCream,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Remove',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 16, color: kDexMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddChip extends StatelessWidget {
  const _AddChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x1F87D6BC),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: kDexMint),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 18, color: kDexMint),
              SizedBox(width: 4),
              Text(
                'Add name',
                style: TextStyle(
                  color: kDexMint,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NameDialog extends StatelessWidget {
  const _NameDialog({required this.controller, required this.onAdd});

  final TextEditingController controller;
  final VoidCallback onAdd;

  void _close(BuildContext context, {required bool save}) {
    if (save && controller.text != '') onAdd();
    controller.clear();
    Navigator.pop(context);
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
                  'Your Trainer Name',
                  style: TextStyle(
                    fontFamily: 'SigmarOne',
                    color: kDexCream,
                    fontSize: 24,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  cursorColor: kDexMint,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _close(context, save: true),
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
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
                      onPressed: () => _close(context, save: false),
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
                      onPressed: () => _close(context, save: true),
                      child: const Text(
                        'Add',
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
