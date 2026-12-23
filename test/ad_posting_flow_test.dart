import 'dart:io';
import 'package:flutter/material.dart';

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

class _PostApi extends ApiController {
  @override
  Future<List<Map<String, dynamic>>> assistantDistricts() async => [
    {
      'id': 2,
      'name': 'Qo‘qon shahri',
      'region': {'id': 1},
    },
    {
      'id': 4,
      'name': 'Olmazor tumani',
      'region': {'id': 5},
    },
    {
      'id': 5,
      'name': 'Olmazor tumani',
      'region': {'id': 6},
    },
  ];
  final prompts = <String>[];
  @override
  Future<Map<String, dynamic>> sendAiChat(String message) async {
    prompts.add(message);
    return {
      'data': {
        'messages': [
          {'role': 'assistant', 'content': 'Sinov sarlavhasi'},
        ],
      },
    };
  }

  final posts = <Map<String, dynamic>>[];
  @override
  Future<bool> createPost(
    Map<String, dynamic> postData,
    String token, {
    bool useServiceApi = false,
  }) async {
    posts.add(postData);
    return true;
  }
}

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
    Get.put<ApiController>(_PostApi());
    Get.put(ThemeController());
    controller =
        Get.put<AdPostingController>(_OfflineAdController())
            as _OfflineAdController;
  });
  tearDown(Get.reset);
  for (final place in ['Qo‘qonda', 'Olmazorda']) {
    testWidgets('Tez e’lon manzilni tekshiradi $place', (t) async {
      await t.runAsync(() => GetStorage().erase());
      final c = Get.find<FuncController>();
      c.hasToken.value = true;
      c.barIndex.value = 2;
      controller.requestedNote.value = '$place sotuvchi kerak, oylik 6 million';
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const AdPostingScreen(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Ish e’loni joylash').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Qoralamani tekshiring'), findsOneWidget);
      expect(
        controller.selectedRegionId.value,
        place == 'Qo‘qonda' ? '1' : null,
      );
      expect(
        controller.selectedDistrictId.value,
        place == 'Qo‘qonda' ? '2' : null,
      );
      expect(controller.latitudeController.text, isEmpty);
      expect((Get.find<ApiController>() as _PostApi).posts, isEmpty);
      expect(t.takeException(), isNull);
    });
  }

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
    await tester.tap(find.text('Ish e’loni joylash'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Doimiy ish ma’lumotlari'), findsOneWidget);
    expect(find.text('Ish turi va jadvali'), findsOneWidget);
    expect(find.text('Turgan joyimni belgilash'), findsOneWidget);
    controller.selectedJobType.value = 'TEMPORARY';
    await tester.pump();
    expect(find.text('Vaqtinchalik ish ma’lumotlari'), findsOneWidget);
    await tester.tap(find.byTooltip('Orqaga').first);
    await tester.pump();
    await tester.tap(find.text('Ish e’loni joylash'));
    await tester.pump();
    expect(find.text('Vaqtinchalik ish ma’lumotlari'), findsOneWidget);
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
    await tester.tap(find.text('Ish e’loni joylash'));
    await tester.pump();
    final field = find.text('Ish turi va jadvali').last;
    await tester.ensureVisible(field);
    final dropdown = tester.widget<DropdownButtonFormField2<String>>(
      find.byType(DropdownButtonFormField2<String>).first,
    );
    dropdown.onChanged?.call('SCHEDULE_PART_TIME');
    await tester.pump();
    expect(controller.selectedJobType.value, 'FULL_TIME');
    expect(controller.selectedEmploymentType.value, 'PART_TIME');
    expect(tester.takeException(), isNull);
  });

  test(
    'Masofaviy ish GPS talab qilmaydi va portfolio talabi qoralamada qoladi',
    () async {
      fillRequiredFields();
      controller.selectedJobType.value = 'REMOTE';
      controller.setDetails('REMOTE');
      controller.details['Portfolio'] = 'Talab qilinadi';
      controller.requirements.text = 'Ingliz tili';
      controller.latitudeController.clear();
      controller.longitudeController.clear();
      controller.selectedRegionId.value = null;
      controller.selectedDistrictId.value = null;
      expect(controller.validateForm(), isTrue);
      await controller.saveDraft('REMOTE');
      controller.setDetails('JOB');
      expect(await controller.restoreDraft(), 'REMOTE');
      expect(controller.listingContent, contains('Portfolio: Talab qilinadi'));
      expect(controller.listingContent, contains('Talablar: Ingliz tili'));
      controller.selectedJobType.value = 'FULL_TIME';
      expect(controller.validateForm(), isFalse);
      await controller.clearForm();
    },
  );
  for (final item in [
    ('Kunlik ishlar', 320.0),
    ('Masofaviy ishlar', 390.0),
    ('Ish e’loni joylash', 768.0),
  ]) {
    testWidgets('${item.$1} bitta sahifada, ${item.$2} dp va katta shrift', (
      tester,
    ) async {
      Get.find<FuncController>().hasToken.value = true;
      tester.view.physicalSize = Size(item.$2, 840);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          builder:
              (ctx, child) => MediaQuery(
                data: MediaQuery.of(
                  ctx,
                ).copyWith(textScaler: const TextScaler.linear(1.5)),
                child: child!,
              ),
          home: const AdPostingScreen(),
        ),
      );
      expect(find.text('Xizmat qo‘shish'), findsNothing);
      expect(find.text('Davom etish'), findsNothing);
      final tile = find.text(item.$1);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pump();
      expect(find.text('E’lonni joylash'), findsOneWidget);
      expect(find.text('Ko‘rib chiqish'), findsNothing);
      expect(
        find.text('Turgan joyimni belgilash'),
        item.$2 == 390 ? findsNothing : findsOneWidget,
      );
      if (item.$2 == 320) {
        expect(find.text('Ish muddati'), findsOneWidget);
      }
      if (item.$2 == 390) {
        expect(find.text('Portfolio talab qilinadi'), findsOneWidget);
      }
      final toggle = find.text('Aniq summa kiritish');
      await tester.ensureVisible(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await tester.pump();
      expect(
        tester.getTopLeft(find.text('Dan')).dy,
        tester.getTopLeft(find.text('Gacha')).dy,
      );
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'Uch tur uchun alohida qoralama va serverga yuboriladigan maydonlar',
    () async {
      final api = Get.find<ApiController>() as _PostApi;
      Get.find<FuncController>().globalToken.value = 'offline-test';
      addTearDown(() => GetStorage().remove('token'));
      for (final kind in ['JOB', 'DAILY', 'REMOTE']) {
        fillRequiredFields();
        controller.setDetails(kind);
        controller.titleController.text = 'Sinov $kind';
        controller.selectedJobType.value = kind == 'JOB' ? 'FULL_TIME' : kind;
        if (kind == 'DAILY') {
          controller.details['Boshlanish sanasi'] = '15.01.2030';
        }
        controller.salaryFromController.text = '200 000';
        controller.salaryToController.text = '400 000';
        await controller.saveDraft(kind);
      }
      for (final kind in ['DAILY', 'REMOTE', 'JOB']) {
        expect(await controller.restoreDraft(kind), kind);
        expect(controller.titleController.text, 'Sinov $kind');
        await controller.submitAd();
        final post = api.posts.last;
        expect(post['title'], 'Sinov $kind');
        expect(post['salary_from'], 200000);
        expect(post['salary_to'], 400000);
        expect(post.containsKey('district_id'), kind != 'REMOTE');
        expect(post.containsKey('location'), kind != 'REMOTE');
        if (kind == 'DAILY') expect(post['content'], contains('15.01.2030'));
        expect(controller.hasDraft(kind), isFalse);
      }
      expect(api.posts.length, 3);
    },
  );

  testWidgets(
    'AI taklifi tasdiqlangandan keyin qo‘llanadi va e’lon yuborilmaydi',
    (tester) async {
      final api = Get.find<ApiController>() as _PostApi;
      final funcs = Get.find<FuncController>();
      funcs.barIndex.value = 2;
      funcs.hasToken.value = true;
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const AdPostingScreen(),
        ),
      );
      Future<void> tap(String label) async {
        final f = find.text(label);
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Masofaviy ishlar');
      controller.titleController.text = 'Dizayner';
      controller.phoneNumberController.text = '+998 90 123 45 67';
      await tap('AI yordamchi');
      expect(api.prompts, isEmpty);
      await tap('Sarlavha taklif qilish');
      expect(api.prompts.single, isNot(contains('+998')));
      expect(controller.titleController.text, 'Dizayner');
      await tap('Matnni qo‘llash');
      expect(controller.titleController.text, 'Sinov sarlavhasi');
      expect(api.posts, isEmpty);
      controller.titleController.clear();
    },
  );

  testWidgets('Tez e’lon ma’lumotlarni to‘ldiradi, o‘zi joylamaydi', (t) async {
    Get.find<FuncController>().hasToken.value = true;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      GetMaterialApp(theme: AppTheme.lightTheme, home: const AdPostingScreen()),
    );
    await t.ensureVisible(find.text('Tez e’lon'));
    await t.tap(find.text('Tez e’lon'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Ovoz bilan yozish'), findsOneWidget);
    await t.enterText(
      find.byType(TextField).last,
      'Masofaviy dizayner kerak, oylik 4–6 million, telefon +998 90 123 45 67',
    );
    await t.pump();
    await t.tap(find.text('Qoralama tayyorlash'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Masofaviy ishlar').last);
    await t.tap(find.text('Masofaviy ishlar').last);
    await t.pumpAndSettle();
    expect(controller.selectedJobType.value, 'REMOTE');
    expect(controller.salaryFromController.text, '4 000 000');
    expect(controller.salaryToController.text, '6 000 000');
    expect(controller.contentController.text, isNot(contains('998')));
    expect(controller.phoneNumberController.text, '+998 90 123 45 67');
    expect((Get.find<ApiController>() as _PostApi).posts, isEmpty);
    expect(t.takeException(), isNull);
  });
}
