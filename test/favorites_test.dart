import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:ishtopchi/config/theme/app_theme.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/controllers/theme_controller.dart';
import 'package:ishtopchi/core/models/wish_list.dart';
import 'package:ishtopchi/modules/favorites/views/favorites_screen.dart';

class _Fake extends ApiController {
  @override
  Future<void> fetchWishlist() async {}
  @override
  Future<bool> removeFromWishlist(int wishlistId) async {
    Get.find<FuncController>().wishList.removeWhere((e) => e.id == wishlistId);
    return true;
  }

  @override
  Future<Map<String, dynamic>> fetchServiceProviderSummary(
    int profileId,
  ) async => {
    'average_rating': 4.8,
    'review_count': 2,
    'completed_services': 7,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ishtopchi_saved_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
  });

  setUp(() {
    Get.testMode = true;
    Get.put(FuncController());
    Get.put<ApiController>(_Fake());
    Get.put(ThemeController());

    final f = Get.find<FuncController>();
    f.globalToken.value = 'test';
    f.wishList.assignAll([
      WishList(id: 1, title: 'Farmatsevt', createdAt: '2025-01-01'),
      WishList(
        id: 2,
        title: 'Muhandis',
        createdAt: '2026-01-01',
        jobType: 'REMOTE',
      ),
      WishList.fromJson({
        'id': 3,
        'post_type': 'SERVICE',
        'title': 'Qo‘qonda elektr xizmatlari',
        'service_provider': {'id': 1, 'availability': 'AVAILABLE'},
        'category': {'id': 3},
        'salary_from': 300000,
      }),
      WishList.fromJson({
        'id': 4,
        'post_type': 'SERVICE',
        'title': 'Elektr ustasi',
        'service_availability': 'BUSY',
        'service_provider': {'id': 1, 'availability': 'AVAILABLE'},
        'category': {'id': 3},
      }),
      WishList(
        id: 5,
        title: 'Ta’mirlash',
        postType: 'SERVICE',
        serviceAvailability: 'AVAILABLE',
        isOpen: false,
      ),
    ]);
  });
  tearDown(Get.reset);
  Future<void> show(
    WidgetTester tester, {
    double width = 390,
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 900),
            textScaler: TextScaler.linear(scale),
          ),
          child: const FavoritesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f.first);
    await tester.pumpAndSettle();
  }

  testWidgets('status, search, rating and removal', (t) async {
    await show(t);
    expect(find.text('5 ta saqlangan'), findsOneWidget);
    await tap(t, find.text('Xizmatlar (3)'));
    expect(find.text('(7 ta xizmat)'), findsNWidgets(2));
    await tap(t, find.text('Bandman'));
    expect(find.text('Elektr ustasi'), findsOneWidget);
    expect(find.text('Qo‘qonda elektr xizmatlari'), findsNothing);
    await tap(t, find.text('Faol emas'));
    expect(find.text('Ta’mirlash'), findsOneWidget);
    await tap(t, find.text('Barchasi'));
    await tap(t, find.byTooltip('Qidiruv'));
    await t.enterText(find.byType(TextField), 'qoqon elektr');
    await t.pumpAndSettle();
    expect(find.text('Elektr ustasi'), findsNothing);
    await tap(t, find.byTooltip('Saqlanganlardan olib tashlash'));
    expect(find.text('4 ta saqlangan'), findsOneWidget);
    expect(find.text('Mos natija topilmadi'), findsOneWidget);
  });
  testWidgets('expired service is inactive and numeric price is parsed', (
    t,
  ) async {
    final item = WishList.fromJson({
      'id': 6,
      'post_type': 'SERVICE',
      'title': 'Usta',
      'service_availability': 'AVAILABLE',
      'service_available_until': '2000-01-01T00:00:00Z',
      'salary_from': 500000,
    });
    expect(item.salaryFrom, '500000');
    Get.find<FuncController>().wishList.assignAll([item]);
    await show(t);
    await tap(t, find.text('Xizmatlar (1)'));
    await tap(t, find.text('Bo‘shman'));
    expect(find.text('Usta'), findsNothing);
    await tap(t, find.text('Faol emas'));
    expect(find.text('Usta'), findsOneWidget);
  });
  testWidgets('retry and empty state', (t) async {
    await show(t);
    final api = Get.find<ApiController>();
    api.wishlistFailed.value = true;
    await t.pump();
    expect(find.text('Qayta urinish'), findsOneWidget);
    expect(find.text('Farmatsevt'), findsOneWidget);
    api.wishlistFailed.value = false;
    Get.find<FuncController>().wishList.clear();
    await t.pump();
    expect(find.text('Hali saqlanganlar yo‘q'), findsOneWidget);
  });
  testWidgets('responsive service list and grid', (t) async {
    await show(t, width: 320);
    await tap(t, find.text('Xizmatlar (3)'));
    await tap(t, find.byTooltip('Filtrlash'));
    await tap(t, find.text('Panjara'));
    expect(t.takeException(), isNull);
    expect(Get.find<FuncController>().storage.read('favorites_grid'), true);
    for (final width in [320.0, 360.0, 390.0, 768.0]) {
      await show(t, width: width, scale: 1.8);
      expect(t.takeException(), isNull);
    }
  });
  testWidgets('sort, related items and filters', (t) async {
    await show(t);
    await tap(t, find.byTooltip('Filtrlash'));
    await tap(t, find.text('Ro‘yxat'));
    await tap(t, find.byTooltip('Saralash'));
    await tap(t, find.text('Eskilari'));
    expect(Get.find<FuncController>().storage.read('favorites_newest'), false);
    expect(
      t.getTopLeft(find.text('Farmatsevt')).dy,
      lessThan(t.getTopLeft(find.text('Muhandis')).dy),
    );
    await tap(t, find.text('Xizmatlar (3)'));
    await tap(t, find.byTooltip('Amallar'));
    await tap(t, find.text('O‘xshashlarini topish'));
    expect(find.text('Elektr ustasi'), findsOneWidget);
    expect(find.text('Ta’mirlash'), findsNothing);
  });
}
