import '../../../core/utils/district_options.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/utils/salary_format.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/services/show_toast.dart';

class AdPostingController extends GetxController {
  /// One-shot handoff from the assistant. Never written to assistant history.
  final requestedNote = RxnString();
  static const String _draftStorageKey = 'ad_posting_draft';
  static const int otherSpecialtyId = -9999;
  static const List<String> serviceSpecialties = [
    'Santexnik',
    'Elektrik',
    'Payvandchi',
    'Qurilish ustasi',
    'Mebel ustasi',
    'Konditsioner ustasi',
    'Maishiy texnika ta’miri',
    'Tozalash xizmati',
    'Transport xizmati',
    'Mobilograf',
    'Fotograf',
    'Dizayner',
    'Kompyuter va telefon ta’miri',
    'Bo‘yoqchi',
    'Plitkachi',
    'Duradgor',
    'Tom ustasi',
    'Avtomobil ustasi',
    'Bog‘bon',
    'Sartarosh',
    'Tikuvchi',
    'Repetitor',
  ];
  static const List<String> additionalSpecialties = [
    'Sotuvchi',
    'Kassir',
    'Haydovchi',
    'Kuryer',
    'Oshpaz',
    'Ofitsiant',
    'Santexnik',
    'Elektrik',
    'Quruvchi',
    'Payvandchi',
    'Tikuvchi',
    'Farrosh',
    'Qo‘riqchi',
    'O‘qituvchi',
    'Hamshira',
    'Shifokor',
    'Buxgalter',
    'Operator',
    'Call-markaz operatori',
    'Dasturchi',
    'Dizayner',
    'Marketolog',
    'SMM mutaxassisi',
    'Omborchi',
    'Yuk tashuvchi',
    'Usta',
    'Qadoqlovchi',
    'Tarjimon',
    'Hisobchi',
    'Sartarosh',
    'Manikyur ustasi',
    'Bog‘bon',
    'Qishloq xo‘jaligi ishchisi',
    'Boshqa',
  ];
  static const List<String> remoteSpecialties = [
    'SMM mutaxassisi',
    'Instagram va Telegram sahifalari yurituvchisi',
    'Dasturchi',
    'Frilanser loyiha mutaxassisi',
    'Buxgalter',
    'Grafik dizayner',
    'Tarjimon',
    'Kopirayter',
    'Masofaviy operator',
    'Onlayn o‘qituvchi',
    'Boshqa',
  ];
  static const List<String> dailySpecialties = [
    'Mardikor',
    'Uy tozalovchi',
    'Mehmonxona tozalovchi',
    'Qurilish ishchisi',
    'Usta',
    'Santexnik',
    'Elektrik',
    'Yuk tashuvchi',
    'Bog‘bon',
    'Ofitsiant',
    'Oshpaz',
    'Omborchi',
    'Soatbay ishchi',
    'Boshqa',
  ];

  final requirements = TextEditingController();
  final workHours = TextEditingController();
  final details = <String, String>{}.obs;
  bool get remote =>
      selectedPostType.value == 'JOB' && selectedJobType.value == 'REMOTE';
  Map<String, String> get jobDetails => {
    ...details,
    'Talablar': requirements.text,
    'Ish vaqti': workHours.text,
  };
  void setDetails(String kind, [Map? data]) {
    requirements.text = data?['Talablar'] ?? '';
    workHours.text = data?['Ish vaqti'] ?? '';
    details.assignAll({
      if (kind == 'REMOTE') ...{
        'Ish turi': 'To‘liq masofaviy',
        'Tajriba': 'Muhim emas',
        'Portfolio': 'Shart emas',
      },
      if (kind == 'DAILY') ...{
        'Ish turi': 'Kunlik ish',
        'Ish muddati': '1 kun',
      },
      'To‘lov davri': kind == 'DAILY' ? 'Kunlik' : 'Oylik',
      if (data != null)
        ...(Map<String, String>.from(data)
          ..remove('Talablar')
          ..remove('Ish vaqti')),
    });
  }

