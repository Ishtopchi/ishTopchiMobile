import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../config/theme/app_theme.dart';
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
  const MyProfileScreen({super.key, this.embedded = false});

  /// Profil tabining ichida ochilganda asosiy navigatsiyani saqlaydi.
  final bool embedded;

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
      apiController.fetchUserStats();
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

  int _profileCompletion(UserMe? user) {
    final data = user?.data;
    if (data == null) return 0;
    final fields = [
      data.firstName,
      data.lastName,
      data.birthDate,
      data.gender,
      data.district,
      data.profilePicture,
    ];
    final filled =
        fields.where((value) {
          if (value == null) return false;
          return value is! String || value.trim().isNotEmpty;
        }).length;
    return (filled * 100 / fields.length).round();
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

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final user = funcController.userMe.value;
      final menuItems = <Widget>[
        AppTile(
          grouped: true,
          icon: LucideIcons.megaphone,
          title: 'E’lonlarim'.tr,
          subtitle: 'Ko‘rishlar, tahrirlash va e’lon holati'.tr,
          onTap: () => Get.to(() => const MyPostsScreen()),
        ),
        AppTile(
          grouped: true,
          icon: LucideIcons.fileText,
          title: 'Rezyumelarim'.tr,
          subtitle: 'Rezyumelarni yaratish va boshqarish'.tr,
          trailing: Text(
            '${user.data?.resumes?.length ?? 0}/5',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          onTap: () => Get.to(() => const MyResumesScreen()),
        ),
        AppTile(
          grouped: true,
          icon: LucideIcons.send,
          title: 'Murojaatlarim'.tr,
          subtitle: 'Yuborilgan ish murojaatlari'.tr,
          onTap: () => Get.to(() => const MyApplicationsScreen()),
        ),
        AppTile(
          grouped: true,
          icon: LucideIcons.wrench,
          title: 'Xizmatlarim'.tr,
          subtitle: 'Xizmat, bandlik va buyurtmalar'.tr,
          onTap: () => Get.to(() => const ServiceProviderScreen()),
        ),
        ..._contactAndPrivacyTiles(user),
        AppTile(
          grouped: true,
          icon: LucideIcons.headset,
          title: 'Qo‘llab-quvvatlash'.tr,
          subtitle: 'Telefon yoki Telegram orqali bog‘lanish'.tr,
          onTap: () => Get.to(() => const SupportScreen()),
        ),
      ];

      final content = ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          widget.embedded ? 110 + MediaQuery.paddingOf(context).bottom : 28,
        ),
        children: [
          AppReveal(child: _buildHeader(user)),
          const SizedBox(height: 10),
          if (_profileCompletion(user) < 100) ...[
            _buildCompletion(user),
            const SizedBox(height: 10),
          ],
          _buildStats(user),
          const SizedBox(height: 12),
          Material(
            color:
                Theme.of(context).cardTheme.color ??
                Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < menuItems.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 64,
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  menuItems[i],
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _socialLink(
                  icon: LucideIcons.send,
                  label: 'Telegram'.tr,
                  url: 'https://t.me/ishtopchi',
                  subtitle: 'Bizning kanalimiz'.tr,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _socialLink(
                  icon: FontAwesomeIcons.instagram.data,
                  label: 'Instagram'.tr,
                  url: 'https://instagram.com/ishtopchi',
                  subtitle: 'Bizni kuzating'.tr,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
      );

      if (widget.embedded) return content;
      return AppScreen(
        title: 'Mening Profilim'.tr,
        actions: [
          IconButton(
            tooltip: 'Bildirishnomalar'.tr,
            onPressed: () => Get.toNamed('/notifications'),
            icon: const Icon(LucideIcons.bell),
          ),
          IconButton(
            tooltip: 'Sozlamalar'.tr,
            onPressed: () => Get.toNamed('/settings'),
            icon: const Icon(LucideIcons.settings),
          ),
        ],
        child: content,
      );
    });
  }

  Widget _socialLink({
    required IconData icon,
    required String label,
    required String url,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardTheme.color ?? theme.colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        onTap:
            () =>
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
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
                      label,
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

  /// Surat, ism va kirish usuli.
  Widget _buildHeader(UserMe? user) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = user?.data;
    final fullName = [
      data?.firstName,
      data?.lastName,
    ].where((part) => part != null && part.trim().isNotEmpty).join(' ');
    final imageUrl = _getProfileUrl(data?.profilePicture);
    final location =
        data?.district == null
            ? 'Manzil kiritilmagan'.tr
            : '${data!.district!.name}, ${data.district!.region?.name ?? ''}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap:
                    imageUrl == null
                        ? null
                        : () => Get.to(FullScreenImage(url: imageUrl)),
                child: Hero(
                  tag: 'profile-image',
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.primary.withValues(alpha: .18),
                        width: 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child:
                        imageUrl == null
                            ? Container(
                              color: colors.primary.withValues(alpha: .1),
                              alignment: Alignment.center,
                              child: Text(
                                fullName.isEmpty
                                    ? '?'
                                    : fullName.substring(0, 1).toUpperCase(),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: colors.primary,
                                ),
                              ),
                            )
                            : Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (context, _, _) => Container(
                                    color: colors.primary.withValues(
                                      alpha: .14,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      fullName.isEmpty
                                          ? '?'
                                          : fullName
                                              .substring(0, 1)
                                              .toUpperCase(),
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(color: colors.primary),
                                    ),
                                  ),
                            ),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isEmpty ? 'Ism yo‘q'.tr : fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface.withValues(alpha: .62),
                      ),
                    ),
                    if (data?.verified == true) ...[
                      const SizedBox(height: 4),
                      Text(
                        '✓ ${'Tasdiqlangan akkaunt'.tr}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Profilni tahrirlash'.tr,
                onPressed: () => Get.to(() => const EditProfileScreen()),
                icon: const Icon(LucideIcons.pencil, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Muhim raqamlar bitta ixcham qatorda ko‘rinadi.
  Widget _buildStats(UserMe? user) {
    return Obx(() {
      final items = [
        ('E’lon'.tr, funcController.meStats.value.data?.postcount ?? '—'),
        ('Rezyume'.tr, (user?.data?.resumes?.length ?? 0).toString()),
        ('Ko‘rish'.tr, funcController.meStats.value.data?.totalViews ?? '—'),
      ];
      final colors = Theme.of(context).colorScheme;
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color ?? colors.surfaceContainer,
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                SizedBox(
                  height: 38,
                  child: VerticalDivider(
                    width: 1,
                    color: colors.outlineVariant,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      items[i].$2.toString(),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      items[i].$1,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurface.withValues(alpha: .6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildCompletion(UserMe? user) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final completion = _profileCompletion(user);
    return Material(
      color: theme.cardTheme.color ?? colors.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        onTap: () => Get.to(() => const EditProfileScreen()),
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
                    onPressed: () => Get.to(() => const EditProfileScreen()),
                    child: Text(
                      (completion >= 100 ? 'Tahrirlash' : 'To‘ldirish').tr,
                    ),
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

  List<Widget> _contactAndPrivacyTiles(UserMe? user) {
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
      AppTile(
        grouped: true,
        icon: LucideIcons.lockKeyhole,
        title: 'Xavfsizlik va Maxfiylik'.tr,
        subtitle: 'Hisobingizni himoyalash'.tr,
        onTap: () => Get.to(() => PrivacyScreen()),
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
                          if (email.isEmpty)
                            return 'Email manzilini kiriting'.tr;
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
