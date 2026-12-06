import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../config/theme/app_colors.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/user_me.dart';
import '../../../core/services/show_toast.dart';
import 'edit_profile_screen.dart';
import 'privacy_screen.dart';
import 'my_resumes_screen.dart';
import 'my_posts_screen.dart';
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

  bool _phoneAlreadyShownAsAuthInfo(UserMe? user) {
    final phone = _phoneNumber(user);
    final authInfo = _getAuthInfo(user);
    if (phone == 'Kiritilmagan'.tr || authInfo == 'Ma’lumot yo‘q'.tr) {
      return false;
    }
    final phoneDigits = phone.replaceAll(RegExp(r'\D'), '');
    final authDigits = authInfo.replaceAll(RegExp(r'\D'), '');
    return phoneDigits.length >= 9 && phoneDigits == authDigits;
  }

  String _getAuthInfo(UserMe? user) {
    if (user?.data?.authProviders?.isNotEmpty ?? false) {
      final provider = user!.data!.authProviders!.first;
      return provider.email ?? provider.providersUserId ?? 'Ma’lumot yo‘q'.tr;
    }
    return 'Ma’lumot yo‘q'.tr;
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

      final content = ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          widget.embedded ? 110 + MediaQuery.paddingOf(context).bottom : 28,
        ),
        children: [
          AppReveal(child: _buildHeader(user)),
          const SizedBox(height: 12),
          AppReveal(delay: AppReveal.step(1), child: _buildCompletion(user)),
          const SizedBox(height: 18),
          AppSectionLabel(text: 'Tezkor statistika'.tr),
          AppReveal(delay: AppReveal.step(1), child: _buildStats(user)),
          const SizedBox(height: 14),
          AppSectionLabel(text: 'Faoliyatim'.tr),
          AppTile(
            icon: LucideIcons.megaphone,
            title: 'E’lonlarim'.tr,
            subtitle: 'Ko‘rishlar, tahrirlash va e’lon holati'.tr,
            onTap: () => Get.to(() => const MyPostsScreen()),
          ),
          AppTile(
            icon: LucideIcons.fileText,
            title: 'Rezyumelarim'.tr,
            subtitle: 'Rezyumelarni yaratish va boshqarish'.tr,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${user?.data?.resumes?.length ?? 0}/5',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            onTap: () => Get.to(() => const MyResumesScreen()),
          ),
          AppTile(
            icon: LucideIcons.wrench,
            title: 'Xizmat profilim va buyurtmalar'.tr,
            subtitle:
                'Xizmatlaringiz, holatingiz va buyurtmalarni boshqaring'.tr,
            onTap: () => Get.to(() => const ServiceProviderScreen()),
          ),
          const SizedBox(height: 4),
          AppSectionLabel(text: 'Tezkor funksiyalar'.tr),
          _buildQuickAccess(user),
          const SizedBox(height: 10),
          AppTile(
            icon: LucideIcons.headset,
            title: 'Qo‘llab-quvvatlash'.tr,
            subtitle: 'Telefon yoki Telegram orqali bog‘lanish'.tr,
            onTap: () => Get.to(() => const SupportScreen()),
          ),
          const SizedBox(height: 10),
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
    final joined = data?.createdAt?.split('T').first;
    final location =
        data?.district == null
            ? 'Manzil kiritilmagan'.tr
            : '${data!.district!.name}, ${data.district!.region?.name ?? ''}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors.primary,
            Color.lerp(colors.primary, Colors.black, .24)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusCard + 4),
        border: Border.all(color: colors.onPrimary.withValues(alpha: .16)),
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
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.primary.withValues(alpha: .4),
                        // Avatar ring stays visible on the blue profile card.
                        width: 2,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child:
                        imageUrl == null
                            ? Container(
                              color: colors.onPrimary.withValues(alpha: .14),
                              alignment: Alignment.center,
                              child: Text(
                                fullName.isEmpty
                                    ? '?'
                                    : fullName.substring(0, 1).toUpperCase(),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: colors.onPrimary,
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
                                          ?.copyWith(color: colors.onPrimary),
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
                        color: colors.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getAuthInfo(user),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onPrimary.withValues(alpha: .88),
                      ),
                    ),
                    if (!_phoneAlreadyShownAsAuthInfo(user)) ...[
                      const SizedBox(height: 2),
                      Text(
                        _phoneNumber(user),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onPrimary.withValues(alpha: .82),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => Get.to(() => const EditProfileScreen()),
                      icon: const Icon(LucideIcons.pencil, size: 14),
                      label: Text('Tahrirlash'.tr),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.onPrimary,
                        side: BorderSide(
                          color: colors.onPrimary.withValues(alpha: .45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: colors.onPrimary.withValues(alpha: .18)),
          const SizedBox(height: 11),
          Row(
            children: [
              Icon(LucideIcons.mapPin, size: 16, color: colors.onPrimary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onPrimary.withValues(alpha: .9),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(LucideIcons.calendarDays, size: 16, color: colors.onPrimary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  joined == null
                      ? 'Sana kiritilmagan'.tr
                      : '${'A’zo bo‘lgan sana'.tr}: $joined',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onPrimary.withValues(alpha: .9),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Uchta koʻrsatkich.
  Widget _buildStats(UserMe? user) {
    return Obx(() {
      final items = [
        (
          LucideIcons.briefcaseBusiness,
          'E’lonlar'.tr,
          funcController.meStats.value.data?.postcount ?? '—',
        ),
        (
          LucideIcons.heart,
          'Saqlanganlar'.tr,
          funcController.wishList.length.toString(),
        ),
        (
          LucideIcons.fileText,
          'Rezyumelar'.tr,
          (user?.data?.resumes?.length ?? 0).toString(),
        ),
        (
          LucideIcons.eye,
          'Ko‘rishlar'.tr,
          funcController.meStats.value.data?.totalViews ?? '—',
        ),
      ];
      return Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(
              child: _StatCard(
                icon: items[i].$1,
                title: items[i].$2,
                value: items[i].$3,
              ),
            ),
          ],
        ],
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

  Widget _buildQuickAccess(UserMe? user) {
    return Column(
      children: [
        AppReveal(
          delay: AppReveal.step(3),
          child: AppTile(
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
        ),
        AppReveal(
          delay: AppReveal.step(4),
          child: AppTile(
            icon: LucideIcons.mail,
            title: 'Email manzil'.tr,
            subtitle: _emailAddress(user),
            onTap: () => _editContactEmail(user),
          ),
        ),
        AppReveal(
          delay: AppReveal.step(5),
          child: AppTile(
            icon: LucideIcons.lockKeyhole,
            title: 'Xavfsizlik va Maxfiylik'.tr,
            subtitle: 'Hisobingizni himoyalash'.tr,
            onTap: () => Get.to(() => PrivacyScreen()),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildPersonalInfo(UserMe? user) {
    final items = <({IconData icon, String title, String value})>[
      (
        icon: LucideIcons.mapPin,
        title: 'Manzil'.tr,
        value:
            user?.data?.district != null
                ? '${user!.data!.district!.name}, ${user.data!.district!.region!.name}'
                : 'Manzil kiritilmagan',
      ),
      (
        icon: LucideIcons.user,
        title: 'Jins'.tr,
        value:
            user?.data?.gender == 'MALE'
                ? 'Erkak'.tr
                : user?.data?.gender == 'FEMALE'
                ? 'Ayol'.tr
                : 'Kiritilmagan'.tr,
      ),
      (
        icon: LucideIcons.calendar,
        title: 'Tug‘ilgan sana'.tr,
        value: user?.data?.birthDate ?? 'Kiritilmagan'.tr,
      ),
      (
        icon: LucideIcons.check,
        title: 'Tasdiqlangan'.tr,
        value: user?.data?.verified == true ? 'Ha'.tr : 'Yo‘q'.tr,
      ),
      (
        icon: LucideIcons.userCheck,
        title: 'Rol'.tr,
        value: user?.data?.role ?? 'Kiritilmagan'.tr,
      ),
      (
        icon: LucideIcons.clock,
        title: 'Ro‘yxatdan o‘tgan sana'.tr,
        value:
            user?.data?.createdAt != null
                ? user!.data!.createdAt!.split('T')[0]
                : 'Kiritilmagan'.tr,
      ),
    ];

    return [
      for (var i = 0; i < items.length; i++)
        AppReveal(
          delay: AppReveal.step(i + 3),
          child: AppTile(
            icon: items[i].icon,
            title: items[i].title,
            subtitle: items[i].value,
          ),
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

  Future<void> _deleteAccount() async {
    final theme = Theme.of(context);

    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: Row(
          children: [
            Icon(LucideIcons.triangleAlert, color: AppColors.red, size: 21),
            const SizedBox(width: 10),
            Text('Hisobni o‘chirish'.tr, style: theme.textTheme.titleLarge),
          ],
        ),
        content: Text(
          'Rostdan ham hisobingizni o‘chirmoqchimisiz?'.tr,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('Bekor qilish'.tr),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
            child: const Text('O‘chirish'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // await apiController.deleteAccount(); // Hisobni o'chirish funksiyasi
    }
  }
}

/// Bitta koʻrsatkich katakchasi.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: colors.onSurface.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 19, color: colors.primary),
          const SizedBox(height: 9),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall?.copyWith(fontSize: 19),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              color: colors.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Profil suratini butun ekranda koʻrsatish.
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