  final titleController = TextEditingController();
  final contentController = TextEditingController();
  final otherSpecialtyController = TextEditingController();
  final salaryFromController = TextEditingController();
  final salaryToController = TextEditingController();
  final serviceRadiusController = TextEditingController();
  final serviceExperienceController = TextEditingController();
  final serviceWorkHoursController = TextEditingController();
  final servicePriceType = 'NEGOTIABLE'.obs;
  final phoneNumberController = TextEditingController();
  final emailController = TextEditingController();
  final isOpen = true.obs;
  final selectedCategory = Rx<int?>(null);
  final locationTitleController = TextEditingController();
  final latitudeController = TextEditingController();
  final longitudeController = TextEditingController();
  final selectedImage = Rx<XFile?>(null);
  final regions = <Map<String, dynamic>>[].obs;
  final districts = <Map<String, dynamic>>[].obs;
  final categories = <Map<String, dynamic>>[].obs;
  final selectedRegionId = Rx<String?>(null);
  final selectedDistrictId = Rx<String?>(null);
  final isLoadingDistricts = false.obs;
  final selectedLocation = LatLng(41.3111, 69.2401).obs;
  final currentLocation = Rx<LatLng?>(null);
  final mapController = MapController();
  final isMapReady = false.obs;
  final currentZoom = 13.0.obs;
  final isLocationInitialized = false.obs;
  static const double _optimalZoom = 13.0;
  final selectedJobType = ''.obs;
  final selectedPostType = 'JOB'.obs;
  final selectedEmploymentType = ''.obs;
  final isSubmitting = false.obs;
  final submissionSuccess = false.obs;
  final submissionError = ''.obs;

  final ImagePicker _picker = ImagePicker();
  final ApiController apiController = Get.find<ApiController>();
  final FuncController funcController = Get.find<FuncController>();
  final GetStorage _storage = GetStorage();

  String get activeKind =>
      selectedPostType.value == 'SERVICE'
          ? 'SERVICE'
          : switch (selectedJobType.value) {
            'REMOTE' => 'REMOTE',
            'DAILY' => 'DAILY',
            _ => 'JOB',
          };
  String _draftKey(String kind) {
    final old = _storage.read(_draftStorageKey);
    if (old is Map && (old['ad_kind'] ?? old['post_type'] ?? 'JOB') == kind) {
      return _draftStorageKey;
    }
    return '${_draftStorageKey}_${funcController.userMe.value.data?.id ?? 0}_$kind';
  }

  bool hasDraft(String kind) => _storage.read(_draftKey(kind)) is Map;
  bool get hasSavedDraft => hasDraft(activeKind);

  Future<void> saveDraft(String adKind) async {
    final key = _draftKey(adKind);
    final previous = _storage.read(key);
    String? imagePath;
    final image = selectedImage.value;
    if (!kIsWeb && image != null) {
      final directory = await getApplicationSupportDirectory();
      final extension = image.name.split('.').last.toLowerCase();
      final suffix =
          RegExp(r'^[a-z0-9]{1,8}$').hasMatch(extension) ? extension : 'jpg';
      imagePath =
          '${directory.path}/ad-draft-${DateTime.now().microsecondsSinceEpoch}.$suffix';
      await image.saveTo(imagePath);
    }
    try {
      await _storage.write(key, <String, dynamic>{
        'ad_kind': adKind,
        'image_path': imagePath,
        'details': jobDetails,
        'post_type': selectedPostType.value,
        'job_type': selectedJobType.value,
        'employment_type': selectedEmploymentType.value,
        'title': titleController.text,
        'content': contentController.text,
        'phone': phoneNumberController.text,
        'email': emailController.text,
        'salary_from': salaryFromController.text,
        'salary_to': salaryToController.text,
        'category_id': selectedCategory.value,
        'category_name': selectedSpecialtyName,
        'other_specialty': otherSpecialtyController.text,
        'region_id': selectedRegionId.value,
        'district_id': selectedDistrictId.value,
        'location_title': locationTitleController.text,
        'latitude': latitudeController.text,
        'longitude': longitudeController.text,
        'service_radius': serviceRadiusController.text,
        'service_experience': serviceExperienceController.text,
        'service_work_hours': serviceWorkHoursController.text,
        'service_price_type': servicePriceType.value,
        'is_open': isOpen.value,
      });
    } catch (_) {
      await _removeDraftImage(imagePath);
      rethrow;
    }
    if (previous is Map) await _removeDraftImage(previous['image_path']);
  }

