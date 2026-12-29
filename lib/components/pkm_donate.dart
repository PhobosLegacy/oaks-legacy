import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/dex_icon_button.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:url_launcher/url_launcher.dart';

class PkmDonateIcon extends StatefulWidget {
  final String? resetCode;

  const PkmDonateIcon({
    super.key,
    this.resetCode,
  });

  @override
  State<PkmDonateIcon> createState() => _PkmDonateIconState();
}

class _PkmDonateIconState extends State<PkmDonateIcon> {
  @override
  Widget build(BuildContext context) {
    return DexIconButton(
      icon: Icons.coffee_outlined,
      tooltip: 'Donate',
      onTap: () async {
        final Uri url = Uri.parse(kDonateLink);
        if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
          throw Exception('Could not launch $url');
        }
      },
    );
  }
}
