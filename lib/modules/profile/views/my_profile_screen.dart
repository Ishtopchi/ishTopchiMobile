import 'package:cached_network_image/cached_network_image.dart';
import 'premium_trial.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import '../../../common/widgets/not_logged.dart';
import '../../favorites/views/favorites_screen.dart';
import '../controllers/profile_controller.dart';
import 'account_ui.dart';
import 'account_stats.dart';
import 'devices_screen.dart';
import 'help_center_screen.dart';
import 'about_app_screen.dart';
import '../../../common/widgets/social_links.dart';
import '../../../common/widgets/app_ui.dart';

import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/user_me.dart';
import '../../../core/services/show_toast.dart';
import 'edit_profile_screen.dart';
import 'privacy_screen.dart';
import 'my_resumes_screen.dart';
import 'my_posts_screen.dart';
import 'my_applications_screen.dart';
import 'service_provider_screen.dart';
import 'support_screen.dart';
import 'phone_link_dialog.dart';

/// Foydalanuvchining oʻz profili: statistika va maʼlumotlar.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({
    super.key,
    this.embedded = false,
    this.section = "home",
  });

  /// Profil tabining ichida ochilganda asosiy navigatsiyani saqlaydi.
  final bool embedded;
  final String section;

  @override
  MyProfileScreenState createState() => MyProfileScreenState();
}