  Future<void> _removeDraftImage(Object? path) async {
    if (kIsWeb || path is! String) return;
    final directory = await getApplicationSupportDirectory();
    if (!path.startsWith('${directory.path}/ad-draft-')) return;
    try {
      await File(path).delete();
    } on FileSystemException {
      // A missing cached image does not affect the draft text.
    }
  }

  Future<String?> restoreDraft([String? kind]) async {
    final raw = _storage.read(_draftKey(kind ?? activeKind));
    if (raw is! Map) return null;
    final draft = Map<String, dynamic>.from(raw);
    selectedPostType.value = draft['post_type']?.toString() ?? 'JOB';
    selectedJobType.value = draft['job_type']?.toString() ?? '';
    selectedEmploymentType.value = draft['employment_type']?.toString() ?? '';
    final adKind =
        draft['ad_kind']?.toString() ??
        switch (selectedJobType.value) {
          'DAILY' => 'DAILY',
          'REMOTE' => 'REMOTE',
          _ => selectedPostType.value,
        };
    setDetails(adKind, draft['details'] as Map?);
    await loadCategories(
      categoryType: selectedPostType.value == 'SERVICE' ? 'SERVICE' : 'JOB',
      jobKind: adKind,
    );
    titleController.text = draft['title']?.toString() ?? '';
    contentController.text = draft['content']?.toString() ?? '';
    phoneNumberController.text = draft['phone']?.toString() ?? '+998 ';
    emailController.text = draft['email']?.toString() ?? '';
    salaryFromController.text = draft['salary_from']?.toString() ?? '';
    salaryToController.text = draft['salary_to']?.toString() ?? '';
    final categoryId = int.tryParse(draft['category_id']?.toString() ?? '');
    final categoryName = draft['category_name']?.toString();
    final category =
        categoryId != null &&
                categoryId < 0 &&
                categoryId != otherSpecialtyId &&
                categoryName != null
            ? categories.firstWhereOrNull(
              (item) => item['title'] == categoryName,
            )
            : categories.firstWhereOrNull((item) => item['id'] == categoryId);
    selectedCategory.value = category?['id'] as int?;
    otherSpecialtyController.text = draft['other_specialty']?.toString() ?? '';
    serviceRadiusController.text = draft['service_radius']?.toString() ?? '';
    serviceExperienceController.text =
        draft['service_experience']?.toString() ?? '';
    serviceWorkHoursController.text =
        draft['service_work_hours']?.toString() ?? '';
    servicePriceType.value =
        draft['service_price_type']?.toString() ?? 'NEGOTIABLE';
    isOpen.value = draft['is_open'] != false;
    locationTitleController.text = draft['location_title']?.toString() ?? '';
    latitudeController.text = draft['latitude']?.toString() ?? '';
    longitudeController.text = draft['longitude']?.toString() ?? '';
    final point = coordinates;
    if (point != null) selectedLocation.value = point;
    final imagePath = draft['image_path'];
    selectedImage.value =
        !kIsWeb && imagePath is String && await File(imagePath).exists()
            ? XFile(imagePath)
            : null;

    final regionId = draft['region_id']?.toString();
    selectedRegionId.value = null;
    selectedDistrictId.value = null;
    districts.clear();
    if (regionId != null &&
        regions.any((r) => r["id"].toString() == regionId)) {
      selectedRegionId.value = regionId;
      await loadDistricts(int.tryParse(regionId) ?? 0);
      if (selectedRegionId.value != regionId) return adKind;
      final districtId = draft['district_id']?.toString();
      selectedDistrictId.value =
          districts.any((district) => district['id'].toString() == districtId)
              ? districtId
              : null;
    }
    return adKind;
  }

  bool get isOtherSpecialtySelected =>
      selectedCategory.value == otherSpecialtyId;

