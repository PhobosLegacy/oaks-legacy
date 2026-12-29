import 'package:flutter/material.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

class MainScreenButton extends StatefulWidget {
  const MainScreenButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.image,
    required this.screen,
  });

  final String title;
  final String subtitle;
  final String image;
  final Widget screen;

  @override
  State<MainScreenButton> createState() => _MainScreenButtonState();
}

class _MainScreenButtonState extends State<MainScreenButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Semantics(
        button: true,
        label: '${widget.title}. ${widget.subtitle}',
        child: Material(
          color: _hover
              ? const Color(0x14FFFFFF)
              : Colors.black.withValues(alpha: 0.28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: _hover ? kDexMint : const Color(0x14FFFFFF),
              width: _hover ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => widget.screen),
              );
            },
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 14, 8),
                child: Row(
                  children: [
                    dexNetworkImage(Catalog.current.image(widget.image), 84),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 28,
                            width: double.infinity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontFamily: 'SigmarOne',
                                  color: kDexCream,
                                  fontSize: 22,
                                  height: 1.05,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: kDexMuted,
                              fontSize: 13,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
