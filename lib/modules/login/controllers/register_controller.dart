import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../../controllers/api_controller.dart';
import '../../../core/services/show_toast.dart';

class RegisterController extends GetxController {
  final RxString selectedRegionId = ''.obs;
  final RxString selectedDistrictId = '0'.obs;
  final RxString selectedGender = ''.obs;
  final RxList<Map<String, dynamic>> regions = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> districts = <Map<String, dynamic>>[].obs;
  final Rx<XFile?> selectedImage = Rx<XFile?>(null);
  final RxBool isLoadingRegions = false.obs;
  final RxBool isLoadingDistricts = false.obs;
  final RxBool isRegistering = false.obs;
  final RxString registrationFeedback = ''.obs;
  final RxBool requiresReauthentication = false.obs;
  int _districtRequestVersion = 0;

  @override
  void onInit() {
    super.onInit();
    loadRegions();
  }

  Future<void> loadRegions() async {
    try {
      isLoadingRegions.value = true;
      final apiController = Get.find<ApiController>();
      final fetchedRegions = await apiController.fetchRegions();
      regions.value = fetchedRegions;
      if (fetchedRegions.isNotEmpty && selectedRegionId.value.isEmpty) {
        final initialRegionId = fetchedRegions.first['id'].toString();
        selectedRegionId.value = initialRegionId;
        await loadDistricts(int.parse(initialRegionId));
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

  Future<void> loadDistricts(int regionId) async {
    final requestVersion = ++_districtRequestVersion;
    try {
      isLoadingDistricts.value = true;
      districts.clear();
      selectedDistrictId.value = '0';
      final apiController = Get.find<ApiController>();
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
              : await apiController.fetchDistricts(regionId);
      if (requestVersion != _districtRequestVersion ||
          selectedRegionId.value != regionId.toString()) {
        return;
      }
      districts.value = districtsForRegion;
      if (districtsForRegion.isNotEmpty) {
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

  Future<void> registerUser(
    String firstName,
    String lastName,
    String gender,
    String birthDate,
    String regionId,
    String districtId,
    XFile? imageFile,
  ) async {
    try {
      registrationFeedback.value = 'Ma’lumotlar saqlanmoqda…';
      requiresReauthentication.value = false;
      isRegistering.value = true;
      final apiController = Get.find<ApiController>();
      final saveError = await apiController.completeRegistration(
        firstName: firstName,
        lastName: lastName,
        districtId: int.parse(districtId),
        birthDate: birthDate,
        gender: gender,
        image: imageFile,
      );
      if (saveError != null) {
        registrationFeedback.value = saveError;
        requiresReauthentication.value = saveError.toLowerCase().contains(
          'qayta kiring',
        );
        ShowToast.show('Xatolik', saveError, 2, 1, duration: 2);
        return;
      }
      registrationFeedback.value = 'Ma’lumotlar saqlandi.';
      ShowToast.show(
        'Muvaffaqiyat',
        'Ro‘yxatdan o‘tish muvaffaqiyatli yakunlandi',
        1,
        1,
      );
    } catch (e) {
      print('❌ registerUser xatolik: $e');
      registrationFeedback.value = e.toString().replaceFirst('Exception: ', '');
      ShowToast.show(
        'Xatolik',
        'Ro‘yxatdan o‘tishda xatolik yuz berdi',
        2,
        1,
        duration: 2,
      );
    } finally {
      isRegistering.value = false;
    }
  }

  void returnToLogin() => Get.offAllNamed('/login');
}