  String? get selectedSpecialtyName {
    final id = selectedCategory.value;
    if (id == null) return null;
    if (id == otherSpecialtyId) {
      final value = otherSpecialtyController.text.trim();
      return value.isEmpty ? null : value;
    }
    for (final category in categories) {
      if (category['id'] == id) return category['title']?.toString();
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  Future<void> _initializeData() async {
    if (regions.isEmpty) {
      await loadRegions();
    }
    if (categories.isEmpty && _categoriesRequest == 0) {
      await loadCategories();
    }
    if (funcController.getToken() == null || funcController.getToken() == '') {
      return;
    }
    final token = await _waitForToken();
    if (token == null) {
      return;
    }
    //await Future.wait([loadRegions(), loadCategories()]);
  }

  Future<String?> _waitForToken() async {
    int retries = 5;
    while (retries > 0) {
      final token = funcController.getToken();
      if (token != null && token.isNotEmpty) {
        return token;
      }
      await Future.delayed(const Duration(milliseconds: 500));
      retries--;
    }
    return null;
  }

  Future<void> loadRegions() async {
    try {
      final fetchedRegions = await apiController.fetchRegions();
      if (fetchedRegions.isNotEmpty) {
        regions.value = fetchedRegions;
        if (selectedRegionId.value != null)
          await loadDistricts(int.parse(selectedRegionId.value!));
      }
    } catch (e) {
      ShowToast.show('Xato', 'Viloyatlarni yuklashda xato yuz berdi', 3, 1);
    }
  }

  int _categoriesRequest = 0, _districtsRequest = 0;
  Future<void> loadCategories({String? categoryType, String? jobKind}) async {
    final request = ++_categoriesRequest;
    try {
      final fetchedCategories = await apiController.fetchCategories(
        categoryType: categoryType,
      );
      if (request != _categoriesRequest) return;
      final merged = List<Map<String, dynamic>>.from(fetchedCategories)
        ..removeWhere(
          (category) =>
              '${category['title'] ?? ''}'.trim().toLowerCase() == 'boshqa',
        );
      final isService = categoryType == 'SERVICE';
      final specialties =
          isService
              ? serviceSpecialties
              : jobKind == 'REMOTE'
              ? remoteSpecialties
              : jobKind == 'DAILY'
              ? dailySpecialties
              : additionalSpecialties;
      if (!isService && (jobKind == 'REMOTE' || jobKind == 'DAILY')) {
        final allowed = specialties.map((title) => title.toLowerCase()).toSet();
        merged.removeWhere(
          (category) =>
              !allowed.contains(
                '${category['title'] ?? ''}'.trim().toLowerCase(),
              ),
        );
      }
      bool alreadyExists(String title) => merged.any(
        (category) =>
            '${category['title'] ?? ''}'.trim().toLowerCase() ==
            title.trim().toLowerCase(),
      );
      for (final title in specialties) {
        if (alreadyExists(title)) continue;
        merged.add({
          'id': -(merged.length + 1),
          'title': title,
          'is_custom_specialty': true,
        });
      }
      if (!alreadyExists('Boshqa')) {
        merged.add({
          'id': otherSpecialtyId,
          'title': 'Boshqa',
          'is_other_specialty': true,
        });
      }
      selectedCategory.value = null;
      categories.value = merged;
      Map<String, dynamic>? firstBackendCategory;
      for (final category in merged) {
        if ('${category['title'] ?? ''}'.trim().toLowerCase() != 'boshqa') {
          if ((category['id'] as int?) != null && (category['id'] as int) > 0) {
            firstBackendCategory = category;
          }
          break;
        }
      }
      selectedCategory.value = firstBackendCategory?['id'] as int?;
    } catch (e) {
      ShowToast.show('Xato', 'Kategoriyalarni yuklashda xato yuz berdi', 3, 1);
    }
  }

  Future<void> loadDistricts(int regionId) async {
    final request = ++_districtsRequest;
    selectedDistrictId.value = null;
    districts.clear();
    try {
      isLoadingDistricts.value = true;
      var rows = districtOptions(regionId, regions);
      if (rows.isEmpty)
        rows = districtOptions(
          regionId,
          regions,
          await apiController.fetchDistricts(regionId),
        );
      if (request != _districtsRequest ||
          selectedRegionId.value != regionId.toString())
        return;
      districts.assignAll(rows);
    } catch (e) {
      ShowToast.show('Xato', 'Tumanlarni yuklashda xato yuz berdi', 3, 1);
    } finally {
      if (request == _districtsRequest) isLoadingDistricts.value = false;
    }
  }

  void pickImage() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (pickedFile != null) {
        selectedImage.value = pickedFile;
      }
    } catch (e) {
      ShowToast.show('Xato', 'Rasm tanlashda xato yuz berdi', 3, 1);
    }
  }

  Future<bool> checkLocationPermission() async {
    if (funcController.getToken() == null || funcController.getToken() == '') {
      return false;
    }
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ShowToast.show(
        'Joylashuv o‘chirilgan',
        'Iltimos, iPhone Sozlamalaridan Location Services ni yoqing.',
        4,
        1,
      );
      return false;
    }

