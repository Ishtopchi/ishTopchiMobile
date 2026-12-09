import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/utils/breakpoints.dart';
import '../controllers/profile_controller.dart';
import 'my_applications_screen.dart';

/// Profil bosh sahifasi: foydalanuvchi holati, tezkor raqamlar va bo‘limlar.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileController controller;
  late final FuncController funcController;
  late final ApiController apiController;

  @override
  void initState() {
    super.initState();
    controller = Get.find<ProfileController>();
    funcController = Get.find<FuncController>();
    apiController = Get.find<ApiController>();
    if (controller.hasToken.value) {
      apiController.fetchUserStats();
      apiController.fetchWishlist();
    }
  }

  int _completion(dynamic user) {
    if (user == null) return 0;
    final fields = [
      user.firstName,
      user.lastName,
      user.birthDate,
      user.gender,
      user.district,
      user.profilePicture,
    ];
    return (fields
                .where(
                  (value) =>
                      value != null && value.toString().trim().isNotEmpty,
                )
                .length *
            100 /
            fields.length)
        .round();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final loggedIn = controller.hasToken.value;
      final user = funcController.userMe.value.data;
      final colors = Theme.of(context).colorScheme;
      final name = [
        user?.firstName,
        user?.lastName,
      ].where((part) => part != null && part.trim().isNotEmpty).join(' ');
      final email =
          user?.authProviders
              ?.map((provider) => provider.email)
              .whereType<String>()
              .firstOrNull;
      final completion = _completion(user);

      return Scaffold(
        body: AppContentWidth(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              110 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              AppReveal(
                child: _identityCard(
                  context,
                  loggedIn,
                  name,
                  email,
                  completion,
                ),
              ),
              if (loggedIn) ...[
                const SizedBox(height: 14),
                AppReveal(
                  delay: AppReveal.step(1),
                  child: _completionCard(context, completion),
                ),
                const SizedBox(height: 18),
                AppSectionLabel(text: 'Tezkor statistika'.tr),
                AppReveal(
                  delay: AppReveal.step(2),
                  child: _stats(context, user),
                ),
                const SizedBox(height: 16),
                AppSectionLabel(text: 'Hisobim'.tr),
                _menuGroup(context, [
                  _MenuItem(
                    LucideIcons.userRound,
                    'Mening Profilim'.tr,
                    'Shaxsiy ma’lumotlar va umumiy ko‘rinish'.tr,
                    controller.onMyProfileTap,
                  ),
                  _MenuItem(
                    LucideIcons.squareLibrary,
                    'Mening Rezyumelarim'.tr,
                    'CV larimni boshqarish'.tr,
                    controller.onMyResumesTap,
                    badge:
                        (user?.resumes?.length ?? 0) > 0
                            ? '${user!.resumes!.length}'
                            : null,
                  ),
                  _MenuItem(
                    LucideIcons.megaphone,
                    'Mening e’lonlarim'.tr,
                    'Joylashtirgan e’lonlarim'.tr,
                    controller.onMyPostsTap,
                    badge: funcController.meStats.value.data?.postcount,
                  ),
                  _MenuItem(
                    LucideIcons.send,
                    'Murojaatlarim',
                    'Yuborilgan rezyumelar va natijalar',
                    () => Get.to(() => const MyApplicationsScreen()),
                  ),
                  _MenuItem(
                    LucideIcons.heart,
                    'Saqlanganlar'.tr,
                    'Saqlangan ishlar va xizmat ko‘rsatuvchilar'.tr,
                    () => funcController.setBarIndex(1),
                  ),
                  _MenuItem(
                    LucideIcons.messageCircle,
                    'Xabarlar'.tr,
                    'Suhbatlaringiz va murojaatlar'.tr,
                    () => Get.toNamed('/messages'),
                  ),
                ]),
              ],
              const SizedBox(height: 16),
              AppSectionLabel(text: 'Sozlamalar va yordam'.tr),
              _menuGroup(context, [
                _MenuItem(
                  LucideIcons.bell,
                  'Bildirishnomalar'.tr,
                  'Barcha bildirishnomalar tarixi'.tr,
                  controller.onNotificationsTap,
                ),
                _MenuItem(
                  LucideIcons.smartphone,
                  'Qurilmalar'.tr,
                  'Ulangan qurilmalar'.tr,
                  controller.onDevicesTap,
                ),
                _MenuItem(
                  LucideIcons.settings,
                  'Sozlamalar'.tr,
                  'Ilova sozlamalari'.tr,
                  controller.onSettingsTap,
                ),
                _MenuItem(
                  LucideIcons.headset,
                  'Qo‘llab-quvvatlash'.tr,
                  'Savol-javoblar va yordam markazi'.tr,
                  controller.onSupportTap,
                ),
                _MenuItem(
                  LucideIcons.shieldAlert,
                  'Xavfsizlik va Maxfiylik'.tr,
                  'Maxfiylik siyosati va xavfsizlik'.tr,
                  controller.onPrivacyTap,
                ),
                _MenuItem(
                  LucideIcons.badgeInfo,
                  'Ilova haqida'.tr,
                  'Ishtopchi ilovasi haqida ma’lumot'.tr,
                  controller.onAboutAppTap,
                  trailing: 'v${controller.appVersion}',
                ),
              ]),
              const SizedBox(height: 16),
              AppSectionLabel(text: 'Ijtimoiy tarmoqlar'.tr),
              Row(
                children: [
                  Expanded(
                    child: _socialCard(
                      context,
                      LucideIcons.send,
                      'Telegram'.tr,
                      'Bizning kanalimiz'.tr,
                      'https://t.me/ishtopchi',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _socialCard(
                      context,
                      FontAwesomeIcons.instagram.data,
                      'Instagram'.tr,
                      'Bizni kuzating'.tr,
                      'https://instagram.com/ishtopchi',
                    ),
                  ),
                ],
              ),
              if (loggedIn) ...[
                const SizedBox(height: 18),
                AppButton(
                  label: 'Chiqish'.tr,
                  leading: const Icon(LucideIcons.logOut),
                  onPressed: controller.onLogoutTap,
                ),
              ] else ...[
                const SizedBox(height: 18),
                AppButton(
                  label: 'Kirish'.tr,
                  leading: const Icon(LucideIcons.logIn),
                  onPressed: controller.onLoginTap,
                ),
              ],
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'Ishtopchi v${controller.appVersion}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurface.withValues(alpha: .48),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _identityCard(
    BuildContext context,
    bool loggedIn,
    String name,
    String? email,
    int completion,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = funcController.userMe.value.data;
    final photo = user?.profilePicture?.trim();
    final imageUrl =
        photo == null || photo.isEmpty
            ? null
            : photo.startsWith('http')
            ? photo
            : 'https://ishtopchi.uz/${photo.replaceAll(RegExp(r'^(file://)?/+'), '')}';
    final initials =
        name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard + 4),
      child: InkWell(
        onTap: loggedIn ? controller.onMyProfileTap : controller.onLoginTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard + 4),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colors.primary.withValues(alpha: .13),
                theme.cardTheme.color ?? colors.surfaceContainer,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppTheme.radiusCard + 4),
            border: Border.all(color: colors.primary.withValues(alpha: .15)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 31,
                backgroundColor: colors.primary.withValues(alpha: .16),
                foregroundImage:
                    imageUrl == null ? null : NetworkImage(imageUrl),
                onForegroundImageError: imageUrl == null ? null : (_, __) {},
                child: Text(
                  initials,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loggedIn && name.isNotEmpty
                          ? name
                          : 'Mehmon foydalanuvchi'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      loggedIn
                          ? (email ?? 'Email kiritilmagan'.tr)
                          : 'Ko‘proq imkoniyatlar uchun kiring'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface.withValues(alpha: .63),
                      ),
                    ),
                    if (loggedIn && user?.district != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${user!.district!.name}, ${user.district!.region?.name ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withValues(alpha: .63),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (loggedIn)
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.onSurface.withValues(alpha: .45),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _completionCard(BuildContext context, int completion) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: theme.cardTheme.color ?? colors.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        onTap: controller.onMyProfileTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Profil to‘liqligi'.tr,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '$completion%',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: controller.onMyProfileTap,
                    child: Text('To‘ldirish'.tr),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: completion / 100,
                  minHeight: 7,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stats(BuildContext context, dynamic user) {
    final stats = funcController.meStats.value.data;
    final theme = Theme.of(context);
    final items = [
      ('E’lonlar'.tr, stats?.postcount ?? '0', LucideIcons.megaphone),
      ('Rezyumelar'.tr, '${user?.resumes?.length ?? 0}', LucideIcons.fileText),
      (
        'Saqlanganlar'.tr,
        funcController.wishList.length.toString(),
        LucideIcons.heart,
      ),
      ('Ko‘rishlar'.tr, stats?.totalViews ?? '0', LucideIcons.eye),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 9),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color:
                    theme.cardTheme.color ?? theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                border: Border.all(
                  color: theme.colorScheme.onSurface.withValues(alpha: .07),
                ),
              ),
              child: Column(
                children: [
                  Icon(items[i].$3, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(height: 6),
                  Text(
                    items[i].$2,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    items[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: theme.colorScheme.onSurface.withValues(alpha: .62),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _menuGroup(BuildContext context, List<_MenuItem> items) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: colors.onSurface.withValues(alpha: .07)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 54,
                endIndent: 12,
                color: colors.onSurface.withValues(alpha: .08),
              ),
            _menuRow(context, items[i]),
          ],
        ],
      ),
    );
  }

  Widget _menuRow(BuildContext context, _MenuItem item) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.icon, size: 18, color: colors.primary),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  if (item.subtitle != null)
                    Text(
                      item.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: colors.onSurface.withValues(alpha: .58),
                      ),
                    ),
                ],
              ),
            ),
            if (item.badge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  item.badge!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 7),
            ],
            if (item.trailing != null)
              Text(
                item.trailing!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurface.withValues(alpha: .55),
                ),
              ),
            Icon(
              Icons.chevron_right_rounded,
              color: colors.onSurface.withValues(alpha: .4),
              size: 21,
            ),
          ],
        ),
      ),
    );
  }

  Widget _socialCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String url,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardTheme.color ?? theme.colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        onTap: () => controller.launchExternalUrl(url),
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, size: 25, color: theme.colorScheme.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(
    this.icon,
    this.title,
    this.subtitle,
    this.onTap, {
    this.badge,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final String? badge;
  final String? trailing;
}
