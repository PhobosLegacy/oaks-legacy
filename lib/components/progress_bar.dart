import 'package:flutter/material.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.percentage,
  });

  /// Completion from 0 to 100.
  final double percentage;

  @override
  Widget build(BuildContext context) {
    final shown = percentage.isFinite ? percentage.clamp(0.0, 100.0) : 0.0;
    final color = shown >= 100 ? kDexWarn : kDexMint;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 1000);
    return Row(
      children: [
        Expanded(
          child: LinearPercentIndicator(
            animation: !reduce,
            animationDuration: 1000,
            lineHeight: 10,
            percent: shown / 100,
            barRadius: const Radius.circular(8),
            padding: EdgeInsets.zero,
            backgroundColor: const Color(0x24FFFADE),
            progressColor: color,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 68,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: shown),
            duration: duration,
            builder: (context, value, _) => Text(
              '${value.toStringAsFixed(2)}%',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
