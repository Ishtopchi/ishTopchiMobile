import 'dart:math' show Random;
import 'dart:ui';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart' hide Data;
import '../core/models/devices_model.dart';
import '../core/models/me_post_model.dart';
import '../core/models/me_stats.dart';
import '../core/models/post_model.dart';
import '../core/models/resumes_model.dart';
import '../core/models/user_me.dart' hide Data;
import '../core/models/wish_list.dart';
import '../core/services/show_toast.dart';
import 'api_controller.dart';

class FuncController extends GetxController {
  final GetStorage storage = GetStorage();

  final barIndex = 0.obs;
  final RxBool serviceSearchMode = false.obs;
  final serviceListingsRevision = 0.obs;
  final RxString globalToken = ''.obs;
  final RxString otpToken = ''.obs;
  final RxString fcmToken = ''.obs;
  final RxString otpPhone = ''.obs;
  final RxList<Data> posts = <Data>[].obs;
  final RxList<MeData> mePosts = <MeData>[].obs;
  final RxList<WishList> wishList = <WishList>[].obs;
  var meStats = MeStats().obs;
  var devicesModel = DevicesModel().obs;
  final resumes = <ResumesData>[].obs; // Resumelarni saqlash uchun
  final totalResumes = 0.obs; // Umumiy resumelar soni
  final RxBool isLoading = false.obs;

  /// Birinchi sahifadagi yuklash xatosi. Bo‘sh natijadan alohida ko‘rsatiladi.
  final RxBool postsLoadFailed = false.obs;
  final RxString searchQuery = ''.obs;
  final RxInt currentPage = 1.obs;
  final RxBool hasMore = true.obs;
  final RxInt totalPosts = 0.obs;
  final RxInt totalMePosts = 0.obs;
  final userMe = UserMe().obs;

  final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
  final RxString deviceName = ''.obs;
  final RxString deviceModel = ''.obs;
  final RxString deviceId = ''.obs;
  final RxString platform = ''.obs;
  final RxBool hasToken = false.obs;

  final RxList<Map<String, dynamic>> regions = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> districts = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> categories = <Map<String, dynamic>>[].obs;
  final extraAreas = <({int region, int? district, String name})>[].obs;
  final RxnInt selectedRegion = RxnInt(); // null boshlang‘ich qiymat
  final RxnInt selectedDistrict = RxnInt(); // null boshlang‘ich qiymat
  final RxnInt selectedCategory = RxnInt(); // null boshlang‘ich qiymat
  final RxnString jobType = RxnString(); // null boshlang‘ich qiymat
  /// Qidiruv lentasining bosh filtri: ALL, FULL_TIME, SERVICE, DAILY, REMOTE.
  final RxString mainFeedFilter = 'ALL'.obs;
  final RxnString employmentType = RxnString(); // null boshlang‘ich qiymat
  final RxnString sortPrice = RxnString(); // null boshlang‘ich qiymat
  // Standart koʻrinish — roʻyxat. Foydalanuvchi tanlovi qayta kirganda
  // ham saqlanadi.
  final RxBool isGridView = false.obs;
  final RxBool isLoadingDistricts = false.obs;

  final RxnString minPrice = RxnString(); // Yangi: Narxdan
  final RxnString maxPrice = RxnString(); // Yangi: Narxgacha
  final RxnString serviceAvailability = RxnString();
  final RxInt serviceExperienceMin = 0.obs;
  final RxString serviceSort = 'newest'.obs;

  final List<Worker> _filterWorkers = <Worker>[];

