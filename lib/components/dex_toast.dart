import 'dart:async';

import 'package:flutter/material.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

enum DexToastKind { info, success, error }

/// App-styled toasts shown in the root overlay.
///
/// Info and success toasts hide on their own after [duration]; errors stay
/// until closed. Only one toast shows at a time: a new one replaces it.
///
/// When the calling widget is about to close (e.g. a dialog that pops right
/// after saving), grab the toaster first and show afterwards:
///
/// ```dart
/// final toast = DexToast.of(context);
/// Navigator.pop(context);
/// toast.show('Saved.');
/// ```
class DexToast {
  DexToast.of(BuildContext context)
      : _overlay = Overlay.of(context, rootOverlay: true);

  final OverlayState _overlay;

  static OverlayEntry? _current;
  static GlobalKey<_ToastViewState>? _currentKey;

  void show(
    String message, {
    DexToastKind kind = DexToastKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    _dismissCurrent(immediately: true);
    final key = GlobalKey<_ToastViewState>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastView(
        key: key,
        message: message,
        kind: kind,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: kind == DexToastKind.error
            ? null
            : duration ??
                (actionLabel != null
                    ? const Duration(seconds: 5)
                    : const Duration(milliseconds: 2800)),
        onGone: () {
          entry.remove();
          if (identical(_current, entry)) {
            _current = null;
            _currentKey = null;
          }
        },
      ),
    );
    _current = entry;
    _currentKey = key;
    _overlay.insert(entry);
  }

  static void _dismissCurrent({bool immediately = false}) {
    final entry = _current;
    if (entry == null) return;
    final state = _currentKey?.currentState;
    _current = null;
    _currentKey = null;
    if (immediately || state == null) {
      if (entry.mounted) entry.remove();
    } else {
      state.hide();
    }
  }

  /// Hides whatever toast is showing.
  static void dismiss() => _dismissCurrent();
}

/// Shorthand for `DexToast.of(context).show(...)`.
void showDexToast(
  BuildContext context,
  String message, {
  DexToastKind kind = DexToastKind.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  DexToast.of(context).show(message,
      kind: kind,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration);
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    super.key,
    required this.message,
    required this.kind,
    required this.onGone,
    this.actionLabel,
    this.onAction,
    this.duration,
  });

  final String message;
  final DexToastKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Null keeps the toast until it is closed.
  final Duration? duration;
  final VoidCallback onGone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 160),
  )..forward();
  Timer? _timer;
  bool _hiding = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    final duration = widget.duration;
    if (duration != null) _timer = Timer(duration, hide);
  }

  Future<void> hide() async {
    if (_hiding) return;
    _hiding = true;
    _timer?.cancel();
    if (mounted) await _anim.reverse();
    widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  IconData get _icon {
    switch (widget.kind) {
      case DexToastKind.success:
        return Icons.check_circle;
      case DexToastKind.error:
        return Icons.error_outline;
      case DexToastKind.info:
      default:
        return Icons.info_outline;
    }
  }

  Color get _color {
    switch (widget.kind) {
      case DexToastKind.success:
        return kDexConfirm;
      case DexToastKind.error:
        return const Color(0xFFFF6B6B);
      case DexToastKind.info:
      default:
        return kDexMint;
    }
  }

  @override
  Widget build(BuildContext context) {
    final icon = _icon;
    final color = _color;
    final bottom = MediaQuery.paddingOf(context).bottom + 16;
    final curved = CurvedAnimation(
        parent: _anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeIn);
    return Positioned(
      left: 12,
      right: 12,
      bottom: bottom,
      child: Center(
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
                .animate(curved),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: kDexSheet,
                  elevation: 10,
                  shadowColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: color.withValues(alpha: 0.45)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    // Tapping an auto-hiding toast dismisses it early.
                    onTap: widget.kind == DexToastKind.error ? null : hide,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      child: Row(
                        children: [
                          Icon(icon, color: color, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              widget.message,
                              style: const TextStyle(
                                  color: kDexCream,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (widget.actionLabel != null)
                            TextButton(
                              onPressed: () {
                                widget.onAction?.call();
                                hide();
                              },
                              style: TextButton.styleFrom(
                                  foregroundColor: kDexMint),
                              child: Text(widget.actionLabel!,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                            ),
                          if (widget.kind == DexToastKind.error)
                            IconButton(
                              tooltip: 'Close',
                              onPressed: hide,
                              icon: const Icon(Icons.close,
                                  color: kDexMuted, size: 20),
                            )
                          else if (widget.actionLabel == null)
                            const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
