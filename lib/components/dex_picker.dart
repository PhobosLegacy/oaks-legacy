import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oaks_legacy/components/catch_card.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// Opens the shared list picker used by the Add-to-list sheet and the
/// tracker details screen. Resolves to the tapped choice, or null.
Future<DexChoice<T>?> showDexPicker<T>(
  BuildContext context, {
  required String title,
  required T current,
  required List<DexChoice<T>> choices,
  bool allowNew = false,
}) {
  return showDialog<DexChoice<T>>(
    context: context,
    barrierColor: const Color(0xB8080810),
    builder: (_) => DexPickerDialog<T>(
      title: title,
      current: current,
      choices: choices,
      allowNew: allowNew,
    ),
  );
}

String dexMethodIcon(CaptureMethod method) =>
    method.getMethodIcon();

/// Bundled assets live under `images/`; everything else is a storage URL.
Widget dexPickerIcon(String path, double size) {
  Widget fallback(_, __, ___) => SizedBox(width: size);
  return path.startsWith('images/')
      ? Image.asset(path, width: size, height: size, errorBuilder: fallback)
      : dexNetworkImage(path, size);
}

class DexChoice<T> {
  final T value;
  final Widget label;
  final String? image;
  DexChoice(this.value, this.label, {this.image});
}

class DexPickerDialog<T> extends StatefulWidget {
  const DexPickerDialog({
    super.key,
    required this.title,
    required this.current,
    required this.choices,
    required this.allowNew,
  });

  final String title;
  final T current;
  final List<DexChoice<T>> choices;
  final bool allowNew;

  @override
  State<DexPickerDialog<T>> createState() => _DexPickerDialogState<T>();
}

class _DexPickerDialogState<T> extends State<DexPickerDialog<T>> {
  final _newName = TextEditingController();

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  void _addTrainer() {
    final name = _newName.text.trim();
    if (name.isEmpty) return;
    final names = kPreferences.trainerNames;
    if (!names.contains(name) && names.length < 50) {
      names.add(name);
      // The Pokémon gets the name either way; only the suggestion is lost.
      DataManager.savePreferences().catchError((_) {
        names.remove(name);
      });
    }
    Navigator.pop(context, DexChoice<T>(name as T, Text(name)));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: kDexSheet,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: size.height * 0.8 > 640 ? 640 : size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title,
                        style: const TextStyle(
                            color: kDexCream,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: kDexCream),
                  ),
                ],
              ),
            ),
            if (widget.allowNew)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newName,
                        style: const TextStyle(color: Colors.white),
                        inputFormatters: [LengthLimitingTextInputFormatter(24)],
                        onSubmitted: (_) => _addTrainer(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'New trainer',
                          hintStyle: const TextStyle(color: Color(0x73FFFADE)),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.04),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0x2EFFFADE)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: kDexMint),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 42,
                      child: FilledButton(
                        onPressed: _addTrainer,
                        style: FilledButton.styleFrom(
                          backgroundColor: kDexCard,
                          foregroundColor: kDexCream,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                children: [
                  for (final choice in widget.choices)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Material(
                        color: choice.value == widget.current
                            ? const Color(0x2987D6BC)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(context, choice),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              child: Row(
                                children: [
                                  if (choice.image != null) ...[
                                    dexPickerIcon(choice.image!, 36),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: DefaultTextStyle(
                                      style: const TextStyle(
                                          color: kDexCream,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15),
                                      child: choice.label,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
