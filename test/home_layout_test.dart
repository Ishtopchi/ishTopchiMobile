import 'package:flutter_map/flutter_map.dart' show FlutterMap;
// Asosiy sahifa: tepa qismi siqilmasligi va boshqaruvlari ishlashi.
//
// Foydalanuvchi shikoyati: joylashuv, eʼlonlar soni, filtr va koʻrinish
// tugmasi bitta qatorga tiqilib, elementlar siqilib qolgan edi. Endi ular
// ikki qatorga ajratilgan; bu test ularning istalgan ekran kengligi va
// shrift oʻlchamida sigʻishini, filtr varagʻi va almashtirgichlar esa
// avvalgidek ishlashini tekshiradi.

import 'dart:io';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart' hide Data;
import 'package:ishtopchi/config/theme/app_theme.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/core/models/post_model.dart';
import 'package:ishtopchi/core/models/user_me.dart' as me;
import 'package:ishtopchi/modules/main/views/main_content.dart';
import 'package:ishtopchi/modules/main/views/map_posts_screen.dart';
import 'package:ishtopchi/modules/main/views/skeleton_post_card.dart';

const _imageUrl = 'https://example.test/vacancy.jpg';

Data _post(int id) => Data(
  id: id,
  title: 'Katta savdo markaziga tajribali sotuvchi-konsultant kerak',
  content:
      'Mijozlar bilan ishlash, tovarlarni joylashtirish, kassa bilan '
      'ishlash va hisobot yuritish. Tajriba talab qilinadi.',
  salaryFrom: '12000000',
  salaryTo: '18000000',
  views: 12345,
  jobType: 'PROJECT_BASED',
  createdAt: '2026-10-01T10:00:00Z',
  pictureUrl: id.isEven ? _imageUrl : null,
  user: User(firstName: 'Abdulazizxon', lastName: 'Muhammadaminov'),
  category: Category(title: 'Savdo va xizmat koʻrsatish'),
  district: District(name: 'Mirzo Ulugʻbek tumani'),
);

class _OfflineHome extends ApiController {
  @override
  Future<List<Data>> fetchMapPosts({
    String? search,
    String? postType,
    bool changeType = false,
    String? jobType,
  }) async => [
    for (final id in [1, 3])
      _post(id)
        ..location = Location(
          latitude: id == 1 ? '40.53' : '40.69',
          longitude: '70.94',
        )
        ..jobType = 'DAILY',
  ];
  @override
  Future<void> fetchPosts({
    int page = 1,
    int limit = 10,
    String? search,
    String? postType,
  }) async {}
}

FuncController get _func => Get.find<FuncController>();

