import 'package:flutter/material.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

class Disclaimer extends StatelessWidget {
  const Disclaimer({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            DisclaimerText(
              text:
                  "Pokémon and its trademarks are ©1995-2023 Nintendo,  Creatures, and GAMEFREAK.",
            ),
            DisclaimerText(
              text:
                  "All images and names owned and trademarked by Nintendo, The Pokémon Company, and GAMEFREAK are property of their respective owners.",
            ),
            DisclaimerText(
              text:
                  "This website is not officially affiliated with Pokémon and is intended to fall under Fair Use doctrine, similar to any other informational site such as a wiki.",
            ),
          ],
        ),
      ),
    );
  }
}

class DisclaimerText extends StatelessWidget {
  const DisclaimerText({
    required this.text,
    super.key,
  });

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          height: 1.35,
          color: kDexMuted,
          fontWeight: FontWeight.w400,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