    var status = await Permission.locationWhenInUse.status;
    if (status.isGranted) {
      debugPrint('✅ Permission GRANTED');
      return true;
    }
    if (status.isDenied) {
      status = await Permission.locationWhenInUse.request();
      if (status.isGranted) {
        debugPrint('✅ Permission GRANTED');
        return true;
      }
    }
    if (status.isPermanentlyDenied) {
      ShowToast.show(
        'Ruxsat kerak',
        'Siz joylashuv ruxsatini doimiy rad etgansiz. Iltimos, Sozlamalardan yoqing va ilovani qayta ishga tushiring.',
        5,
        1,
      );
      await openAppSettings();
      return false;
    }

    if (status.isDenied || status.isRestricted) {
      ShowToast.show(
        'Ruxsat berilmadi',
        'Joylashuvdan foydalanish uchun ilova ruxsati kerak.',
        4,
        1,
      );
      return false;
    }

    ShowToast.show(
      'Xato',
      'Joylashuv ruxsatini aniqlashda muammo yuz berdi.',
      3,
      1,
    );
    return false;
  }

  Future<void> initializeApp() async {
    if (funcController.getToken() == null || funcController.getToken() == '') {
      return;
    }
    if (await checkLocationPermission()) {
      try {
        await Geolocator.getCurrentPosition();
        debugPrint('Initial map location obtained.');
      } catch (_) {
        // Map selection is still available without GPS.
        return;
      }
    }
  }

  Future<void> getCurrentLocation(void Function(LatLng, double) onMove) async {
    // Ruxsatlarni tekshirish va so'rash
    bool hasPermission = await checkLocationPermission();

    if (!hasPermission) {
      return;
    }

    try {
      debugPrint('Getting current location...');
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      debugPrint('Current map location obtained.');
      final newLocation = LatLng(position.latitude, position.longitude);
      currentLocation.value = newLocation;
      selectedLocation.value = newLocation;
      latitudeController.text = position.latitude.toString();
      longitudeController.text = position.longitude.toString();
      try {
        double targetZoom = _optimalZoom;
        if (currentZoom.value > 15.0 || currentZoom.value < 10.0) {
          targetZoom = _optimalZoom;
        } else {
          targetZoom = currentZoom.value;
        }
        onMove(newLocation, targetZoom);
        debugPrint('Map centered on current location.');
        isLocationInitialized.value = true;
      } catch (e) {
        ShowToast.show('Xato', 'Xaritani yangilab bo‘lmadi', 3, 1);
      }
    } catch (e) {
      ShowToast.show('Xato', 'Joylashuv aniqlashda xato yuz berdi.', 3, 1);
    }
  }

  void updateLocation(LatLng point, void Function(LatLng, double) onMove) {
    selectedLocation.value = point;
    latitudeController.text = point.latitude.toString();
    longitudeController.text = point.longitude.toString();
    if (!isMapReady.value) return;
    try {
      onMove(point, currentZoom.value);
    } catch (e) {
      ShowToast.show('Xato', 'Xarita yangilashda xato: $e', 3, 1);
    }
  }

  LatLng? get coordinates {
    final lat = double.tryParse(latitudeController.text);
    final lng = double.tryParse(longitudeController.text);
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      return null;
    }
    return LatLng(lat, lng);
  }

  void zoomIn(void Function(LatLng, double) onMove) {
    if (!isMapReady.value) {
      return;
    }
    currentZoom.value = (currentZoom.value + 1).clamp(1.0, 18.0);
    try {
      onMove(selectedLocation.value, currentZoom.value);
    } catch (e) {
      ShowToast.show('Xato', 'Yaqinlashtirishda xato: $e', 3, 1);
    }
  }

  void zoomOut(void Function(LatLng, double) onMove) {
    if (!isMapReady.value) {
      return;
    }
    currentZoom.value = (currentZoom.value - 1).clamp(1.0, 18.0);
    try {
      onMove(selectedLocation.value, currentZoom.value);
    } catch (e) {
      ShowToast.show('Xato', 'Uzoqlashtirishda xato: $e', 3, 1);
    }
  }

  bool validateForm() {
    final fromText = salaryDigits(salaryFromController.text);
    final toText = salaryDigits(salaryToController.text);
    final from = fromText.isEmpty ? null : int.tryParse(fromText);
    final to = toText.isEmpty ? null : int.tryParse(toText);
    final negotiableService =
        selectedPostType.value == 'SERVICE' &&
        servicePriceType.value == 'NEGOTIABLE';
    final email = emailController.text.trim();
    final priceValid =
        negotiableService ||
        ((salaryFromController.text.trim().isEmpty ||
                (from != null && from > 0)) &&
            (salaryToController.text.trim().isEmpty ||
                (to != null && to > 0)) &&
            (from == null || to == null || to >= from) &&
            (selectedPostType.value != 'SERVICE' ||
                servicePriceType.value != 'FIXED' ||
                from != null));
    return titleController.text.trim().isNotEmpty &&
        contentController.text.trim().isNotEmpty &&
        RegExp(
          r'^998[0-9]{9}$',
        ).hasMatch(phoneNumberController.text.replaceAll(RegExp(r'\D'), '')) &&
        (email.isEmpty ||
            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) &&
        (remote ||
            (selectedRegionId.value != null &&
                selectedDistrictId.value != null)) &&
        selectedCategory.value != null &&
        (selectedPostType.value == 'SERVICE' ||
            selectedJobType.value.isNotEmpty) &&
        priceValid &&
        (!isOtherSpecialtySelected ||
            otherSpecialtyController.text.trim().isNotEmpty) &&
        (remote || coordinates != null) &&
        listingContent.length <= 5000;
  }

  Future<void> submitAd() async {
    submissionError.value = '';
    // Prevent double submit
    if (isSubmitting.value) {
      return;
    }

    if (selectedPostType.value == 'SERVICE' &&
        !ApiController.serviceApiEnabled) {
      ShowToast.show(
        'Xizmat e’lonlari',
        'Xizmat e’lonlari server qismi tayyor bo‘lgach yoqiladi.',
        2,
        1,
        duration: 4,
      );
      return;
    }

    if (!validateForm()) {
      submissionError.value = 'Majburiy maydonlarni tekshiring.';

      ShowToast.show(
        'Xato',
        'Iltimos, majburiy maydonlarni to‘ldiring (sarlavha, tavsif, telefon, viloyat, tuman, kategoriya, joylashuv)!',
        3,
        1,
      );
      return;
    }

    try {
      // Set submitting state
      isSubmitting.value = true;

      final token = funcController.getToken();
      if (token == null || token.isEmpty) {
        isSubmitting.value = false;
        ShowToast.show(
          'Xatolik',
          'Qayta kiring va e’lonni yana yuboring.',
          3,
          1,
        );
        return;
      }

      String? imageUrl;
      if (selectedImage.value != null) {
        imageUrl = await apiController.uploadImage(
          selectedImage.value!,
          token,
          useServiceApi: selectedPostType.value == 'SERVICE',
        );
        if (imageUrl == null || imageUrl.isEmpty) {
          submissionError.value = 'Rasm yuklanmadi. Qayta urinib ko‘ring.';
          isSubmitting.value = false;
          return;
        }
      }

      final Map<String, dynamic> postData = {
        'title': titleController.text,
        'content': listingContent,
        'phone_number': phoneNumberController.text,
        'email': emailController.text.isNotEmpty ? emailController.text : null,
        'salary_from':
            (selectedPostType.value != 'SERVICE' ||
                        servicePriceType.value == 'FIXED') &&
                    salaryFromController.text.isNotEmpty
                ? int.parse(salaryDigits(salaryFromController.text))
                : null,
        'salary_to':
            (selectedPostType.value != 'SERVICE' ||
                        servicePriceType.value == 'FIXED') &&
                    salaryToController.text.isNotEmpty
                ? int.parse(salaryDigits(salaryToController.text))
                : null,
        'is_open': isOpen.value,
        'category_id':
            selectedCategory.value != null && selectedCategory.value! > 0
                ? selectedCategory.value
                : null,
        if (!remote) 'district_id': int.parse(selectedDistrictId.value!),
        if (!remote)
          'location': {
            'title':
                locationTitleController.text.isNotEmpty
                    ? locationTitleController.text
                    : 'Default Location',
            'latitude': double.parse(latitudeController.text),
            'longitude': double.parse(longitudeController.text),
          },
      };

      if (selectedPostType.value == 'SERVICE') {
        postData['post_type'] = 'SERVICE';
        postData['service_price_type'] = servicePriceType.value;
        final radius = int.tryParse(serviceRadiusController.text.trim());
        final experience = int.tryParse(
          serviceExperienceController.text.trim(),
        );
        if (radius != null) postData['service_radius_km'] = radius;
        if (experience != null) {
          postData['service_experience_years'] = experience;
        }
        if (serviceWorkHoursController.text.trim().isNotEmpty) {
          postData['service_work_hours'] =
              serviceWorkHoursController.text.trim();
        }
      }
      if (selectedCategory.value != null && selectedCategory.value! < 0) {
        postData['service_custom_category'] = selectedSpecialtyName;
      }

      if (selectedJobType.value.isNotEmpty) {
        postData['job_type'] = selectedJobType.value;
      }
      if (selectedEmploymentType.value.isNotEmpty) {
        postData['employment_type'] = selectedEmploymentType.value;
      }
      if (imageUrl != null && imageUrl.isNotEmpty) {
        postData['picture_url'] = imageUrl;
      }

      // Create the post
      final created = await apiController.createPost(
        postData,
        token,
        useServiceApi: selectedPostType.value == 'SERVICE',
      );
      if (!created) {
        submissionError.value =
            apiController.lastPostError ??
            'E’lon yuborilmadi. Qayta urinib ko‘ring.';
        return;
      }

      // Set success state
      submissionSuccess.value = true;

      // Clear form after successful submission
      await clearForm();
    } catch (e) {
      submissionError.value =
          'E’lon yuborilmadi. Ma’lumotlarni tekshirib, qayta urinib ko‘ring.';
      ShowToast.show('Xato', 'E\'lon yuborishda xato yuz berdi: $e', 3, 1);
    } finally {
      // Reset submitting state
      isSubmitting.value = false;
    }
  }

  String _contentWithSpecialty() {
    if (selectedCategory.value == null || selectedCategory.value! > 0) {
      return contentController.text;
    }
    final specialty = selectedSpecialtyName;
    if (specialty == null || specialty.isEmpty) return contentController.text;
    return 'Mutaxassislik: $specialty\n\n${contentController.text}';
  }

  String get listingContent {
    final text = _contentWithSpecialty();
    if (selectedPostType.value == 'SERVICE') return text;
    final fixed =
        salaryFromController.text.isNotEmpty ||
        salaryToController.text.isNotEmpty;
    return [
      text.trim(),
      for (final e in jobDetails.entries)
        if (e.value.trim().isNotEmpty && (fixed || e.key != 'To‘lov davri'))
          '${e.key}: ${e.value.trim()}',
      if (!fixed) 'To‘lov: Kelishiladi',
    ].join('\n');
  }

  Future<void> clearForm() async {
    final key = _draftKey(activeKind);
    final draft = _storage.read(key);
    await _storage.remove(key);
    if (draft is Map) await _removeDraftImage(draft['image_path']);
    resetFields();
  }

  void resetFields() {
    setDetails('JOB');
    _districtsRequest++;
    isLoadingDistricts.value = false;
    districts.clear();
    titleController.clear();
    contentController.clear();
    otherSpecialtyController.clear();
    phoneNumberController.clear();
    emailController.clear();
    salaryFromController.clear();
    salaryToController.clear();
    serviceRadiusController.clear();
    serviceExperienceController.clear();
    serviceWorkHoursController.clear();
    servicePriceType.value = 'NEGOTIABLE';
    locationTitleController.clear();
    latitudeController.clear();
    longitudeController.clear();
    selectedCategory.value = null;
    selectedRegionId.value = null;
    selectedDistrictId.value = null;
    selectedJobType.value = '';
    selectedPostType.value = 'JOB';
    selectedEmploymentType.value = '';
    selectedImage.value = null;
  }

  @override
  void onClose() {
    titleController.dispose();
    contentController.dispose();
    otherSpecialtyController.dispose();
    salaryFromController.dispose();
    salaryToController.dispose();
    serviceRadiusController.dispose();
    serviceExperienceController.dispose();
    serviceWorkHoursController.dispose();
    phoneNumberController.dispose();
    emailController.dispose();
    locationTitleController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
    mapController.dispose();
    requirements.dispose();
    workHours.dispose();
    super.onClose();
  }
}
