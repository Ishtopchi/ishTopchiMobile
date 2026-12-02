import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ishtopchi/modules/profile/views/my_posts_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../common/widgets/bottom_sheets.dart';
import '../../../config/routes/app_routes.dart';
import '../../../config/theme/app_colors.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../controllers/theme_controller.dart';
import '../views/about_app_screen.dart';
import '../views/devices_screen.dart';
import '../views/edit_profile_screen.dart';
import '../views/help_center_screen.dart';
import '../views/my_profile_screen.dart';
import '../views/my_resumes_screen.dart';
import '../views/privacy_screen.dart';
import '../views/support_screen.dart';
import '../../../core/services/show_toast.dart';

class ProfileController extends GetxController {
  final appVersion = '1.0.5';
  RxBool get hasToken => funcController.hasToken;
  final RxBool isLoadingUser = false.obs;
  final RxBool isLoadingRegions = false.obs;
  final RxBool isLoadingDistricts = false.obs;
  final RxBool isUpdatingProfile = false.obs;
  final RxList<Map<String, dynamic>> regions = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> districts = <Map<String, dynamic>>[].obs;
  final RxString selectedRegionId = ''.obs;
  final RxString selectedDistrictId = '0'.obs;
  final Rx<XFile?> selectedImage = Rx<XFile?>(null);
  final RxString selectedGender = ''.obs;
  int _districtRequestVersion = 0;

  final FuncController funcController = Get.find<FuncController>();
  late final Worker _sessionWorker;

  @override
  void onInit() {
    super.onInit();
    _checkTokenAndLoadUser();
    loadRegions();
    _sessionWorker = ever<bool>(hasToken, (signedIn) {
      if (signedIn) loadUser();
    });
  }

  @override
  void onClose() {
    _sessionWorker.dispose();
    super.onClose();
  }

  void launchExternalUrl(String url) async {
    // Map web URLs to deep link schemes
    final Map<String, String> deepLinkMap = {
      'https://t.me//': 'tg://resolve?domain=',
      'https://www.instagram.com/': 'instagram://user?username=',
      'https://instagram.com/': 'instagram://user?username=',
    };

    String deepLinkUrl = url;
    String fallbackUrl = url;

    // Check if URL matches any deep link pattern
    for (var entry in deepLinkMap.entries) {
      if (url.startsWith(entry.key)) {
        final username = url.substring(entry.key.length);
        deepLinkUrl = '${entry.value}$username';
        break;
      }
    }

    // Try to launch deep link first
    final deepLinkUri = Uri.parse(deepLinkUrl);
    if (await canLaunchUrl(deepLinkUri)) {
      await launchUrl(deepLinkUri, mode: LaunchMode.externalApplication);
      return;
    }

    // Fall back to web URL
    final webUri = Uri.parse(fallbackUrl);
    if (await canLaunchUrl(webUri)) {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } else {
      Get.snackbar('Xatolik', 'Havola ochilmadi');
    }
  }

  void onLoginTap() => Get.offNamed('/login');

  Future<void> _checkTokenAndLoadUser() async {
    funcController.getToken();

    if (hasToken.value && !isLoadingUser.value) {
      await loadUser();
    }
  }

  Future<void> loadUser() async {
    if (isLoadingUser.value) return;
    isLoadingUser.value = true;
    try {
      final user = funcController.userMe.value;
      funcController.setUserMe(user);
      if (user.data != null &&
          user.data!.district != null &&
          user.data!.district!.region != null) {
        selectedRegionId.value = user.data!.district!.region!.id.toString();
        selectedDistrictId.value = user.data!.district!.id.toString();
        selectedGender.value = user.data!.gender == 'MALE' ? '1' : '2';
      } else {
        selectedGender.value = '1';
      }
    } catch (e) {
      print('loadUser xatolik: $e');
      ShowToast.show('Xatolik', 'Foydalanuvchi ma’lumotlari yuklanmadi', 2, 1);
    } finally {
      isLoadingUser.value = false;
    }
  }

  Future<void> loadRegions() async {
    try {
      isLoadingRegions.value = true;
      final fetchedRegions = await ApiController().fetchRegions();
      regions.value = fetchedRegions;
      if (fetchedRegions.isNotEmpty && selectedRegionId.value.isEmpty) {
        final profileRegionId =
            funcController.userMe.value.data?.district?.region?.id;
        final availableIds =
            fetchedRegions.map((region) => region['id'].toString()).toSet();
        selectedRegionId.value =
            profileRegionId != null &&
                    availableIds.contains(profileRegionId.toString())
                ? profileRegionId.toString()
                : fetchedRegions.first['id'].toString();
      }
      final selectedId = int.tryParse(selectedRegionId.value);
      if (selectedId != null) {
        await loadDistricts(selectedId, preserveSelection: true);
      }
    } catch (e) {
      print('loadRegions xatolik: $e');
      ShowToast.show('Xatolik', 'Viloyatlarni yuklashda xato yuz berdi', 2, 1);
    } finally {
      isLoadingRegions.value = false;
    }
  }

