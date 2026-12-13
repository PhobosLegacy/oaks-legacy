import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:oaks_legacy/components/dex_icon_button.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

class PkmNewsIcon extends StatelessWidget {
  final String? resetCode;

  const PkmNewsIcon({
    super.key,
    this.resetCode,
  });

  @override
  Widget build(BuildContext context) {
    return DexIconButton(
      icon: Icons.newspaper_outlined,
      tooltip: 'News',
      onTap: () {
        showDialog(
          context: context,
          barrierColor: const Color(0x9E080812),
          builder: (context) => const _NewsDialog(),
        );
      },
    );
  }
}

class _NewsDialog extends StatelessWidget {
  const _NewsDialog();

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: height * 0.72,
        ),
        child: Material(
          color: kDexPanel,
          elevation: 16,
          shadowColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0x24FFFADE)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'News',
                        style: TextStyle(
                          fontFamily: 'SigmarOne',
                          color: kDexCream,
                          fontSize: 26,
                          height: 1.1,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: kDexCream),
                    ),
                  ],
                ),
              ),
              if (kNews.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Text(
                    'Nothing new right now.',
                    style: TextStyle(color: kDexMuted, fontSize: 15),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                    itemCount: kNews.length,
                    separatorBuilder: (_, __) => const Divider(
                      height: 22,
                      color: Color(0x14FFFADE),
                    ),
                    itemBuilder: (context, index) {
                      final item = kNews[index];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _newsDate(item.date),
                            style: const TextStyle(
                              color: kDexMint,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.news,
                            style: const TextStyle(
                              color: kDexCream,
                              fontSize: 15,
                              height: 1.35,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _newsDate(String raw) {
  try {
    return DateFormat('d MMM y').format(DateTime.parse(raw).toLocal());
  } catch (_) {
    return raw;
  }
}