  @override
  void onInit() {
    super.onInit();
    _restoreSavedFeedFilters();
    _filterWorkers.addAll([
      ever<String>(
        mainFeedFilter,
        (value) => storage.write('feed_filter', value),
      ),
      ever<bool>(isGridView, (value) => storage.write('feed_grid_view', value)),
      ever<int?>(
        selectedRegion,
        (value) => _storeNullable('feed_region', value),
      ),
      ever<int?>(
        selectedDistrict,
        (value) => _storeNullable('feed_district', value),
      ),
      ever<int?>(
        selectedCategory,
        (value) => _storeNullable('feed_category', value),
      ),
      ever<String?>(jobType, (value) => _storeNullable('feed_job_type', value)),
      ever<String?>(
        employmentType,
        (value) => _storeNullable('feed_employment', value),
      ),
      ever<String?>(
        serviceAvailability,
        (value) => _storeNullable('feed_service_availability', value),
      ),
    ]);
  }

  void _restoreSavedFeedFilters() {
    final feedFilter = storage.read('feed_filter');
    final gridView = storage.read('feed_grid_view');
    if (gridView is bool) isGridView.value = gridView;
    if (feedFilter is String &&
        const {
          'ALL',
          'JOB',
          'FULL_TIME',
          'SERVICE',
          'DAILY',
          'REMOTE',
        }.contains(feedFilter)) {
      mainFeedFilter.value = feedFilter;
    }
    selectedRegion.value = _storedInt('feed_region');
    selectedDistrict.value = _storedInt('feed_district');
    selectedCategory.value = _storedInt('feed_category');
    final storedJobType = storage.read('feed_job_type');
    if (storedJobType is String) jobType.value = storedJobType;
    final employment = storage.read('feed_employment');
    if (employment is String) employmentType.value = employment;
    final availability = storage.read('feed_service_availability');
    if (availability is String) serviceAvailability.value = availability;
  }

  int? _storedInt(String key) {
    final value = storage.read(key);
    return value is int ? value : int.tryParse(value?.toString() ?? '');
  }

  void _storeNullable(String key, Object? value) {
    if (value == null) {
      storage.remove(key);
    } else {
      storage.write(key, value);
    }
  }

  @override
  void onClose() {
    for (final worker in _filterWorkers) {
      worker.dispose();
    }
    super.onClose();
  }

  //save language
  void saveLanguage(String language) {
    storage.write('language', language);
    Get.updateLocale(Locale(language));
  }

  void getLanguage() {
    final language = storage.read('language') ?? 'uz';
    Get.updateLocale(Locale(language));
  }

  void setBarIndex(int index) {
    if (index >= 0 && index < 5) {
      barIndex.value = index;
    } else {
      print('Noto‘g‘ri index: $index');
      ShowToast.show('Xatolik', 'Noto‘g‘ri sahifa indeksi', 3, 1);
    }
  }

  Future<void> fetchDeviceInfo() async {
    try {
      if (GetPlatform.isAndroid) {
        AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
        deviceName.value = androidInfo.model;
        deviceModel.value = androidInfo.model;
        deviceId.value = await _installationId();
        platform.value = 'Android';
      } else if (GetPlatform.isIOS) {
        IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
        deviceName.value = iosInfo.name;
        deviceModel.value = iosInfo.model;
        deviceId.value = iosInfo.identifierForVendor ?? await _installationId();
        platform.value = 'iOS';
      }
      print('Qurilma ma’lumotlari olindi.');
    } catch (e) {
      print('Qurilma ma’lumotlarini olishda xato: $e');
    }
  }

