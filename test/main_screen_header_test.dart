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
import 'package:ishtopchi/modules/ad_posting/controllers/ad_posting_controller.dart';
import 'package:ishtopchi/modules/main/views/main_screen.dart';
import 'package:ishtopchi/modules/messages/controllers/messages_controller.dart';

class _Session extends FuncController {
  @override
  String? getToken() => hasToken.value ? 'offline-test' : null;
}

class _OfflineApiController extends ApiController {
  @override
  Future<List<Never>> assistantLookup(String type, String query) async {
    expect(type, 'JOB');
    expect(query, 'qo‘qon');
    return [];
  }

  @override
  Future<Map<String, dynamic>> fetchAiChat() async => {
    'enabled': true,
    'remaining_today': 3,
    'messages': [],
  };
  @override
  Future<void> fetchPosts({
    int page = 1,
    int limit = 10,
    String? search,
    String? postType,
  }) async {}

  @override
  Future<void> getMe() async {}

  @override
  Future<void> fetchUserStats() async {}

  @override
  Future<void> fetchWishlist() async {}

  @override
  Future<List<Map<String, dynamic>>> fetchRegions() async => [];

  @override
  Future<List<Map<String, dynamic>>> fetchCategories({
    String? categoryType,
  }) async => [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ishtopchi_header_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
  });

  setUp(() {
    Get.testMode = true;
    Get.put<FuncController>(_Session());
    Get.put<ApiController>(_OfflineApiController());
    Get.put(ThemeController());
    Get.put(AdPostingController());
    Get.put(MessagesController());
  });
  tearDown(Get.reset);

  testWidgets('asosiy bo‘limlarning sarlavhasi tanlovga mos o‘zgaradi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.lightTheme, home: const MainScreen()),
    );
    final funcs = Get.find<FuncController>();
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Ishtopchi'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Bildirishnomalar'), findsOneWidget);
    for (final (index, title, action) in [
      (1, 'Saqlanganlar', 'Saqlanganlarni yangilash'),
      (2, 'E’lon joylash', ''),
      (3, 'Chatlar', 'Xabarlarni yangilash'),
      (4, 'Mening profilim', 'Sozlamalar'),
    ]) {
      funcs.setBarIndex(index);
      await tester.pump();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(title)),
        findsOneWidget,
      );
      if (action.isNotEmpty) expect(find.byTooltip(action), findsOneWidget);
      expect(tester.takeException(), isNull, reason: title);
    }
  });

  testWidgets('AI qidiruv klaviaturani va qidiruv rejimini saqlaydi', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = Get.find<FuncController>();

    await t.pumpWidget(
      GetMaterialApp(theme: AppTheme.lightTheme, home: const MainScreen()),
    );
    await t.pumpAndSettle();
    c.hasToken.value = true;
    await t.tap(find.text('AI yordamchi'));
    await t.pumpAndSettle();
    expect(find.text('Tez e’lon'), findsNothing);
    final field = find.byType(TextField).last;
    await t.tap(field);
    await t.pump();
    t.view.viewInsets = const FakeViewPadding(bottom: 320);
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    t.testTextInput.enterText('manga Qo‘qon shahardan ish kerak');
    await t.pump();
    await t.tap(find.byTooltip('Yuborish'));
    await t.pumpAndSettle();
    expect(find.textContaining('Mos e’lon topilmadi'), findsOneWidget);
    expect(c.barIndex.value, 0);
    expect(Get.find<AdPostingController>().requestedNote.value, isNull);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
