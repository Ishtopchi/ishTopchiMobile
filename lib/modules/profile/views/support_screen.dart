import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../config/theme/app_colors.dart';
import '../controllers/profile_controller.dart';

/// Qoʻllab-quvvatlash.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final ProfileController profileController = Get.find<ProfileController>();

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: 'Qo‘llab-quvvatlash'.tr,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          AppSectionLabel(text: 'Bog‘lanish'.tr),
          AppReveal(
            child: AppTile(
              icon: LucideIcons.phone,
              title: 'Telefon'.tr,
              subtitle: '+998 77 050 01 25',
              onTap: () => _launchURL('tel:+998770500125'),
            ),
          ),
          AppReveal(
            delay: const Duration(milliseconds: 60),
            child: AppTile(
              icon: LucideIcons.mail,
              title: 'Email'.tr,
              subtitle: 'support@ishtopchi.uz',
              onTap: () => _launchURL('mailto:support@ishtopchi.uz'),
            ),
          ),
          AppReveal(
            delay: const Duration(milliseconds: 110),
            child: AppTile(
              icon: LucideIcons.send,
              title: 'Telegram'.tr,
              subtitle: '@IshtopchiSupport',
              onTap: () => _launchURL('https://t.me/IshtopchiSupport'),
            ),
          ),
          const SizedBox(height: 16),
          AppSectionLabel(text: 'Yordam markazi'.tr),
          AppReveal(
            delay: const Duration(milliseconds: 160),
            child: AppTile(
              icon: LucideIcons.circleHelp,
              title: 'Ko‘p beriladigan savollar'.tr,
              onTap: () => _launchURL('https://ishtopchi.uz/faq'),
            ),
          ),
          AppReveal(
            delay: const Duration(milliseconds: 200),
            child: AppTile(
              icon: LucideIcons.bookOpen,
              title: 'Qo‘llanma'.tr,
              onTap: () => _launchURL('https://ishtopchi.uz/guide'),
            ),
          ),
        ],
      ),
    );
  }

  void _launchURL(String url) async {
    final uri = Uri.parse(url);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) return;
    } catch (_) {
      // The same visible error is used when the device has no matching app.
    }
    if (mounted) {
      Get.snackbar(
        'Xatolik'.tr,
        'Havola ochilmadi'.tr,
        colorText: AppColors.white,
        backgroundColor: AppColors.red,
      );
    }
  }
}