class MyProfileScreenState extends State<MyProfileScreen> {
  final ApiController apiController = Get.find<ApiController>();
  final FuncController funcController = Get.find<FuncController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.section != 'home' ||
          funcController.globalToken.isEmpty) {
        return;
      }
      loadOrders();
      loadJobCount();
      apiController.fetchWishlist();
    });
  }

  String? _getProfileUrl(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final value = url.trim();
    const apiBaseUrl = String.fromEnvironment(
      'ISHTOPCHI_API_BASE_URL',
      defaultValue: 'https://ishtopchi.uz/api',
    );
    final apiUri = Uri.tryParse(apiBaseUrl);
    final apiOrigin =
        apiUri == null
            ? 'https://ishtopchi.uz'
            : apiUri.replace(path: '').toString();
    final parsed = Uri.tryParse(value);
    if (parsed != null && parsed.hasScheme && parsed.scheme != 'file') {
      if ((parsed.host == 'localhost' || parsed.host == '127.0.0.1') &&
          apiUri != null &&
          apiUri.host.isNotEmpty) {
        return parsed
            .replace(
              scheme: apiUri.scheme,
              host: apiUri.host,
              port: apiUri.hasPort ? apiUri.port : null,
            )
            .toString();
      }
      return value;
    }
    final path = value.replaceFirst(RegExp(r'^(file://)?/+'), '');
    return '$apiOrigin/$path';
  }

  String _phoneNumber(UserMe? user) {
    for (final provider in user?.data?.authProviders ?? const []) {
      if (provider.providerType == 'PHONE_NUMBER') {
        return provider.providersUserId ?? provider.email ?? 'Kiritilmagan'.tr;
      }
    }
    return 'Kiritilmagan'.tr;
  }

  String _emailAddress(UserMe? user) {
    final contactEmail = user?.data?.contactEmail?.trim();
    if (contactEmail != null && contactEmail.isNotEmpty) return contactEmail;
    return 'Kiritilmagan'.tr;
  }

  int? orderCount;
  int? jobCount;
  Future<void> loadJobCount() async {
    try {
      final items = await apiController.accountPosts();
      if (mounted)
        setState(
          () => jobCount = items.where((p) => p.postType != 'SERVICE').length,
        );
    } catch (_) {
      if (mounted) setState(() => jobCount = null);
    }
  }

  Future<void> openJobs() async {
    await Get.to(() => const MyPostsScreen());
    if (mounted) await loadJobCount();
  }

  bool saving = false;
  Future<void> reload() async {
    if (!mounted || funcController.globalToken.isEmpty) return;
    await Future.wait([loadJobCount(), apiController.getMe(), loadOrders()]);
  }

  Future<void> loadOrders() async {
    if (!ApiController.serviceApiEnabled ||
        funcController.globalToken.isEmpty) {
      return;
    }
    final session = funcController.globalToken.value;
    try {
      final list = await apiController.fetchMyServiceOrders();
      if (mounted && session == funcController.globalToken.value) {
        setState(() => orderCount = list.length);
      }
    } catch (_) {
      if (mounted) setState(() => orderCount = null);
    }
  }

  void edit() => Get.to(() => const EditProfileScreen());
  void settings() => Get.toNamed('/settings');
  void services({bool orders = false}) async {
    await Get.to(() => ServiceProviderScreen(openOrders: orders));
    if (mounted) await loadOrders();
  }

  void saved() {
    if (widget.embedded) {
      funcController.setBarIndex(1);
    } else {
      Get.to(() => const FavoritesScreen());
    }
  }

  void security() => Get.to(
    () => const MyProfileScreen(section: 'security'),
    preventDuplicates: false,
  );
  void personal() => Get.to(
    () => const MyProfileScreen(section: 'personal'),
    preventDuplicates: false,
  );

  @override
  Widget build(BuildContext context) => Obx(() {
    if (funcController.globalToken.isEmpty) {
      return widget.embedded
          ? const NotLogged()
          : AccountPage(title: 'Profil'.tr, child: const NotLogged());
    }
    final user = funcController.userMe.value;
    final data = user.data;
    final name =
        [data?.firstName, data?.lastName].whereType<String>().join(' ').trim();
    final url = _getProfileUrl(data?.profilePicture);
    final verified = data?.verified == true;
    final avatar = CircleAvatar(
      radius: 32,
      backgroundColor: Colors.white,
      child: ClipOval(
        child: SizedBox.square(
          dimension: 60,
          child:
              url == null
                  ? const Icon(Icons.person, color: accountNavy, size: 34)
                  : CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.cover,
                    errorWidget:
                        (_, _, _) =>
                            const Icon(Icons.person, color: accountNavy),
                  ),
        ),
      ),
    );
    final displayName = name.isEmpty ? 'Foydalanuvchi'.tr : name;
    final identity = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          displayName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (verified)
          const Icon(Icons.verified, color: Color(0xff56adff), size: 21),
      ],
    );
    if (widget.section == 'personal') {
      final id = data?.id;
      final district = data?.district;
      final address = [
        district?.name,
        district?.region?.name,
      ].whereType<String>().join(', ');
      return AccountPage(
        title: 'Mening profilim'.tr,
        actions: [
          IconButton(
            onPressed: edit,
            tooltip: 'Tahrirlash'.tr,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: accountNavy,
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  InkWell(
                    onTap:
                        url == null
                            ? edit
                            : () => Get.to(() => FullScreenImage(url: url)),
                    child: avatar,
                  ),
                  const SizedBox(height: 10),
                  identity,
                  if (verified)
                    Text(
                      'Tasdiqlangan foydalanuvchi'.tr,
                      style: const TextStyle(color: Color(0xffb4ffce)),
                    ),
                  if (id != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: '$id'));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('ID nusxalandi'.tr)),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: Text('ID #$id'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  AccountPanel([
                    AccountRow(
                      Icons.person_outline,
                      'Ism, familiya va tug‘ilgan sana'.tr,
                      [
                        displayName,
                        data?.birthDate?.split('T').first,
                      ].whereType<String>().join('\n'),
                      edit,
                    ),
                    ..._contactTiles(user),
                    AccountRow(
                      Icons.location_on_outlined,
                      'Manzil'.tr,
                      address.isEmpty ? 'Kiritilmagan'.tr : address,
                      edit,
                    ),
                    if (DateTime.tryParse(data?.createdAt ?? '') != null)
                      ListTile(
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: Text('Ilovaga qo‘shilgan yil'.tr),
                        subtitle: Text(
                          '${DateTime.parse(data!.createdAt!).year}',
                        ),
                      ),
                  ]),
                  const SizedBox(height: 14),
                  AccountPanel([
                    AccountRow(
                      Icons.dark_mode_outlined,
                      'Ko‘rinish sozlamalari'.tr,
                      'Tillar va qorong‘i rejim'.tr,
                      settings,
                    ),
                    AccountRow(
                      Icons.shield_outlined,
                      'Xavfsizlik'.tr,
                      'Maxfiylik va qurilmalar'.tr,
                      security,
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (widget.section == 'security') {
      return AccountPage(
        title: 'Xavfsizlik'.tr,
        child: ListView(
          children: [
            AccountHero(
              Icons.shield_outlined,
              'Akkauntingiz xavfsizligi'.tr,
              'Aloqa ma’lumotlari va qurilmalarni boshqaring'.tr,
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: AccountPanel([
                ..._contactTiles(user),
                AccountRow(
                  Icons.devices,
                  'Faol seanslar'.tr,
                  'Hisobga ulangan qurilmalar'.tr,
                  () => Get.to(() => const DevicesScreen()),
                ),
                SwitchListTile(
                  title: Text('Kengaytirilgan profil'.tr),
                  subtitle: Text(
                    'Suhbatdoshlarga email, tug‘ilgan sana va jinsni ko‘rsatish'
                        .tr,
                  ),
                  value: data?.showExtendedProfile == true,
                  onChanged:
                      saving || data == null
                          ? null
                          : (v) async {
                            setState(() => saving = true);
                            try {
                              await apiController.updateProfileVisibility(v);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Profil ko‘rinishini saqlab bo‘lmadi.'.tr,
                                    ),
                                  ),
                                );
                              }
                            } finally {
                              if (mounted) setState(() => saving = false);
                            }
                          },
                ),
                AccountRow(
                  Icons.privacy_tip_outlined,
                  'Maxfiylik siyosati'.tr,
                  'Xavfsizlik qoidalari'.tr,
                  () => Get.to(() => PrivacyScreen()),
                ),
              ]),
            ),
          ],
        ),
      );
    }
    final count =
        apiController.wishlistFailed.value ||
                apiController.wishlistLoading.value
            ? '—'
            : '${funcController.wishList.length}';
    final stats = [
      (
        LucideIcons.megaphone,
        jobCount?.toString() ?? '—',
        'Mening e’lonlarim'.tr,
        openJobs,
      ),
      (
        LucideIcons.briefcaseBusiness,
        orderCount?.toString() ?? '—',
        'Buyurtmalar'.tr,
        () => services(orders: true),
      ),
      (Icons.favorite, count, 'Saqlanganlar'.tr, saved),
    ];
    final content = RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 22,
        ),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [accountNavy, Color(0xff041d41), Color(0xff103d79)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: personal,
                  child: Row(
                    children: [
                      avatar,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            identity,
                            Text(
                              (verified
                                      ? 'Tasdiqlangan foydalanuvchi'
                                      : 'Foydalanuvchi')
                                  .tr,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                AccountPanel([
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        for (final entry in stats)
                          Expanded(
                            child: InkWell(
                              onTap: entry.$4,
                              child: Column(
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 5,
                                    children: [
                                      Icon(
                                        entry.$1,
                                        size: 21,
                                        color:
                                            entry.$1 == Icons.favorite
                                                ? Colors.red
                                                : null,
                                      ),
                                      Text(
                                        entry.$2,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    entry.$3,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xff0e315e),
                          Color(0xff0054ec),
                          Color(0xff0632a0),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white54),
                    ),
                    child: ListTile(
                      visualDensity: VisualDensity.compact,
                      onTap: () => Get.to(() => trialEnabled ? const PremiumTrial() : const SupportScreen()),
                      leading: const Icon(
                        LucideIcons.crown,
                        color: Colors.amber,
                        size: 34,
                      ),
                      title: const Text(
                        'Ishtopchi Premium',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        trialEnabled ? 'Bepul sinov · Namuna' : 'Imkoniyatlar haqida so‘rash'.tr,
                        style: const TextStyle(color: Colors.white),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              children: [
                AccountPanel([
                  AccountRow(
                    LucideIcons.fileText,
                    'Rezyume'.tr,
                    'Rezyumelarni yaratish va boshqarish'.tr,
                    () => Get.to(() => const MyResumesScreen()),
                  ),
                  AccountRow(
                    LucideIcons.megaphone,
                    'Mening e’lonlarim'.tr,
                    'Ko‘rishlar, tahrirlash va e’lon holati'.tr,
                    openJobs,
                  ),
                  AccountRow(
                    LucideIcons.wrench,
                    'Xizmatlarim'.tr,
                    'Xizmat, bandlik va buyurtmalar'.tr,
                    () => services(),
                  ),
                  AccountRow(
                    LucideIcons.shieldCheck,
                    'Xavfsizlik'.tr,
                    'Maxfiylik va qurilmalar'.tr,
                    security,
                  ),
                  AccountRow(
                    LucideIcons.bell,
                    'Bildirishnomalar'.tr,
                    'Muhim xabarlar va eslatmalar'.tr,
                    () => Get.toNamed('/notifications'),
                  ),
                  AccountRow(
                    LucideIcons.chartColumn,
                    'Statistika'.tr,
                    'E’lonlar va xizmatlar'.tr,
                    () => Get.to(() => const AccountStats()),
                  ),
                  AccountRow(
                    LucideIcons.circleHelp,
                    'Yordam xizmati'.tr,
                    'Savollar, taklif va muammolar'.tr,
                    () => Get.to(() => const HelpCenterScreen()),
                  ),
                  AccountRow(
                    LucideIcons.info,
                    'Ilova haqida'.tr,
                    'Versiya va maxfiylik siyosati'.tr,
                    () => Get.to(() => AboutAppScreen()),
                  ),
                  AccountRow(
                    LucideIcons.send,
                    'Murojaatlarim'.tr,
                    'Yuborilgan ish murojaatlari'.tr,
                    () => Get.to(() => const MyApplicationsScreen()),
                  ),
                ]),
                const SizedBox(height: 14),
                AccountPanel([
                  AccountRow(
                    LucideIcons.logOut,
                    'Akkauntdan chiqish'.tr,
                    '',
                    () => Get.find<ProfileController>().onLogoutTap(),
                    danger: true,
                  ),
                ]),
                const SizedBox(height: 12),
                const SocialLinks(open: ProfileController.launchExternalUrl),
              ],
            ),
          ),
        ],
      ),
    );
    return widget.embedded
        ? content
        : AccountPage(
          title: 'Profil'.tr,
          actions: [
            IconButton(
              onPressed: settings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
          child: content,
        );
  });

  List<Widget> _contactTiles(UserMe? user) {
    return [
      AppTile(
        grouped: true,
        icon: LucideIcons.phone,
        title: 'Telefon raqam'.tr,
        subtitle: _phoneNumber(user),
        onTap:
            () =>
                _phoneNumber(user) == 'Kiritilmagan'.tr
                    ? showDialog<void>(
                      context: context,
                      builder: (_) => const PhoneLinkDialog(),
                    )
                    : _showContactDialog(
                      'Telefon raqam'.tr,
                      _phoneNumber(user),
                    ),
      ),
      AppTile(
        grouped: true,
        icon: LucideIcons.mail,
        title: 'Email manzil'.tr,
        subtitle: _emailAddress(user),
        onTap: () => _editContactEmail(user),
      ),
    ];
  }

  void _showContactDialog(String title, String value) {
    showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(title),
            content: SelectableText(value),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text('Yopish'.tr),
              ),
            ],
          ),
    );
  }

  Future<void> _editContactEmail(UserMe? user) async {
    final currentContact = user?.data?.contactEmail?.trim();
    final controller = TextEditingController(text: currentContact ?? '');
    final formKey = GlobalKey<FormState>();
    final result = await Get.dialog<String>(
      Builder(
        builder:
            (dialogContext) => AlertDialog(
              title: Text('Email manzil'.tr),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: controller,
                        maxLength: 254,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: 'Email manzil'.tr,
                          hintText: 'name@example.com',
                          prefixIcon: const Icon(LucideIcons.mail),
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          if (email.isEmpty) {
                            return 'Email manzilini kiriting'.tr;
                          }
                          if (!GetUtils.isEmail(email)) {
                            return 'Email manzili noto‘g‘ri'.tr;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Bu aloqa uchun email. Ilovaga kirish usulingiz o‘zgarmaydi.'
                            .tr,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (currentContact?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => Navigator.of(dialogContext).pop(''),
                          icon: const Icon(LucideIcons.trash2),
                          label: Text('Emailni o‘chirish'.tr),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text('Bekor qilish'.tr),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(controller.text.trim());
                    }
                  },
                  child: Text('Saqlash'.tr),
                ),
              ],
              actionsAlignment: MainAxisAlignment.end,
            ),
      ),
    );
    controller.dispose();
    if (result == null) return;
    final error = await apiController.updateContactEmail(
      result.isEmpty ? null : result,
    );
    if (error == null) {
      ShowToast.show('Muvaffaqiyatli'.tr, 'Email manzili saqlandi'.tr, 1, 0);
    } else {
      ShowToast.show('Xatolik'.tr, error, 4, 1);
    }
  }
}

/// Profil rasmini to‘liq ekranda ko‘rsatadi.
class FullScreenImage extends StatelessWidget {
  final String url;

  const FullScreenImage({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Center(
          child: Hero(
            tag: 'profile-image',
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
              placeholder:
                  (context, url) =>
                      const CircularProgressIndicator(color: Colors.white54),
              errorWidget:
                  (context, url, error) => const Icon(
                    LucideIcons.imageOff,
                    color: Colors.white,
                    size: 48,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
