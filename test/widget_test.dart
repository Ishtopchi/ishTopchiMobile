import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ishtopchi/config/routes/app_routes.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/modules/splash/splash_screen.dart';

class _GuestSession extends FuncController {
  @override
  void onInit() {}

  @override
  Future<void> checkAndHandleDevice() async {}

  @override
  String? getToken() => null;

  @override
  void logFcmToken() {}
}

void main() {
  tearDown(Get.reset);

  testWidgets('Ochilish ekranidan asosiy sahifaga o‘tadi', (tester) async {
    Get.put<FuncController>(_GuestSession());
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.splash,
        getPages: [
          GetPage(name: AppRoutes.splash, page: () => const SplashScreen()),
          GetPage(
            name: AppRoutes.main,
            page: () => const Scaffold(body: Text('Asosiy')),
          ),
        ],
      ),
    );

    expect(find.text('Ishtopchi'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Asosiy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
