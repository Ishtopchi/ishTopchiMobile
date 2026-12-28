import '../../../common/widgets/ishtopchi_logo.dart';
import '../../profile/views/premium_trial.dart';
import '../../../common/widgets/social_links.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../profile/views/support_screen.dart';
import '../../../config/theme/app_colors.dart';

class HomeSpotlight extends StatefulWidget {
  const HomeSpotlight({super.key, required this.map, required this.ai});
  final VoidCallback map, ai;
  @override
  State<HomeSpotlight> createState() => _SpotlightState();
}

class _SpotlightState extends State<HomeSpotlight> {
  int index = 0;
  static const slides = [
    (
      'Ishtopchi Premium',
      'Ko‘proq imkoniyatlar, ko‘proq mijoz va natija!',
      'Batafsil',
      '',
      [Color(0xff051942), Color(0xff005cc8)],
    ),
    (
      'Instagram',
      'Yangiliklarni kuzating',
      'Kuzatish',
      SocialLinks.instagram,
      [Color(0xff5821bf), Color(0xffd62280), Color(0xfff98a35)],
    ),
    (
      'Telegram',
      'Kanalimizga qo‘shiling',
      'Qo‘shilish',
      SocialLinks.telegram,
      [Color(0xff009deb), Color(0xff064298)],
    ),
  ];
  Future<void> open(int i) async {
    if (i == 0) {
      Get.to(() => trialEnabled ? const PremiumTrial() : const SupportScreen());
      return;
    }
    try {
      if (await launchUrl(
        Uri.parse(slides[i].$4),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Havolani ochib bo‘lmadi'.tr)));
    }
  }

  Widget art(int i, double size) {
    if (i != 0) {
      return FaIcon(
        i == 1 ? FontAwesomeIcons.instagram : FontAwesomeIcons.telegram,
        size: size * .63,
        color: Colors.white,
      );
    }
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                colors: [Color(0xff16b6ff), Color(0x00017dff)],
              ),
            ),
          ),
          IshtopchiLogo(size * .72),
          Transform.rotate(
            angle: -.34,
            child: Container(
              width: size,
              height: size * .34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(48),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.cyanAccent,
                    width: size * .045,
                  ),
                ),
              ),
            ),
          ),

          Positioned(
            top: 0,
            right: size * .12,
            child: Transform.rotate(
              angle: .22,
              child: Icon(
                LucideIcons.crown,
                size: size * .38,
                color: Colors.amberAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget banner(int i, bool narrow) {
    final slide = slides[i];
    final big = index == i;
    return Expanded(
      flex: big ? 6 : 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(17),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: slide.$5,
              ),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white54),
            ),
            child: InkWell(
              onTap: () => open(i),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: big ? 10 : 3,
                  vertical: 12,
                ),
                child:
                    big
                        ? Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    slide.$1.tr,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      height: 1.12,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    slide.$2.tr,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    child: Text(
                                      '${slide.$3.tr}  →',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                        color: AppColors.primaryNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!narrow || i == 0) art(i, narrow ? 38 : 65),
                          ],
                        )
                        : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            art(i, narrow ? 38 : 50),
                            const SizedBox(height: 9),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                i == 0 ? 'Premium' : slide.$1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 9),
                            const CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.white,
                              child: Icon(
                                Icons.arrow_forward,
                                size: 15,
                                color: AppColors.primaryNavy,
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

  Widget shortcut(bool ai) {
    final color = ai ? const Color(0xff6c36d7) : const Color(0xff0468da);
    return Expanded(
      child: Material(
        elevation: 4,
        shadowColor: const Color(0x33275096),
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: ai ? widget.ai : widget.map,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color.lerp(color, Colors.white, .4)!, color],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    ai ? LucideIcons.sparkles : LucideIcons.mapPin,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        (ai ? 'AI yordamchi' : 'Xaritadan qidirish').tr,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (ai ? 'Ish, xizmat, rezyume' : 'Atrofdagi e’lonlar').tr,
                        style: const TextStyle(fontSize: 10.5, height: 1.1),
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

  @override
  Widget build(BuildContext context) {
    final narrow =
        MediaQuery.sizeOf(context).width < 370 ||
        MediaQuery.textScalerOf(context).scale(14) > 16;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.primaryNavy,
            const Color(0xff063f86),
            Theme.of(context).scaffoldBackgroundColor,
          ],
          stops: const [0, .63, 1],
        ),
      ),
      child: Column(
        children: [
          GestureDetector(
            onHorizontalDragEnd: (e) {
              if (e.primaryVelocity != 0) {
                setState(
                  () => index = (index + (e.primaryVelocity! < 0 ? 1 : 2)) % 3,
                );
              }
            },
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (int i = 0; i < 3; i++) banner(i, narrow)],
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < 3; i++)
                Semantics(
                  button: true,
                  selected: i == index,
                  label: slides[i].$1,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => index = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 9,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == index ? 15 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == index ? Colors.white : Colors.white54,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                shortcut(false),
                const SizedBox(width: 8),
                shortcut(true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