/// Sahifani eng "ogʻir" holatda quradi: uzun tuman nomi, katta son,
/// faol filtrlar va suratli eʼlonlar.
Future<void> _pumpHome(
  WidgetTester tester, {
  required double width,
  required double scale,
  required Brightness brightness,
  required bool grid,
  bool focusSearch = false,
}) async {
  final image = await tester.runAsync(
    () => createTestImage(width: 16, height: 10),
  );
  imageCache.clear();
  imageCache.putIfAbsent(
    const CachedNetworkImageProvider(_imageUrl),
    () => OneFrameImageStreamCompleter(
      SynchronousFuture(ImageInfo(image: image!)),
    ),
  );

  _func
    ..clearFilters()
    ..isGridView.value = grid
    ..isLoading.value = false
    ..postsLoadFailed.value = false
    ..hasMore.value = false;
  _func.totalPosts.value = 1234567;
  _func.posts.assignAll([for (var i = 0; i < 4; i++) _post(i)]);
  _func.userMe.value = me.UserMe(
    data: me.Data(
      district: me.District(name: 'Mirzo Ulugʻbek tumani, Qorasuv mavzesi'),
    ),
  );
  // Roʻyxatlar oldindan toʻldiriladi — varaq ochilganda tarmoqqa
  // murojaat qilinmaydi.
  _func.regions.assignAll([
    {'id': 1, 'name': 'Toshkent shahri'},
  ]);
  _func.categories.assignAll([
    {'id': 1, 'title': 'IT'},
  ]);
  _func.districts.assignAll([
    {'id': 11, 'name': 'Mirzo Ulugʻbek tumani'},
  ]);
  _func.selectedRegion.value = 1;
  _func.selectedDistrict.value = 11;

  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme:
          brightness == Brightness.dark
              ? AppTheme.darkTheme
              : AppTheme.lightTheme,
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
      home: Scaffold(
        body: SafeArea(child: MainContent(focusSearch: focusSearch)),
      ),
    ),
  );
  // Chiqish animatsiyalari tugashi uchun.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _openFilters(WidgetTester tester) async {
  await tester.ensureVisible(find.byTooltip('Filtr'));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byTooltip('Filtr'));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ishtopchi_home_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
    Get.put(FuncController());
    Get.put<ApiController>(_OfflineHome());
  });

  tearDownAll(Get.reset);

  const widths = [320.0, 360.0, 392.7, 430.0, 768.0];
  const scales = [1.0, 1.3];

  testWidgets('bosh sahifada xarita, qidiruv va to‘rtta yo‘nalish bor', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      width: 392.7,
      scale: 1,
      brightness: Brightness.light,
      grid: true,
    );
    expect(find.text('Xaritadan qidirish'), findsOneWidget);
    expect(find.text('Ishchi qidirish'), findsOneWidget);
    final workers = find.widgetWithText(OutlinedButton, 'Ishchi qidirish');
    expect(tester.getSize(workers).height, greaterThanOrEqualTo(48));
    expect(find.textContaining('AI yordamchi'), findsOneWidget);
    for (final title in [
      'Doimiy ish',
      'Xizmatlar',
      'Kunlik ishlar',
      'Masofaviy ish',
    ]) {
      expect(find.text(title), findsWidgets);
    }
    final categoryCard =
        find
            .ancestor(
              of: find.text('Doimiy ish'),
              matching: find.byType(Container),
            )
            .first;
    expect(tester.getSize(categoryCard).height, lessThan(125));
    final search = tester.widget<TextField>(find.byType(TextField).first);
    expect(search.decoration?.hintText, 'Ish va xizmat qidirish');
    await tester.ensureVisible(workers);
    await tester.pump();
    await tester.tap(workers);
    await tester.tap(workers);
    await tester.pumpAndSettle();
    expect(find.text('Kirish'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(workers, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    for (final scale in scales) {
      testWidgets('sahifa va filtr varagʻi sigʻadi — '
          'shrift ×$scale, ${brightness.name}', (tester) async {
        for (final width in widths) {
          for (final grid in [true, false]) {
            await _pumpHome(
              tester,
              width: width,
              scale: scale,
              brightness: brightness,
              grid: grid,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: 'sahifa, ${width}dp, ${grid ? "katak" : "roʻyxat"}',
            );
          }

          await _openFilters(tester);
          expect(
            tester.takeException(),
            isNull,
            reason: 'filtr varagʻi, ${width}dp',
          );
          await tester.tap(find.byTooltip('Close'));
          await tester.pump(const Duration(seconds: 1));
        }
      });
    }
  }

  testWidgets('tor ekranda filtrni tozalash bir qatorda qoladi', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      width: 320,
      scale: 1.3,
      brightness: Brightness.light,
      grid: true,
    );
    await _openFilters(tester);
    expect(tester.getSize(find.text('Tozalash')).height, lessThan(35));
    expect(tester.takeException(), isNull);
  });

  testWidgets('filtrda backenddan tashqari mavjud kasblar ham ko‘rinadi', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      width: 360,
      scale: 1,
      brightness: Brightness.light,
      grid: true,
    );
    await _openFilters(tester);
    final categoryField = find.byType(DropdownButtonFormField2<int>).last;
    await tester.ensureVisible(categoryField);
    await tester.tap(categoryField);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Santexnik'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Santexnik'), findsOneWidget);
  });

  testWidgets('koʻrinish almashtirgichi katak va roʻyxatni tanlaydi', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      width: 392.7,
      scale: 1,
      brightness: Brightness.dark,
      grid: true,
      focusSearch: true,
    );

    await tester.tap(find.byTooltip('Ro‘yxat ko‘rinishi'));
    await tester.pump(const Duration(seconds: 1));
    expect(_func.isGridView.value, isFalse);
    expect(tester.takeException(), isNull);

    // Tanlangan variantni qayta bosish holatni oʻzgartirmaydi.
    await tester.tap(find.byTooltip('Ro‘yxat ko‘rinishi'));
    await tester.pump(const Duration(seconds: 1));
    expect(_func.isGridView.value, isFalse);

    await tester.tap(find.byTooltip('Katak ko‘rinishi'));
    await tester.pump(const Duration(seconds: 1));
    expect(_func.isGridView.value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ish turi va jadvali yagona tanlovda filtrlanadi', (
    tester,
  ) async {
    _func.mainFeedFilter.value = 'JOB';
    await _pumpHome(
      tester,
      width: 393,
      scale: 1,
      brightness: Brightness.light,
      grid: false,
    );
    await _openFilters(tester);
    await tester.ensureVisible(find.text('Masofaviy ish').last);
    await tester.tap(find.text('Masofaviy ish').last);
    await tester.pump();
    await tester.ensureVisible(find.text('Yarim stavka'));
    await tester.tap(find.text('Yarim stavka'));
    await tester.pump();
    expect(_func.jobType.value, isNull);
    expect(_func.employmentType.value, 'PART_TIME');
    expect(tester.takeException(), isNull);
  });

  testWidgets('yuklash xatosi bo‘sh natijadan alohida ko‘rinadi', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      width: 320,
      scale: 1.3,
      brightness: Brightness.light,
      grid: false,
    );
    _func.posts.clear();
    _func.postsLoadFailed.value = true;
    await tester.pump();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pump();
    expect(find.text('E’lonlarni yuklab bo‘lmadi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yuklanish va bo‘sh natija alohida ko‘rinadi', (tester) async {
    await _pumpHome(
      tester,
      width: 320,
      scale: 1.3,
      brightness: Brightness.dark,
      grid: false,
    );
    _func.posts.clear();
    _func.isLoading.value = true;
    await tester.pump();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pump();
    expect(find.byType(SkeletonPostCard), findsWidgets);
    expect(tester.takeException(), isNull);

    _func.isLoading.value = false;
    await tester.pump();
    expect(find.text('Postlar mavjud emas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filtr tugmasida faol filtrlar soni chiqadi', (tester) async {
    await _pumpHome(
      tester,
      width: 392.7,
      scale: 1,
      brightness: Brightness.light,
      grid: true,
    );
    // Viloyat va tuman tanlangan.
    expect(find.text('2'), findsOneWidget);

    _func.jobType.value = 'REMOTE';
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('varaqdagi tanlov tugmalari tanlaydi va bekor qiladi', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      width: 392.7,
      scale: 1,
      brightness: Brightness.dark,
      grid: true,
    );
    await _openFilters(tester);

    // Kartadagi yorliq ham shu matnda boʻlishi mumkin — varaqdagisi
    // daraxtda oxirgisi.
    Finder pill(String label) => find.text(label).last;

    await tester.tap(pill('Masofaviy ish'));
    await tester.pump();
    expect(_func.jobType.value, 'REMOTE');

    await tester.tap(pill('Kunlik ish'));
    await tester.pump();
    expect(_func.jobType.value, 'DAILY', reason: 'bitta tanlov qoladi');

    await tester.tap(pill('Kunlik ish'));
    await tester.pump();
    expect(_func.jobType.value, isNull, reason: 'qayta bosish bekor qiladi');

    await tester.ensureVisible(pill('Yarim stavka'));
    await tester.pump();
    await tester.tap(pill('Yarim stavka'));
    await tester.pump();
    expect(_func.employmentType.value, 'PART_TIME');

    // Yopish tugmasi varaqni yopadi, tanlovlar saqlanadi.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Filtrlash'), findsNothing);
    expect(_func.employmentType.value, 'PART_TIME');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Taklif tanlangach qidiruv natijalari ochiladi', (t) async {
    await _pumpHome(
      t,
      width: 360,
      scale: 1,
      brightness: Brightness.light,
      grid: false,
    );
    final field = find.byType(TextField).first;
    await t.enterText(field, 'Koqonda santxnik kerak');
    await t.pump(const Duration(milliseconds: 500));
    expect(_func.searchQuery.value, 'Koqonda santxnik kerak');
    final hint = find.textContaining('demoqchimisiz');
    await t.ensureVisible(hint);
    await t.pumpAndSettle();
    await t.tap(hint);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    expect(_func.searchQuery.value, 'Qo‘qon santexnik');
    expect(find.text('Qidiruv natijalari'), findsOneWidget);
    expect(t.takeException(), isNull);
    _func.searchQuery.value = '';
  });
  testWidgets('Xarita ro‘yxat va panjarada 320 dp ekranga sig‘adi', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const MapPostsScreen()),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('e’lonlar · 2'), findsOneWidget);
    await t.tap(find.byTooltip('Panjara'));
    await t.pump();
    expect(t.takeException(), isNull);
    final manual = find.text('Boshqa joyni tanlash');
    await t.ensureVisible(manual);
    await t.pump();
    await t.tap(manual);
    await t.pump();
    expect(find.text('Xaritada kerakli joyni bosing'), findsOneWidget);
    final rect = t.getRect(find.byType(FlutterMap));
    final panel =
        t
            .widget<DraggableScrollableSheet>(
              find.byType(DraggableScrollableSheet),
            )
            .controller!;
    panel.jumpTo(.16);
    await t.pump();
    await t.pump();
    final gap =
        rect.bottom -
        panel.pixels -
        t.getBottomLeft(find.text('Hozirgi joyim')).dy;
    expect(gap, inInclusiveRange(6, 36));
    final map = t.widget<FlutterMap>(find.byType(FlutterMap));
    final center = rect.topLeft + Offset(rect.width * .52, rect.height * .38);
    await t.tapAt(center);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(find.byIcon(Icons.location_pin), findsOneWidget);
    final first = map.mapController!.camera.center;
    await t.tapAt(center + const Offset(53, 18));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(map.mapController!.camera.center, isNot(first));
    expect(t.takeException(), isNull);
  });
}
