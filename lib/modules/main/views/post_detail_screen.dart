import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_animations/flutter_map_animations.dart';
import 'package:ishtopchi/common/widgets/map_launcher_bottom_sheet.dart';
import 'package:ishtopchi/core/services/show_toast.dart';
import 'package:ishtopchi/modules/profile/views/create_resume_screen.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import '../../../core/utils/breakpoints.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/premium_components.dart';
import '../../../common/widgets/map_attribution.dart';
import '../../../config/theme/app_colors.dart';
import '../../../config/theme/app_dimensions.dart';
import '../../../config/theme/app_theme.dart';
import '../../../config/routes/app_routes.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../controllers/theme_controller.dart';
import '../../../core/models/post_model.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/salary_format.dart';
import '../controllers/post_detail_controller.dart';

class PostDetailScreen extends StatefulWidget {
  final PostInterface post;

  const PostDetailScreen({super.key, required this.post});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen>
    with TickerProviderStateMixin {
  final FuncController funcController = Get.find<FuncController>();
  final ApiController apiController = Get.find<ApiController>();
  final ThemeController themeController = Get.find<ThemeController>();
  late final PostDetailController controller;
  late final AnimatedMapController mapController;
  Map<String, dynamic>? serviceSummary;
  bool serviceSummaryLoading = false;
  bool serviceSummaryFailed = false;
  Map<String, dynamic>? myReport;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PostDetailController());
    mapController = AnimatedMapController(vsync: this);
    final latitude =
        widget.post.location?.latitude is String
            ? double.tryParse(widget.post.location!.latitude!)
            : widget.post.location?.latitude as double?;
    final longitude =
        widget.post.location?.longitude is String
            ? double.tryParse(widget.post.location!.longitude!)
            : widget.post.location?.longitude as double?;
    if (latitude != null && longitude != null) {
      controller.setInitialLocation(LatLng(latitude, longitude));
    }
    ApiController().fetchPostById(widget.post.id!.toInt());
    if (funcController.getToken()?.isNotEmpty == true) {
      apiController
          .fetchMyPostReport(widget.post.id!.toInt())
          .then((report) {
            if (mounted) setState(() => myReport = report);
          })
          .catchError((_) {});
    }
    final providerId = widget.post.serviceProvider?.id;
    if (widget.post.postType == 'SERVICE' && providerId != null) {
      serviceSummaryLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadServiceSummary(providerId);
      });
    }
  }

  Future<void> _loadServiceSummary(int providerId) async {
    setState(() {
      serviceSummaryLoading = true;
      serviceSummaryFailed = false;
    });
    try {
      final value = await apiController.fetchServiceProviderSummary(providerId);
      if (mounted) setState(() => serviceSummary = value);
    } catch (_) {
      if (mounted) setState(() => serviceSummaryFailed = true);
    } finally {
      if (mounted) setState(() => serviceSummaryLoading = false);
    }
  }

  @override
  void dispose() {
    mapController.dispose();
    Get.delete<PostDetailController>();
    super.dispose();
  }

  Future<void> _openAreaOnMap() async {
    final area = [
      widget.post.district?.name,
      widget.post.district?.region?.name,
      widget.post.location?.title,
      'O‘zbekiston',
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(', ');
    final uri = Uri.https('www.openstreetmap.org', '/search', {'query': area});
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      ShowToast.show('Xatolik', 'Xaritani ochib bo‘lmadi', 0, 0);
    }
  }

  String _postedAt(String raw) {
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return raw;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)}.${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  void _showComplaintDialog(
    BuildContext context,
    ApiController apiController,
    int postId,
  ) {
    final TextEditingController complaintController = TextEditingController();
    var submitting = false;
    String? error;

    Get.dialog(
      StatefulBuilder(
        builder:
            (dialogContext, setDialogState) => _DialogShell(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(
                    builder:
                        (context) => Text(
                          'Shikoyat qilish'.tr,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                  ),
                  const SizedBox(height: 14),
                  // Shikoyat matnini yozish
                  TextField(
                    controller: complaintController,
                    maxLines: 4,
                    maxLength: 500,
                    // Chegara, toʼldirish va matn uslubi mavzudan keladi.
                    decoration: InputDecoration(
                      hintText: 'Shikoyat matnini kiriting'.tr,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  // Tugmalar
                  _DialogActions(
                    cancelLabel: 'Bekor qilish'.tr,
                    onCancel: () {
                      if (!submitting) {
                        Navigator.of(dialogContext, rootNavigator: true).pop();
                      }
                    },
                    confirmLabel: submitting ? 'Yuborilmoqda…' : 'Yuborish'.tr,
                    onConfirm: () async {
                      if (submitting) return;
                      final message = complaintController.text.trim();
                      if (message.isEmpty) {
                        setDialogState(
                          () => error = 'Iltimos, shikoyat matnini kiriting'.tr,
                        );
                        return;
                      }
                      if (funcController.getToken()?.isNotEmpty != true) {
                        setDialogState(
                          () =>
                              error =
                                  'Shikoyat yuborish uchun hisobingizga kiring.',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        error = null;
                      });
                      try {
                        final report = await apiController.reportPost(
                          postId,
                          message,
                        );
                        if (mounted) setState(() => myReport = report);
                        if (dialogContext.mounted)
                          Navigator.of(
                            dialogContext,
                            rootNavigator: true,
                          ).pop();
                      } catch (_) {
                        if (dialogContext.mounted)
                          setDialogState(() {
                            submitting = false;
                            error =
                                'Shikoyat yuborilmadi. Qayta urinib ko‘ring.';
                          });
                      }
                    },
                  ),
                ],
              ),
            ),
      ),
    ).whenComplete(complaintController.dispose);
  }

  void _showLoginPromptDialog(BuildContext context) {
    Get.dialog(
      _DialogShell(
        child: Builder(
          builder: (context) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Icon
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.lock,
                    size: 24,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 18),
                // Sarlavha
                Text(
                  'Ro‘yxatdan o‘tish talab qilinadi'.tr,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                // Tavsif
                Text(
                  'To‘liq funksiyalardan foydalanish uchun ro‘yxatdan o‘ting yoki hisobingizga kiring.'
                      .tr,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface.withValues(alpha: 0.6),
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                // Tugmalar
                _DialogActions(
                  cancelLabel: 'Bekor qilish'.tr,
                  onCancel:
                      () => Navigator.of(context, rootNavigator: true).pop(),
                  confirmLabel: 'Kirish'.tr,
                  onConfirm: () {
                    Navigator.of(context, rootNavigator: true).pop();
                    Get.offNamed('/login');
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showApplicationDialog(
    BuildContext context,
    ApiController apiController,
    int postId,
  ) {
    final FuncController funcController = Get.find<FuncController>();
    final TextEditingController messageController = TextEditingController();
    final RxInt selectedResumeId = (-1).obs; // Tanlangan resume IDsi
    final ScrollController scrollController = ScrollController();
    final GlobalKey messageFieldKey = GlobalKey();
    final RxBool isLoading = true.obs; // Local loading flag - starts as true
    final RxBool hasLoaded =
        false.obs; // Flag to track if initial load completed

    // Resumelarni faqat bir marta olish - dialog ochilgandan keyin
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!hasLoaded.value) {
        hasLoaded.value = true;
        await apiController.fetchMeResumes(page: 1, limit: 100);
        isLoading.value = false;
      }
    });

    Get.dialog(
      _DialogShell(
        maxHeightFactor: 0.85,
        child: Builder(
          builder: (context) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Sarlavha va tugma
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Murojaat qilish'.tr,
                              style: theme.textTheme.titleLarge,
                            ),
                            IconButton(
                              onPressed:
                                  () =>
                                      Navigator.of(
                                        context,
                                        rootNavigator: true,
                                      ).pop(),
                              icon: Icon(
                                LucideIcons.x,
                                color: colors.onSurface.withValues(alpha: 0.55),
                                size: 19,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              splashRadius: 20,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Resume tanlash
                        Obx(() {
                          // Show loading state while loading or when hasn't loaded yet
                          if (isLoading.value) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 44),
                              child: Column(
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: colors.primary,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Rezyumelar yuklanmoqda...'.tr,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurface.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          // Show empty state only after loading is complete and resumes are empty
                          if (funcController.resumes.isEmpty &&
                              hasLoaded.value) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 28,
                              ),
                              decoration: BoxDecoration(
                                color: colors.onSurface.withValues(
                                  alpha: 0.035,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusCard,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: colors.primary.withValues(
                                        alpha: 0.10,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      LucideIcons.fileText,
                                      size: 22,
                                      color: colors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Rezyumelar mavjud emas'.tr,
                                    style: theme.textTheme.titleMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Murojaat qilish uchun rezyume yaratishingiz kerak'
                                        .tr,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurface.withValues(
                                        alpha: 0.55,
                                      ),
                                      height: 1.45,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 18),
                                  AppButton(
                                    label: 'Yangi rezyume qo‘shish'.tr,
                                    leading: const Icon(LucideIcons.plus),
                                    filled: true,
                                    onPressed: () {
                                      Navigator.of(
                                        context,
                                        rootNavigator: true,
                                      ).pop();
                                      Future.delayed(
                                        const Duration(milliseconds: 300),
                                        () {
                                          Get.to(() => CreateResumeScreen());
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          }
                          return SizedBox(
                            height: (funcController.resumes.length * 96.0 + 44)
                                .clamp(132.0, 260.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Rezyume ro‘yxati sarlavhasi
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.fileText,
                                      size: 15,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Rezyume tanlang'.tr,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.primary.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        '${funcController.resumes.length}',
                                        style: TextStyle(
                                          color: colors.primary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                // Rezyume kartalari
                                Expanded(
                                  child: Obx(() {
                                    // Trigger rebuild when selectedResumeId changes
                                    selectedResumeId.value;
                                    return ListView.separated(
                                      shrinkWrap: true,
                                      itemCount: funcController.resumes.length,
                                      separatorBuilder:
                                          (context, index) =>
                                              const SizedBox(height: 10),
                                      itemBuilder: (context, index) {
                                        final resume =
                                            funcController.resumes[index];
                                        return _ResumeCard(
                                          title: resume.title ?? 'Noma’lum'.tr,
                                          content: resume.content,
                                          educationCount:
                                              resume.education?.length ?? 0,
                                          experienceCount:
                                              resume.experience?.length ?? 0,
                                          createdAt:
                                              resume.createdAt == null
                                                  ? null
                                                  : _formatDate(
                                                    resume.createdAt!,
                                                  ),
                                          isSelected:
                                              selectedResumeId.value ==
                                              resume.id,
                                          onTap:
                                              () =>
                                                  selectedResumeId.value =
                                                      resume.id!,
                                        );
                                      },
                                    );
                                  }),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 16),
                        // Xabar yozish
                        TextField(
                          key: messageFieldKey,
                          controller: messageController,
                          maxLength: 2000,
                          maxLines: 3,
                          textInputAction: TextInputAction.done,
                          onTap: () {
                            // Scroll to the message field when tapped
                            Future.delayed(
                              const Duration(milliseconds: 300),
                              () {
                                if (!scrollController.hasClients) return;
                                scrollController.animateTo(
                                  scrollController.position.maxScrollExtent,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              },
                            );
                          },
                          onSubmitted: (_) {
                            // Prevent page refresh and resume reload when done button is pressed
                            // Use WidgetsBinding to ensure unfocus works properly
                            WidgetsBinding.instance.focusManager.primaryFocus
                                ?.unfocus();
                          },
                          // Chegara, toʼldirish va matn uslubi mavzudan keladi.
                          decoration: InputDecoration(
                            labelText: 'Xabar'.tr,
                            hintText: 'Murojaat matnini kiriting...'.tr,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Yuborish tugmasi klaviatura ochilganda ham ko‘rinadi.
                _DialogActions(
                  cancelLabel: 'Bekor qilish'.tr,
                  onCancel:
                      () => Navigator.of(context, rootNavigator: true).pop(),
                  confirmLabel: 'Yuborish'.tr,
                  confirmIcon: LucideIcons.send,
                  onConfirm: () async {
                    if (selectedResumeId.value == -1) {
                      ShowToast.show(
                        'Xatolik'.tr,
                        'Iltimos, rezyume tanlang'.tr,
                        1,
                        1,
                      );
                      return;
                    }
                    final roomId = await apiController.createApplication(
                      postId,
                      messageController.text,
                      selectedResumeId.value,
                    );
                    if (!context.mounted || roomId == null) return;
                    Navigator.of(context, rootNavigator: true).pop();
                    final room = await apiController.fetchChatRoom(roomId);
                    Get.toNamed(AppRoutes.messagesDetail, arguments: room);
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Bugun'.tr;
      } else if (difference.inDays == 1) {
        return 'Kecha'.tr;
      } else if (difference.inDays < 7) {
        return '${difference.inDays} ${'kun oldin'.tr}';
      } else if (difference.inDays < 30) {
        final weeks = (difference.inDays / 7).floor();
        return '$weeks ${'hafta oldin'.tr}';
      } else {
        return '${date.day}.${date.month}.${date.year}';
      }
    } catch (e) {
      return dateString;
    }
  }

  String _maskPhoneNumber(String phone) {
    // Uzbek phone format: +998 XX XXX XX XX
    if (phone.startsWith('+998')) {
      return '+998 ** *** ** **';
    } else {
      // Fallback for other formats
      return phone.replaceAll(RegExp(r'\d'), '*');
    }
  }

  Future<void> _showPhoneActions(BuildContext context, String rawPhone) async {
    final phone = rawPhone.replaceAll(RegExp(r'[^\d+]'), '');
    if (phone.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      builder:
          (sheetContext) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.phone),
                  title: const Text('Qo‘ng‘iroq qilish'),
                  subtitle: Text(rawPhone),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    try {
                      final opened = await launchUrl(
                        Uri(scheme: 'tel', path: phone),
                        mode: LaunchMode.externalApplication,
                      );
                      if (opened && widget.post.id != null) {
                        await apiController.recordPhoneInterest(
                          widget.post.id!,
                        );
                      }
                    } catch (_) {
                      Get.snackbar('Xatolik', 'Telefon ilovasi ochilmadi');
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(LucideIcons.copy),
                  title: const Text('Raqamni nusxalash'),
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: phone));
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ),
    );
  }

  void _moveMap(LatLng point, double zoom) => mapController.animateTo(
    dest: point,
    zoom: zoom,
    duration: const Duration(milliseconds: 900),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Obx(
      () => Scaffold(
        backgroundColor: AppColors.backgroundColor,
        // Panel uslubi mavzudagi `appBarTheme` dan keladi.
        appBar: AppBar(
          title: Text('E’lon tafsilotlari'.tr),
          actions: [
            Obx(() {
              final isFavorite = funcController.wishList.any(
                (w) => w.id == widget.post.id,
              );
              return IconButton(
                icon: AnimatedScale(
                  // Saralanganga qoʻshilganda belgi yengil "urib" qoʻyadi.
                  scale: isFavorite ? 1.12 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    widget.post.postType == 'SERVICE'
                        ? (isFavorite ? Icons.favorite : Icons.favorite_border)
                        : (isFavorite
                            ? LucideIcons.bookmarkCheck
                            : LucideIcons.bookmark),
                    color:
                        isFavorite
                            ? (widget.post.postType == 'SERVICE'
                                ? AppColors.red
                                : AppColors.primaryNavy)
                            : AppColors.textSecondaryColor,
                    size: 22,
                  ),
                ),
                onPressed: () async {
                  if (isFavorite) {
                    await apiController.removeFromWishlist(
                      widget.post.id!.toInt(),
                    );
                  } else {
                    await apiController.addToWishlist(widget.post.id!.toInt());
                  }
                },
              );
            }),
          ],
        ),
        body: AppContentWidth(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingMedium,
              vertical: AppDimensions.paddingSmall,
            ),
            child: AnimationLimiter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: AnimationConfiguration.toStaggeredList(
                  duration: const Duration(milliseconds: 200),
                  childAnimationBuilder:
                      (widget) => SlideAnimation(
                        verticalOffset: 30.0,
                        child: FadeInAnimation(child: widget),
                      ),
                  children: [
                    // 1. Surat
                    if (widget.post.postType == 'SERVICE' &&
                        widget.post.pictureUrl?.isNotEmpty == true)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Ustaning ish namunasi',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (widget.post.pictureUrl != null &&
                        widget.post.pictureUrl!.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: Responsive.scaleHeight(200, context),
                          width: double.infinity,
                          child: CachedNetworkImage(
                            imageUrl:
                                widget.post.pictureUrl!.startsWith('http')
                                    ? widget.post.pictureUrl!
                                    : 'https://ishtopchi.uz${widget.post.pictureUrl}',
                            fit: BoxFit.cover,
                            placeholder:
                                (context, url) => Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.iconColor,
                                    strokeWidth: 2,
                                  ),
                                ),
                            errorWidget:
                                (context, url, error) => Container(
                                  height: Responsive.scaleHeight(200, context),
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: AppColors.cardColor,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      LucideIcons.imageOff,
                                      size: Responsive.scaleFont(48, context),
                                      color: AppColors.textSecondaryColor,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                      ),
                    SizedBox(height: AppDimensions.paddingMedium),
                    // 2. Sarlavha
                    Text(
                      widget.post.title ?? 'Noma’lum'.tr,
                      style: Theme.of(context).textTheme.headlineMedium,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    if (widget.post.postType == 'SERVICE') ...[
                      _serviceProviderSummary(context),
                      const SizedBox(height: 12),
                      _serviceActions(context),
                      const SizedBox(height: 12),
                    ],
                    // 3. Ish turi va bandlik turi — yorliqlar sifatida
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (widget.post.jobType != null)
                          _DetailChip(
                            icon: LucideIcons.briefcaseBusiness,
                            label: _jobTypeLabel(widget.post.jobType),
                          ),
                        if (widget.post.employmentType != null)
                          _DetailChip(
                            icon: LucideIcons.briefcase,
                            label: _employmentTypeLabel(
                              widget.post.employmentType,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // 4-5. Ish haqi, joylashuv va sana — bitta kartada
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.cardColor,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusCard,
                        ),
                        border: Border.all(
                          color: AppColors.textColor.withValues(alpha: 0.08),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Maosh yoki xizmat narxi — eʼlonning muhim raqami.
                          Row(
                            children: [
                              Icon(
                                LucideIcons.wallet,
                                size: 17,
                                color: AppColors.primaryColor,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  widget.post.postType == 'SERVICE'
                                      ? _servicePriceLabel()
                                      : _jobSalaryLabel(),
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(color: AppColors.primaryColor),
                                ),
                              ),
                            ],
                          ),
                          Divider(
                            height: 20,
                            thickness: 1,
                            color: AppColors.textColor.withValues(alpha: 0.08),
                          ),
                          _DetailRow(
                            icon: LucideIcons.mapPin,
                            text:
                                widget.post.district?.name ??
                                widget.post.location?.title ??
                                'Noma’lum tuman'.tr,
                          ),
                          if (widget.post is Data &&
                              (widget.post as Data).serviceScope != null) ...[
                            const SizedBox(height: 10),
                            _DetailRow(
                              icon: LucideIcons.map,
                              text: switch ((widget.post as Data)
                                  .serviceScope) {
                                'COUNTRY' => 'Xizmat hududi: Butun O‘zbekiston',
                                'REGION' => 'Xizmat hududi: Butun viloyat',
                                _ => 'Xizmat hududi: Shahar yoki tuman',
                              },
                            ),
                          ],
                          if (widget.post.postType == 'SERVICE' &&
                              widget.post.serviceWorkHours?.trim().isNotEmpty ==
                                  true) ...[
                            const SizedBox(height: 10),
                            _DetailRow(
                              icon: LucideIcons.clock,
                              text:
                                  'Ish vaqti: ${widget.post.serviceWorkHours}',
                            ),
                          ],
                          if (widget.post.createdAt != null) ...[
                            const SizedBox(height: 10),
                            _DetailRow(
                              icon: LucideIcons.calendar,
                              text:
                                  '${'Joylashtirilgan'.tr}: ${_postedAt(widget.post.createdAt!)}',
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: AppDimensions.paddingMedium),
                    // 6. Tavsif
                    if (widget.post.postType != 'SERVICE')
                      _SectionLabel(text: 'Ish tavsifi va talablar'.tr),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.cardColor,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusCard,
                        ),
                        border: Border.all(
                          color: AppColors.textColor.withValues(alpha: 0.08),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        widget.post.content ?? 'Tavsif yo‘q'.tr,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          height: 1.6,
                          color: AppColors.textSecondaryColor,
                        ),
                      ),
                    ),
                    SizedBox(height: AppDimensions.paddingMedium),
                    // 7. Bog‘lanish uchun
                    if (widget.post.postType != 'SERVICE')
                      _SectionLabel(text: 'Bog‘lanish uchun'.tr),
                    if (widget.post.postType != 'SERVICE' &&
                        widget.post.phoneNumber != null)
                      _ContactTile(
                        icon: LucideIcons.phone,
                        text:
                            funcController.globalToken.value.isNotEmpty
                                ? widget.post.phoneNumber!
                                : _maskPhoneNumber(widget.post.phoneNumber!),
                        onTap: () async {
                          if (funcController.globalToken.value.isNotEmpty) {
                            await _showPhoneActions(
                              context,
                              widget.post.phoneNumber!,
                            );
                          } else {
                            _showLoginPromptDialog(context);
                          }
                        },
                      ),
                    if (widget.post.postType != 'SERVICE' &&
                        widget.post.email != null)
                      _ContactTile(
                        icon: LucideIcons.mail,
                        text: widget.post.email!,
                        onTap: () async {
                          final url = Uri.parse('mailto:${widget.post.email}');
                          if (await canLaunchUrl(url)) {
                            await launchUrl(url);
                          } else {
                            Get.snackbar(
                              'Xato'.tr,
                              'Email yuborib bo‘lmadi'.tr,
                            );
                          }
                        },
                      ),
                    SizedBox(height: AppDimensions.paddingMedium),
                    if (widget.post.postType != 'SERVICE')
                      AnimationConfiguration.staggeredList(
                        position: 10, // Mos index
                        duration: const Duration(milliseconds: 200),
                        child: SlideAnimation(
                          verticalOffset: 30.0,
                          child: FadeInAnimation(
                            child: PremiumButton(
                              label: 'Ariza yuborish'.tr,
                              icon: LucideIcons.send,
                              onPressed: () async {
                                if (funcController
                                    .globalToken
                                    .value
                                    .isNotEmpty) {
                                  if (widget.post.postType == 'SERVICE') {
                                    _showServiceOrderDialog(
                                      context,
                                      widget.post.id!.toInt(),
                                    );
                                  } else {
                                    try {
                                      final room = await apiController
                                          .findChatForPost(widget.post.id!);
                                      if (!context.mounted) return;
                                      if (room != null) {
                                        Get.toNamed(
                                          AppRoutes.messagesDetail,
                                          arguments: room,
                                        );
                                      } else {
                                        _showApplicationDialog(
                                          context,
                                          apiController,
                                          widget.post.id!,
                                        );
                                      }
                                    } catch (_) {
                                      if (context.mounted) {
                                        Get.snackbar(
                                          'Xatolik',
                                          'Suhbat tekshirilmadi. Qayta urinib ko‘ring.',
                                        );
                                      }
                                    }
                                  }
                                } else {
                                  _showLoginPromptDialog(context);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    SizedBox(height: AppDimensions.paddingMedium),
                    // 8. Foydalanuvchi ismi
                    _SectionLabel(text: 'E’lon egasi'.tr),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.onSurface.withValues(alpha: 0.035),
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusControl,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 21,
                            backgroundImage:
                                widget.post.user?.profilePicture != null
                                    ? NetworkImage(
                                      funcController.getProfileUrl(
                                        widget.post.user!.profilePicture,
                                      ),
                                    )
                                    : null,
                            backgroundColor: colors.primary.withValues(
                              alpha: 0.12,
                            ),
                            child:
                                widget.post.user?.profilePicture == null
                                    ? Icon(
                                      LucideIcons.user,
                                      size: 19,
                                      color: colors.primary,
                                    )
                                    : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${widget.post.user?.firstName ?? ''} ${widget.post.user?.lastName ?? ''}'
                                        .trim(),
                                    style: theme.textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (widget.post.user?.verified == true) ...[
                                  const SizedBox(width: 5),
                                  Tooltip(
                                    message: 'Tasdiqlangan foydalanuvchi'.tr,
                                    child: Icon(
                                      LucideIcons.badgeCheck,
                                      size: 17,
                                      color: colors.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: AppDimensions.paddingMedium),
                    // 9. Xarita - faqat ro'yxatdan o'tgan foydalanuvchilar uchun
                    Obx(
                      () =>
                          funcController.globalToken.value.isNotEmpty
                              ? controller.selectedLocation.value == null
                                  ? ListTile(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusCard,
                                      ),
                                    ),
                                    tileColor: colors.surfaceContainer,
                                    leading: Icon(
                                      LucideIcons.mapPin,
                                      color: colors.primary,
                                    ),
                                    title: Text(
                                      widget.post.district?.name ??
                                          widget.post.district?.region?.name ??
                                          widget.post.location?.title ??
                                          'Joylashuv',
                                    ),
                                    subtitle: const Text('Xaritada ko‘rish'),
                                    trailing: const Icon(
                                      LucideIcons.chevronRight,
                                    ),
                                    onTap: _openAreaOnMap,
                                  )
                                  : Container(
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusCard,
                                      ),
                                      border: Border.all(
                                        color: colors.onSurface.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                                    ),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.translucent,
                                      onTap: () {
                                        final location =
                                            controller.selectedLocation.value;
                                        if (location != null) {
                                          MapLauncherBottomSheet.show(
                                            context: context,
                                            coordinates: location,
                                            title:
                                                widget.post.district?.name ??
                                                widget.post.location?.title ??
                                                'Joylashuv',
                                          );
                                        }
                                      },
                                      child: SizedBox(
                                        height: Responsive.scaleHeight(
                                          300,
                                          context,
                                        ),
                                        child: FlutterMap(
                                          mapController:
                                              mapController.mapController,
                                          options: MapOptions(
                                            initialCenter:
                                                controller
                                                    .selectedLocation
                                                    .value ??
                                                LatLng(41.3111, 69.2401),
                                            initialZoom:
                                                controller.currentZoom.value,
                                            onMapReady: () {
                                              controller.isMapReady.value =
                                                  true;
                                            },
                                            onTap: (tapPosition, point) {
                                              final location =
                                                  controller
                                                      .selectedLocation
                                                      .value;
                                              if (location != null) {
                                                MapLauncherBottomSheet.show(
                                                  context: context,
                                                  coordinates: location,
                                                  title:
                                                      widget
                                                          .post
                                                          .district
                                                          ?.name ??
                                                      widget
                                                          .post
                                                          .location
                                                          ?.title ??
                                                      'Joylashuv',
                                                );
                                              }
                                            },
                                            interactionOptions:
                                                const InteractionOptions(
                                                  flags: InteractiveFlag.none,
                                                ),
                                          ),
                                          children: [
                                            TileLayer(
                                              urlTemplate:
                                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                              userAgentPackageName:
                                                  'torex.top.ishtopchi',
                                              tileProvider: NetworkTileProvider(
                                                headers: {
                                                  'User-Agent':
                                                      'IshTopchi/1.1.3 (+https://ishtopchi.uz)',
                                                },
                                              ),
                                            ),
                                            Obx(
                                              () => MarkerLayer(
                                                markers: [
                                                  if (controller
                                                          .currentLocation
                                                          .value !=
                                                      null)
                                                    Marker(
                                                      width: 38.0,
                                                      height: 38.0,
                                                      point:
                                                          controller
                                                              .currentLocation
                                                              .value!,
                                                      child: const AppMapPin(
                                                        accent: false,
                                                      ),
                                                    ),
                                                  Marker(
                                                    width: 38.0,
                                                    height: 38.0,
                                                    point:
                                                        controller
                                                            .selectedLocation
                                                            .value ??
                                                        LatLng(
                                                          41.3111,
                                                          69.2401,
                                                        ),
                                                    child: GestureDetector(
                                                      onTap: () {
                                                        final location =
                                                            controller
                                                                .selectedLocation
                                                                .value;
                                                        if (location != null) {
                                                          MapLauncherBottomSheet.show(
                                                            context: context,
                                                            coordinates:
                                                                location,
                                                            title:
                                                                widget
                                                                    .post
                                                                    .district
                                                                    ?.name ??
                                                                widget
                                                                    .post
                                                                    .location
                                                                    ?.title ??
                                                                'Joylashuv',
                                                          );
                                                        }
                                                      },
                                                      child: const AppMapPin(),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const AppMapAttribution(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                              : const SizedBox.shrink(),
                    ),
                    SizedBox(height: AppDimensions.paddingLarge),
                    // 10. ID, Ko‘rishlar, Shikoyat
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.onSurface.withValues(alpha: 0.07),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _MetaItem(
                          icon: LucideIcons.hash,
                          text: '${widget.post.id ?? 'Noma’lum'.tr}',
                        ),
                        const SizedBox(width: 18),
                        _MetaItem(
                          icon: LucideIcons.eye,
                          text: '${widget.post.views ?? 0} ${'ko‘rish'.tr}',
                        ),
                        const Spacer(),
                        if (widget.post.postType == 'SERVICE')
                          TextButton.icon(
                            onPressed:
                                myReport?['status'] == 'PENDING'
                                    ? null
                                    : () => _showComplaintDialog(
                                      context,
                                      apiController,
                                      widget.post.id!,
                                    ),
                            icon: const Icon(LucideIcons.circleAlert, size: 15),
                            label: Text(
                              myReport == null
                                  ? 'Shikoyat qilish'.tr
                                  : switch (myReport!['status']) {
                                    'RESOLVED' => 'Shikoyat ko‘rib chiqildi',
                                    'REJECTED' => 'Shikoyat rad etildi',
                                    _ => 'Shikoyat ko‘rib chiqilmoqda',
                                  },
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.error,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (widget.post.postType != 'SERVICE') ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PremiumButton(
                          label:
                              myReport == null
                                  ? 'Shikoyat qilish'.tr
                                  : switch (myReport!['status']) {
                                    'RESOLVED' => 'Shikoyat ko‘rib chiqildi',
                                    'REJECTED' => 'Shikoyat rad etildi',
                                    _ => 'Shikoyat ko‘rib chiqilmoqda',
                                  },
                          kind: PremiumButtonKind.report,
                          expand: false,
                          onPressed:
                              myReport?['status'] == 'PENDING'
                                  ? null
                                  : () => _showComplaintDialog(
                                    context,
                                    apiController,
                                    widget.post.id!,
                                  ),
                        ),
                      ),
                    ],
                    SizedBox(height: AppDimensions.paddingLarge),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showServiceOrderDialog(BuildContext context, int servicePostId) {
    final description = TextEditingController();
    final address = TextEditingController();
    Get.dialog(
      _DialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xizmatga buyurtma'.tr,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              maxLines: 4,
              maxLength: 1000,
              decoration: InputDecoration(
                hintText: 'Qanday xizmat kerakligini yozing'.tr,
              ),
            ),
            TextField(
              controller: address,
              maxLength: 255,
              decoration: InputDecoration(
                labelText: 'Xizmat manzili (ixtiyoriy)'.tr,
              ),
            ),
            const SizedBox(height: 10),
            AppButton(
              label: 'Buyurtma yuborish'.tr,
              leading: const Icon(LucideIcons.send),
              filled: true,
              onPressed: () async {
                if (description.text.trim().isEmpty) {
                  Get.snackbar(
                    'Ma’lumot kerak'.tr,
                    'Buyurtma tavsifini kiriting'.tr,
                  );
                  return;
                }
                try {
                  final roomId = await apiController.createServiceOrder(
                    servicePostId,
                    description.text.trim(),
                    address: address.text,
                  );
                  Get.back();
                  Get.snackbar(
                    'Buyurtma yuborildi'.tr,
                    'Suhbat Chatlar bo‘limida davom etadi'.tr,
                  );
                  if (roomId != null) {
                    try {
                      final room = await apiController.fetchChatRoom(roomId);
                      Get.toNamed(AppRoutes.messagesDetail, arguments: room);
                    } catch (_) {
                      // Buyurtma saqlangan; suhbatni Chatlar bo‘limidan ochish mumkin.
                    }
                  }
                } catch (e) {
                  Get.snackbar('Buyurtma yuborilmadi'.tr, e.toString());
                }
              },
            ),
          ],
        ),
      ),
      barrierDismissible: true,
    ).then((_) {
      description.dispose();
      address.dispose();
    });
  }

  String _servicePriceLabel() {
    final from = widget.post.salaryFrom;
    final to = widget.post.salaryTo;
    if (widget.post.servicePriceType == 'NEGOTIABLE' ||
        from == null ||
        from.isEmpty) {
      return 'Narx kelishiladi';
    }
    if (to == null || to.isEmpty || to == from) {
      return 'Narxi: ${formatSalary(from)} UZS';
    }
    return 'Narxi: ${formatSalary(from)} – ${formatSalary(to)} UZS';
  }

  String _jobSalaryLabel() {
    final from = widget.post.salaryFrom;
    final to = widget.post.salaryTo;
    if ((from == null || from.isEmpty) && (to == null || to.isEmpty)) {
      return 'Kelishiladi';
    }
    if (from == null || from.isEmpty) {
      return 'Oylik: ${formatSalary(to)} UZS gacha';
    }
    if (to == null || to.isEmpty) {
      return 'Oylik: ${formatSalary(from)} UZS dan';
    }
    if (from == to) return 'Oylik: ${formatSalary(from)} UZS';
    return 'Oylik: ${formatSalary(from)} – ${formatSalary(to)} UZS';
  }

  Future<void> _openServiceChat(BuildContext context) async {
    if (funcController.getToken()?.isNotEmpty != true) {
      _showLoginPromptDialog(context);
      return;
    }
    final providerUserId = widget.post.user?.id;
    final myId = funcController.userMe.value.data?.id;
    try {
      final existing = await apiController.findChatForPost(widget.post.id!);
      if (existing != null) {
        Get.toNamed(AppRoutes.messagesDetail, arguments: existing);
        return;
      }
      final rooms = (await apiController.fetchChatRooms()).data.otherRooms;
      for (final room in rooms) {
        if (providerUserId != null &&
            myId != null &&
            {
              room.user1.id,
              room.user2.id,
            }.containsAll({providerUserId, myId})) {
          Get.toNamed(AppRoutes.messagesDetail, arguments: room);
          return;
        }
      }
      Get.snackbar(
        'Suhbat topilmadi',
        'Bu usta bilan yangi chatni boshlash imkoniyati hozircha mavjud emas.',
      );
    } catch (_) {
      Get.snackbar('Suhbat ochilmadi', 'Qayta urinib ko‘ring.');
    }
  }

  Widget _serviceActions(BuildContext context) {
    final phone = widget.post.phoneNumber;
    final unavailable =
        widget.post.serviceAvailability == 'BUSY' ||
        widget.post.serviceAvailability == 'INACTIVE' ||
        serviceSummary?['profile']?['availability'] == 'BUSY' ||
        serviceSummary?['profile']?['availability'] == 'INACTIVE';
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: PremiumButton(
                label: 'Qo‘ng‘iroq',
                icon: LucideIcons.phone,
                secondary: true,
                onPressed:
                    phone == null || phone.isEmpty
                        ? null
                        : () {
                          if (funcController.getToken()?.isNotEmpty == true) {
                            _showPhoneActions(context, phone);
                          } else {
                            _showLoginPromptDialog(context);
                          }
                        },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PremiumButton(
                label: 'Chatda yozish',
                icon: LucideIcons.messageCircle,
                secondary: true,
                onPressed: () => _openServiceChat(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PremiumButton(
          label:
              unavailable ? 'Hozir buyurtma qabul qilmaydi' : 'Buyurtma berish',
          icon: LucideIcons.send,
          onPressed:
              unavailable
                  ? null
                  : () {
                    if (funcController.getToken()?.isNotEmpty == true) {
                      _showServiceOrderDialog(context, widget.post.id!);
                    } else {
                      _showLoginPromptDialog(context);
                    }
                  },
        ),
      ],
    );
  }

  Widget _serviceProviderSummary(BuildContext context) {
    final profile = serviceSummary?['profile'] as Map<String, dynamic>?;
    final listingState = widget.post.serviceAvailability;
    final profileState =
        profile?['availability']?.toString() ??
        widget.post.serviceProvider?.availability;
    final state =
        listingState == 'INACTIVE' || profileState == 'INACTIVE'
            ? 'INACTIVE'
            : listingState == 'BUSY' || profileState == 'BUSY'
            ? 'BUSY'
            : listingState ?? profileState;
    final complete = serviceSummary?['completed_services'];
    final rating = serviceSummary?['average_rating'];
    final ratingValue =
        rating is num ? rating.toDouble() : double.tryParse('$rating');
    final count = serviceSummary?['review_count'];
    final experience =
        profile?['experience_years'] ??
        (widget.post is Data
            ? (widget.post as Data).serviceExperienceYears
            : null) ??
        widget.post.serviceProvider?.experienceYears;
    final name =
        '${widget.post.user?.firstName ?? ''} ${widget.post.user?.lastName ?? ''}'
            .trim();
    final picture = widget.post.user?.profilePicture;
    final reviews = serviceSummary?['recent_reviews'];
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundImage:
                    picture == null
                        ? null
                        : NetworkImage(funcController.getProfileUrl(picture)),
                child: picture == null ? const Icon(LucideIcons.user) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name.isEmpty ? 'Xizmat ko‘rsatuvchi' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (widget.post.user?.verified == true) ...[
                          const SizedBox(width: 5),
                          const Icon(
                            LucideIcons.badgeCheck,
                            size: 18,
                            color: AppColors.accentBlue,
                          ),
                        ],
                      ],
                    ),
                    if (profile?['specialty']?.toString().isNotEmpty == true)
                      Text(
                        '${profile!['specialty']}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (state != null)
            PremiumStatusBadge(
              label:
                  state == 'AVAILABLE'
                      ? 'Bo‘shman'
                      : state == 'BUSY'
                      ? 'Bandman'
                      : 'Faol emas',
              color:
                  state == 'AVAILABLE'
                      ? AppColors.success
                      : state == 'BUSY'
                      ? AppColors.warning
                      : AppColors.secondaryText,
            ),
          if (serviceSummaryLoading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (serviceSummaryFailed) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed:
                  widget.post.serviceProvider?.id == null
                      ? null
                      : () =>
                          _loadServiceSummary(widget.post.serviceProvider!.id!),
              icon: const Icon(LucideIcons.refreshCw),
              label: const Text('Usta ma’lumotlarini qayta yuklash'),
            ),
          ],
          if (ratingValue != null ||
              complete != null ||
              experience != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                if (ratingValue != null)
                  PremiumRating(
                    value: ratingValue,
                    count: count is num ? count.toInt() : null,
                  ),
                if (complete != null) Text('$complete ta xizmat bajarilgan'),
                if (experience != null) Text('Tajriba: $experience yil'),
              ],
            ),
          ],
          if (profile?['bio']?.toString().trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(profile!['bio'].toString()),
          ],
          if (reviews is List && reviews.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              'Mijozlar sharhlari',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (final review in reviews.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${review['rating'] == null ? '' : '${review['rating']} ★  '}${review['comment']?.toString().trim().isNotEmpty == true ? review['comment'] : 'Izoh qoldirilmagan'}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Barcha oynalar uchun yagona qobiq: mavzudagi yuza, radius va
/// ochilishdagi yumshoq kattalashish.
class _DialogShell extends StatelessWidget {
  const _DialogShell({required this.child, this.maxHeightFactor});

  final Widget child;
  final double? maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final reduceMotion = media.disableAnimations;

    Widget content = Container(
      decoration: BoxDecoration(
        // Sahifa emas, undan bir pogʻona tepadagi yuza: qora fonda oyna
        // fondan ajralib turishi kerak.
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusSheet),
        border: Border.all(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    );

    if (maxHeightFactor != null) {
      content = ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (media.size.height - media.viewInsets.bottom - 48).clamp(
            180.0,
            media.size.height * maxHeightFactor!,
          ),
        ),
        child: content,
      );
    }

    final dialog = Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: content,
    );

    if (reduceMotion) return dialog;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder:
          (context, value, child) => Opacity(
            opacity: value,
            child: Transform.scale(
              scale: 0.965 + (0.035 * value),
              child: child,
            ),
          ),
      child: dialog,
    );
  }
}

/// Murojaat oynasidagi tanlanadigan rezyume kartasi.
class _ResumeCard extends StatelessWidget {
  const _ResumeCard({
    required this.title,
    required this.content,
    required this.educationCount,
    required this.experienceCount,
    required this.createdAt,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String? content;
  final int educationCount;
  final int experienceCount;
  final String? createdAt;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.55);
    final radius = BorderRadius.circular(AppTheme.radiusCard);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color:
            isSelected
                ? colors.primary.withValues(alpha: 0.08)
                : colors.onSurface.withValues(alpha: 0.035),
        borderRadius: radius,
        border: Border.all(
          color:
              isSelected
                  ? colors.primary
                  : colors.onSurface.withValues(alpha: 0.08),
          width: isSelected ? 1.4 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: colors.primary.withValues(alpha: 0.06),
          highlightColor: colors.primary.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sarlavha va tanlov belgisi
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Tanlanganda belgi yumshoq kattalashadi.
                    AnimatedScale(
                      scale: isSelected ? 1.0 : 0.92,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 21,
                        height: 21,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              isSelected ? colors.primary : Colors.transparent,
                          border:
                              isSelected
                                  ? null
                                  : Border.all(
                                    color: colors.onSurface.withValues(
                                      alpha: 0.28,
                                    ),
                                    width: 1.6,
                                  ),
                        ),
                        child:
                            isSelected
                                ? Icon(
                                  LucideIcons.check,
                                  color: colors.onPrimary,
                                  size: 13,
                                )
                                : null,
                      ),
                    ),
                  ],
                ),
                if (content != null && content!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      content!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: muted,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                // Qisqacha raqamlar
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      if (educationCount > 0) ...[
                        Icon(LucideIcons.graduationCap, size: 12, color: muted),
                        const SizedBox(width: 5),
                        Text(
                          '$educationCount ${'Ta’lim'.tr}',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                      if (educationCount > 0 && experienceCount > 0)
                        const SizedBox(width: 14),
                      if (experienceCount > 0) ...[
                        Icon(LucideIcons.briefcase, size: 12, color: muted),
                        const SizedBox(width: 5),
                        Text(
                          '$experienceCount ${'tajriba'.tr}',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                      const Spacer(),
                      if (createdAt != null)
                        Text(
                          createdAt!,
                          style: TextStyle(fontSize: 10.5, color: muted),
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
}

/// Oyna pastidagi "bekor qilish / tasdiqlash" juftligi.
class _DialogActions extends StatelessWidget {
  const _DialogActions({
    required this.cancelLabel,
    required this.onCancel,
    required this.confirmLabel,
    required this.onConfirm,
    this.confirmIcon,
  });

  final String cancelLabel;
  final VoidCallback onCancel;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final IconData? confirmIcon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: onCancel,
          style: TextButton.styleFrom(
            foregroundColor: colors.onSurface.withValues(alpha: 0.6),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            ),
          ),
          child: Text(cancelLabel),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: AppButton(
            label: confirmLabel,
            leading: confirmIcon == null ? null : Icon(confirmIcon),
            filled: true,
            onPressed: onConfirm,
          ),
        ),
      ],
    );
  }
}

/// Bo'lim sarlavhasi — tanadagi barcha guruhlar uchun bir xil.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          letterSpacing: 0.9,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

/// Telefon / email kabi bosiladigan bog'lanish qatori.
class _ContactTile extends StatefulWidget {
  const _ContactTile({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  State<_ContactTile> createState() => _ContactTileState();
}

class _ContactTileState extends State<_ContactTile> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(AppTheme.radiusControl);
    final accent =
        widget.icon == LucideIcons.phone ? AppColors.success : colors.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: Material(
          color: accent.withValues(alpha: 0.07),
          borderRadius: radius,
          child: InkWell(
            onTap: widget.onTap,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            borderRadius: radius,
            splashColor: accent.withValues(alpha: 0.10),
            highlightColor: accent.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(widget.icon, size: 17, color: accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: colors.onSurface.withValues(alpha: 0.35),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastki qatordagi kichik ma'lumot (ID, ko'rishlar).
class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.5);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: muted),
        const SizedBox(width: 6),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12.5,
            color: muted,
          ),
        ),
      ],
    );
  }
}

/// Eʼlon turini bildiruvchi yorliq.
class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.primary),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tafsilotlar kartasidagi bitta qator.
class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return Row(
      children: [
        Icon(icon, size: 15, color: muted),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: muted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Ish turi nomi.
String _jobTypeLabel(String? type) {
  switch (type) {
    case 'FULL_TIME':
      return 'To‘liq ish kuni'.tr;
    case 'TEMPORARY':
      return 'Vaqtinchalik ish'.tr;
    case 'REMOTE':
      return 'Masofaviy ish'.tr;
    case 'DAILY':
      return 'Kunlik ish'.tr;
    case 'PROJECT_BASED':
      return 'Loyihaviy ish'.tr;
    case 'INTERNSHIP':
      return 'Amaliyot'.tr;
    default:
      return 'Noma’lum'.tr;
  }
}

/// Bandlik turi nomi.
String _employmentTypeLabel(String? type) {
  switch (type) {
    case 'FULL_TIME':
      return 'To‘liq ish kuni'.tr;
    case 'PART_TIME':
      return 'Yarim stavka'.tr;
    case 'SHIFT_BASED':
      return 'Smenali ish'.tr;
    case 'FLEXIBLE':
      return 'Moslashuvchan ish'.tr;
    case 'REGULAR_SCHEDULE':
      return 'Doimiy jadval'.tr;
    default:
      return 'Noma’lum'.tr;
  }
}