  Future<void> selectRegion(String regionId) async {
    if (regionId == selectedRegionId.value) return;
    selectedRegionId.value = regionId;
    selectedDistrictId.value = '0';
    districts.clear();

    final parsedId = int.tryParse(regionId);
    if (parsedId == null) {
      _districtRequestVersion++;
      isLoadingDistricts.value = false;
      return;
    }
    await loadDistricts(parsedId);
  }

  Future<void> loadDistricts(
    int regionId, {
    bool preserveSelection = false,
  }) async {
    final requestVersion = ++_districtRequestVersion;
    final previousDistrictId = selectedDistrictId.value;
    try {
      isLoadingDistricts.value = true;
      districts.clear();
      if (!preserveSelection) selectedDistrictId.value = '0';
      Map<String, dynamic>? selectedRegion;
      for (final region in regions) {
        if (region['id'].toString() == regionId.toString()) {
          selectedRegion = region;
          break;
        }
      }
      final embeddedDistricts = selectedRegion?['districts'];
      final fetchedDistricts =
          embeddedDistricts is List
              ? embeddedDistricts
                  .whereType<Map>()
                  .map((district) => Map<String, dynamic>.from(district))
                  .toList()
              : <Map<String, dynamic>>[];
      final districtsForRegion =
          fetchedDistricts.isNotEmpty
              ? fetchedDistricts
              : await ApiController().fetchDistricts(regionId);
      if (requestVersion != _districtRequestVersion ||
          selectedRegionId.value != regionId.toString()) {
        return;
      }
      districts.value = districtsForRegion;
      final existingDistrictIsValid = districtsForRegion.any(
        (district) => district['id'].toString() == previousDistrictId,
      );
      if (preserveSelection && existingDistrictIsValid) {
        selectedDistrictId.value = previousDistrictId;
      } else if (districtsForRegion.isNotEmpty) {
        selectedDistrictId.value = districtsForRegion.first['id'].toString();
      }
    } catch (e) {
      print('loadDistricts xatolik: $e');
      ShowToast.show('Xatolik', 'Tumanlarni yuklashda xato yuz berdi', 2, 1);
    } finally {
      if (requestVersion == _districtRequestVersion) {
        isLoadingDistricts.value = false;
      }
    }
  }

  void onEditProfile() => Get.to(() => EditProfileScreen());

  void onMyProfileTap() => Get.to(() => MyProfileScreen());

  void onMyResumesTap() => Get.to(() => MyResumesScreen());

  void onMyPostsTap() => Get.to(() => MyPostsScreen());

  void onLanguagesTap() => BottomSheets().showLanguageBottomSheet(Get.context!);

  void onSettingsTap() => Get.toNamed(AppRoutes.settings);

  void onDevicesTap() => Get.to(() => DevicesScreen());

  void onSupportTap() => Get.to(() => SupportScreen());

  void onAboutAppTap() => Get.to(() => AboutAppScreen());

  void onPrivacyTap() => Get.to(() => PrivacyScreen());

  void onHelpTap() => Get.to(() => HelpCenterScreen());
  void onNotificationsTap() => Get.toNamed(AppRoutes.notifications);

  void onLogoutTap() {
    final ThemeController themeController = Get.find<ThemeController>();
    Get.dialog(
      AlertDialog(
        backgroundColor: AppColors.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Accountdan chiqish'.tr,
          style: TextStyle(
            fontSize: 18.sp,
            color: AppColors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Rostdan ham hisobingizdan chiqmoqchimisiz?'.tr,
          style: TextStyle(
            fontSize: 12.sp,
            color: AppColors.textSecondaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(Get.context!).pop(),
            style: TextButton.styleFrom(
              overlayColor: AppColors.textColor.withValues(alpha: 0.1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            child: Text(
              'Bekor qilish'.tr,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppColors.textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await funcController.deleteToken();
              Get.offAllNamed('/login');
              ShowToast.show('Muvaffaqiyatli'.tr, 'Tizimdan chiqildi'.tr, 1, 1);
            },
            style: TextButton.styleFrom(
              backgroundColor: AppColors.red,
              padding: EdgeInsets.symmetric(horizontal: 15, vertical: 5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Chiqish'.tr,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
