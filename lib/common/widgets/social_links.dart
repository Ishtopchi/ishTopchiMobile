import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';

class SocialLinks extends StatelessWidget {
  const SocialLinks({super.key, required this.open});
  final ValueChanged<String> open;

  static const telegram = 'https://t.me/ishtopchi';
  static const instagram = 'https://instagram.com/ishtopchi';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final stacked =
          box.maxWidth < 292 || MediaQuery.textScalerOf(context).scale(16) > 19;
      Widget card(bool tg) {
        final title = tg ? 'Telegram' : 'Instagram';
        final url = tg ? telegram : instagram;
        final colors =
            tg
                ? const [Color(0xff0879bb), Color(0xff064899)]
                : const [
                  Color(0xff5226b3),
                  Color(0xffb11b6a),
                  Color(0xffce4732),
                ];
        return Semantics(
          link: true,
          child: Material(
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
              ),
              child: InkWell(
                onTap: () => open(url),
                child: Stack(
                  children: [
                    Positioned(
                      right: -22,
                      bottom: -34,
                      child: ExcludeSemantics(
                        child: FaIcon(
                          tg
                              ? FontAwesomeIcons.telegram
                              : FontAwesomeIcons.instagram,
                          size: 106,
                          color: Colors.white.withValues(alpha: .09),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              FaIcon(
                                tg
                                    ? FontAwesomeIcons.telegram
                                    : FontAwesomeIcons.instagram,
                                size: 28,
                                color: Colors.white,
                              ),
                              const Spacer(),
                              const CircleAvatar(
                                radius: 13,
                                backgroundColor: Color(0x30ffffff),
                                child: Icon(
                                  Icons.north_east_rounded,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (tg ? 'Kanalimizga qo‘shiling' : 'Bizni kuzating')
                                .tr,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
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
        );
      }

      if (stacked)
        return Column(
          children: [card(true), const SizedBox(height: 10), card(false)],
        );
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: card(true)),
            const SizedBox(width: 10),
            Expanded(child: card(false)),
          ],
        ),
      );
    },
  );
}
