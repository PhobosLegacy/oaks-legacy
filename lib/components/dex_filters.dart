import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// Shared pieces of the filter drawers (Pokédex list, tracker list):
/// the drawer shell, groups, chips, type circles, search, switches and
/// action buttons.

/// The right-hand filters drawer: title, close button, scrolling content
/// and a Clear button pinned at the bottom.
class DexFiltersDrawer extends StatelessWidget {
  const DexFiltersDrawer({
    super.key,
    required this.children,
    required this.onClear,
    this.title = 'Filters',
  });

  final List<Widget> children;

  /// Null disables Clear (nothing to clear).
  final VoidCallback? onClear;
  final String title;

  @override
  Widget build(BuildContext context) {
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
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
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
              Expanded(child: ListView(children: children)),
              Center(
                child: TextButton(
                  onPressed: onClear,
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
        ),
      ),
    );
  }
}

/// A titled block of filter chips.
Widget dexFilterGroup(String title, List<Widget> children) {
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

/// The drawer's search box.
class DexSearchField extends StatelessWidget {
  const DexSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint = 'Name or number',
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(color: Color(0xFFF1EDFF)),
      cursorColor: kDexMint,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: kDexMuted),
        isDense: true,
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.28),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        prefixIcon: const Icon(Icons.search, color: kDexMuted, size: 20),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 20),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close, color: kDexMuted, size: 18),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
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
    );
  }
}

/// A full-width on/off row, styled like the Trackers screen's switch.
class DexFilterSwitch extends StatelessWidget {
  const DexFilterSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: kDexCream,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  if (hint != null)
                    Text(hint!,
                        style:
                            const TextStyle(color: kDexMuted, fontSize: 12)),
                ],
              ),
            ),
            Switch(
              value: value,
              thumbColor: WidgetStateProperty.resolveWith((states) =>
                  states.contains(WidgetState.selected) ? kDexNavy : kDexCream),
              trackColor: WidgetStateProperty.resolveWith((states) =>
                  states.contains(WidgetState.selected)
                      ? kDexMint
                      : const Color(0x33FFFFFF)),
              trackOutlineColor:
                  const WidgetStatePropertyAll(Color(0x47FFFADE)),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// A full-width secondary action inside a drawer (e.g. Export).
class DexDrawerAction extends StatelessWidget {
  const DexDrawerAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.hint,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: enabled ? kDexMint : kDexMuted, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            color: enabled ? kDexCream : kDexMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w800)),
                    if (hint != null)
                      Text(hint!,
                          style: const TextStyle(
                              color: kDexMuted, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DexFiltersButton extends StatelessWidget {
  const DexFiltersButton({super.key, required this.active, required this.onTap});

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

class DexFilterChip extends StatelessWidget {
  const DexFilterChip(
      {super.key,
      required this.label, required this.pressed, required this.onTap});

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

class DexTypeFilter extends StatelessWidget {
  const DexTypeFilter(
      {super.key,
      required this.type, required this.depth, required this.onTap});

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

