import 'package:avatar_glow/avatar_glow.dart';
import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/pkm_text_dialog.dart';
import 'package:oaks_legacy/data/data_manager.dart';

/// Next to a screen's title: a warning while data is only on this device, a
/// cloud while the account can't be reached, and nothing otherwise.
class PkmWarningIcon extends StatelessWidget {
  const PkmWarningIcon({super.key});

  void _explain(BuildContext context, String title, String content) =>
      showDialog(
        context: context,
        builder: (_) => PkmTextDialog(
          title: title,
          content: content,
          onConfirm: () => {},
          isWarning: true,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: DataManager.changes,
      builder: (context, _, __) {
        final account = DataManager.account;
        if (account == null) {
          return IconButton(
            tooltip: 'Not logged in',
            onPressed: () => _explain(
                context,
                'You are not logged in!',
                'Your changes are saved on this device only, and other devices '
                    "can't see them.\n(Your browser might erase them. Adding "
                    'the app to your home screen or exporting your trackers '
                    'makes that less of a problem.)'),
            icon: AvatarGlow(
              glowColor: Colors.amberAccent,
              glowRadiusFactor: 1,
              child: const Icon(Icons.warning, color: Colors.yellow, size: 30),
            ),
          );
        }
        if (!account.offline.value) return const SizedBox.shrink();
        return IconButton(
          tooltip: 'Offline',
          onPressed: () => _explain(
              context,
              "You're offline",
              'You see what was here the last time you were connected. '
                  "Changes can't be saved until you're back online."),
          icon: const Icon(Icons.cloud_off, color: Colors.amber, size: 26),
        );
      },
    );
  }
}