  // Android Build.ID is shared by phones running the same firmware.
  Future<String> _installationId() async {
    const key = 'device_installation_id';
    final saved = storage.read(key);
    if (saved is String && saved.isNotEmpty) return saved;
    final rng = Random.secure();
    final value =
        List.generate(
          16,
          (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
    await storage.write(key, value);
    return value;
  }

  bool _syncingDevice = false;
  bool _syncAgain = false;
  Future<void> checkAndHandleDevice() async {
    if (kIsWeb) return;
    if (_syncingDevice) {
      _syncAgain = true;
      return;
    }
    _syncingDevice = true;
    try {
      final session = getToken();
      if (session == null || session.isEmpty) return;
      await fetchDeviceInfo();
      if (deviceId.value.isEmpty || session != globalToken.value) return;
      final api = Get.find<ApiController>();
      if (!await api.fetchDevices() || session != globalToken.value) return;
      final all = devicesModel.value.data ?? [];
      final match =
          all.firstWhereOrNull((d) => d.deviceId == deviceId.value) ??
          all.firstWhereOrNull(
            (d) => fcmToken.value.isNotEmpty && d.fcmToken == fcmToken.value,
          );
      if (match?.deviceId?.isNotEmpty == true &&
          GetPlatform.isAndroid &&
          match!.deviceId != deviceId.value) {
        deviceId.value = match.deviceId!;
        await storage.write('device_installation_id', deviceId.value);
      }
      await api.syncDevice(match, session);
    } catch (_) {
      debugPrint('Qurilma server bilan sinxronlanmadi.');
    } finally {
      _syncingDevice = false;
      if (_syncAgain) {
        _syncAgain = false;
        checkAndHandleDevice();
      }
    }
  }

  String getProfileUrl(String? url) {
    const base = 'https://ishtopchi.uz';
    if (url == null || url.trim().isEmpty) {
      return 'https://help.tithe.ly/hc/article_attachments/18804144460951';
    }
    url = url.trim();
    return url.startsWith('http')
        ? url
        : '$base/${url.replaceAll(RegExp(r'^(file://)?/+'), '')}';
  }

  void clearWishList() => wishList.clear();

  void setUserMe(UserMe userModel) => userMe.value = userModel;

  void setOtpToken(String token, String phone) {
    otpToken.value = token;
    otpPhone.value = phone;
  }

  void setOtpPhone(String phone) => otpPhone.value = phone;

  void setOtpTokenOnly(String token) => otpToken.value = token;

  void clearOtp() {
    otpToken.value = '';
    otpPhone.value = '';
  }

  String getOtpToken() => otpToken.value;

  String getOtpPhone() => '+998${otpPhone.value}';

  Future<void> saveToken(String token) async {
    await storage.write('token', token);
    if (globalToken.value != token) clearWishList();
    globalToken.value = token;
    hasToken.value = token.isNotEmpty;
  }

  String? getToken() {
    final storedToken = storage.read('token');
    final token =
        storedToken is String && storedToken.trim().isNotEmpty
            ? storedToken.trim()
            : globalToken.value.trim();
    // Web sessiyasida storage hali o‘qilmagan bo‘lsa, OTP kirishida
    // xotiraga olingan amaldagi tokenni bo‘sh qiymat bilan almashtirmaymiz.
    if (token.isNotEmpty && storedToken != token) {
      storage.write('token', token);
    }
    globalToken.value = token;
    hasToken.value =
        token.isNotEmpty; // saveToken/deleteToken bilan bir xil holatda tursin
    return token;
  }

  /// Log only whether an FCM token is available; never print the token itself.
  void logFcmToken() {
    if (fcmToken.value.isNotEmpty) {
      debugPrint('FCM token is initialized.');
    } else {
      debugPrint('FCM token is not available yet.');
    }
  }

  Future<void> deleteToken() async {
    await storage.remove('token');
    globalToken.value = '';
    clearWishList();
    userMe.value = UserMe();
    meStats.value = MeStats();
    devicesModel.value = DevicesModel();
    resumes.clear();
    totalResumes.value = 0;
    mePosts.clear();
    totalMePosts.value = 0;
    hasToken.value = false;
  }

  String get tokenBearer => storage.read('token') ?? '';

  void clearFilters() {
    extraAreas.clear();
    mainFeedFilter.value = 'ALL';
    serviceSearchMode.value = false;
    selectedRegion.value = null;
    selectedDistrict.value = null;
    selectedCategory.value = null;
    serviceAvailability.value = null;
    serviceExperienceMin.value = 0;
    serviceSort.value = 'newest';
    employmentType.value = null;
    sortPrice.value = null;
    minPrice.value = null;
    maxPrice.value = null;
    jobType.value = null;
    districts.clear();
  }
}
