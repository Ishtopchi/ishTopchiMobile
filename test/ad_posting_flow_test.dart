import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:ishtopchi/config/theme/app_theme.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/controllers/theme_controller.dart';
import 'package:ishtopchi/modules/ad_posting/controllers/ad_posting_controller.dart';
import 'package:ishtopchi/modules/ad_posting/views/ad_posting_screen.dart';

class _OfflineAdController extends AdPostingController {
  @override
  Future<void> loadRegions() async {
    regions.assignAll([
      {'id': 1, 'name': 'Farg‘ona'},
    ]);
    districts.assignAll([
      {'id': 2, 'name': 'Qo‘qon'},
    ]);
    selectedRegionId.value = '1';
    selectedDistrictId.value = '2';
  }

  @override
  Future<void> loadCategories({String? categoryType, String? jobKind}) async {
    categories.assignAll([
      {'id': 3, 'title': categoryType == 'SERVICE' ? 'Santexnik' : 'Savdo'},
    ]);
    selectedCategory.value = 3;
  }

  @override
  Future<void> loadDistricts(int regionId) async {
    districts.assignAll([
      {'id': 2, 'name': 'Qo‘qon'},
    ]);
    selectedDistrictId.value = '2';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ishtopchi_ad_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
  });

  late _OfflineAdController controller;
  setUp(() {
    Get.testMode = true;
    Get.put(FuncController());
    Get.put(ApiController());
    Get.put(ThemeController());
    controller =
        Get.put<AdPostingController>(_OfflineAdController())
            as _OfflineAdController;
  });
  tearDown(Get.reset);

  void fillRequiredFields() {
    controller.titleController.text = 'Tajribali ishchi kerak';
    controller.contentController.text = 'Ish vaqti, vazifalar va talablar';
    controller.phoneNumberController.text = '+998 90 123 45 67';
    controller.selectedRegionId.value = '1';
    controller.selectedDistrictId.value = '2';
    controller.selectedCategory.value = 3;
    controller.latitudeController.text = '40.53';
    controller.longitudeController.text = '70.94';
  }

  test('olti ish turi validatsiyadan o‘tadi, noto‘g‘ri narx o‘tmaydi', () {
    fillRequiredFields();
    controller.selectedPostType.value = 'JOB';
    for (final kind in [
      'FULL_TIME',
      'TEMPORARY',
      'REMOTE',
      'DAILY',
      'PROJECT_BASED',
      'INTERNSHIP',
    ]) {
      controller.selectedJobType.value = kind;
      expect(controller.validateForm(), isTrue, reason: kind);
    }
    controller.salaryFromController.text = '2 000 000';
    controller.salaryToController.text = '1 000 000';
    expect(controller.validateForm(), isFalse);
    controller.salaryToController.text = '3 000 000';
    expect(controller.validateForm(), isTrue);
    controller.phoneNumberController.text = '+998 90 123';
    expect(controller.validateForm(), isFalse);
    controller.phoneNumberController.text = '+998 90 123 45 67';
    controller.emailController.text = 'xato-email';
    expect(controller.validateForm(), isFalse);
  });

  test('xizmatda kelishilgan narx va qat’iy narx alohida tekshiriladi', () {
    fillRequiredFields();
    controller.selectedPostType.value = 'SERVICE';
    controller.selectedJobType.value = '';
    controller.servicePriceType.value = 'NEGOTIABLE';
    controller.salaryFromController.text = 'eski noto‘g‘ri qiymat';
    expect(controller.validateForm(), isTrue);
    controller.servicePriceType.value = 'FIXED';
    expect(controller.validateForm(), isFalse);
    controller.salaryFromController.text = '150 000';
    expect(controller.validateForm(), isTrue);
  });

  test('qoralama ish turi, matn va joylashuvni tiklaydi', () async {
    fillRequiredFields();
    controller.selectedJobType.value = 'PROJECT_BASED';
    controller.selectedEmploymentType.value = 'FLEXIBLE';
    await controller.saveDraft('JOB');
    controller.titleController.clear();
    controller.selectedJobType.value = '';
    controller.latitudeController.clear();
    final kind = await controller.restoreDraft();
    expect(kind, 'JOB');
    expect(controller.titleController.text, 'Tajribali ishchi kerak');
    expect(controller.selectedJobType.value, 'PROJECT_BASED');
    expect(controller.selectedEmploymentType.value, 'FLEXIBLE');
    expect(controller.latitudeController.text, '40.53');
    await controller.clearForm();
  });

  testWidgets('tanlangan ish turi ortga qaytganda saqlanadi', (tester) async {
    Get.find<FuncController>().hasToken.value = true;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.lightTheme, home: const AdPostingScreen()),
    );
    await tester.tap(find.text('Davom etish'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('DOIMIY ISH MA’LUMOTLARI'), findsOneWidget);
    expect(find.text('ISH TURI VA JADVALI'), findsOneWidget);
    expect(find.text('Turgan joyimni belgilash'), findsOneWidget);
    controller.selectedJobType.value = 'TEMPORARY';
    await tester.pump();
    expect(find.text('VAQTINCHALIK ISH MA’LUMOTLARI'), findsOneWidget);
    await tester.tap(find.byTooltip('Orqaga').first);
    await tester.pump();
    await tester.tap(find.text('Davom etish'));
    await tester.pump();
    expect(find.text('VAQTINCHALIK ISH MA’LUMOTLARI'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('xizmat narxi faqat qat’iy narx tanlanganda chiqadi', (
    tester,
  ) async {
    Get.find<FuncController>().hasToken.value = true;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        home: const AdPostingScreen(initialPostType: 'SERVICE'),
      ),
    );
    await tester.tap(find.text('Davom etish'));
    await tester.pump();
    expect(find.text('NARX ORALIG‘I'), findsNothing);
    final priceType = find.text('Kelishiladi').first;
    await tester.ensureVisible(priceType);
    await tester.tap(priceType);
    await tester.pump();
    await tester.tap(find.text('Belgilangan narx').last);
    await tester.pump();
    expect(find.text('NARX ORALIG‘I'), findsOneWidget);
    final from = tester.getTopLeft(find.text('Dan'));
    final to = tester.getTopLeft(find.text('Gacha'));
    expect((from.dy - to.dy).abs(), lessThan(4));
    expect(from.dx, lessThan(to.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('yagona ish tanlovi jadvalni mavjud API maydonlariga ajratadi', (
    tester,
  ) async {
    Get.find<FuncController>().hasToken.value = true;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.lightTheme, home: const AdPostingScreen()),
    );
    await tester.tap(find.text('Davom etish'));
    await tester.pump();
    final field = find.text('Ish turi va jadvali').last;
    await tester.ensureVisible(field);
    final dropdown = tester.widget<DropdownButtonFormField2<String>>(
      find.ancestor(
        of: field,
        matching: find.byType(DropdownButtonFormField2<String>),
      ),
    );
    dropdown.onChanged?.call('SCHEDULE_PART_TIME');
    await tester.pump();
    expect(controller.selectedJobType.value, 'FULL_TIME');
    expect(controller.selectedEmploymentType.value, 'PART_TIME');
    expect(tester.takeException(), isNull);
  });
}
