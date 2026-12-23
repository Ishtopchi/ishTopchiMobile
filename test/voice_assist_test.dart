import 'dart:convert';
import 'package:speech_to_text/speech_to_text.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart' hide Data;
import 'package:ishtopchi/config/theme/app_theme.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/core/models/post_model.dart';
import 'package:ishtopchi/modules/login/controllers/login_controller.dart';
import 'package:ishtopchi/modules/login/views/login_screen.dart';
import 'package:ishtopchi/modules/ai/quick_assist.dart';
import 'package:ishtopchi/modules/ai/views/ai_assistant_screen.dart';

class _Api extends ApiController {
  String? requested;
  @override
  Future<bool> generateOtp(
    String phoneNumber, {
    bool openVerification = true,
  }) async {
    requested = phoneNumber;
    return true;
  }

  @override
  Future<List<Data>> assistantLookup(String type, String query) async {
    requested = type;
    return [Data(id: 1, title: 'Usta sinovi')];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('voice_assist');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
  });
  late _Api api;
  setUp(() {
    Get.testMode = true;
    Get.put(FuncController());
    api = _Api();
    Get.put<ApiController>(api);
  });
  tearDown(Get.reset);
  test('Ovozdan olingan matnda kunlik to‘lov, vaqt va hudud', () {
    final d = JobNote(
      'Farg‘onada ikki kunlik ish, kuniga uch yuz ming so‘m, soat 9 dan 18 gacha',
    );
    expect(d.kind, 'DAILY');
    expect(d.duration, '2');
    expect(d.from, '300000');
    expect(d.hours, '9:00 – 18:00');
    expect(
      d.match([
        {'id': 3, 'name': 'Farg‘ona viloyati'},
      ], 'name'),
      3,
    );
    expect(
      d.match([
        {'id': 5, 'name': 'Qo‘qon'},
      ], 'name'),
      isNull,
    );
  });
  test('Ish, xizmat va murakkab so‘rovlar ajratiladi', () {
    expect(simpleLookup('Qo‘qonda ish kerak'), (type: 'JOB', query: 'qo‘qon'));
    expect(simpleLookup('Qo‘qonda santexnik xizmati kerak')?.type, 'SERVICE');
    expect(simpleLookup('5 milliondan yuqori ish'), isNull);
    expect(simpleLookup('Rezyume yozib ber'), isNull);
    expect(
      JobNote('Sotuvchi kerak oylik besh milliondan yetti milliongacha').to,
      '7000000',
    );
  });
  for (final width in [320.0, 390.0, 768.0]) {
    testWidgets('Kirish va Telegram kodi, SMS siz $width', (t) async {
      Get.put(LoginController());
      t.view.physicalSize = Size(width, 820);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 820),
              textScaler: const TextScaler.linear(1.3),
            ),
            child: const LoginScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('SMS'), findsNothing);
      expect(find.text('Google'), findsOneWidget);
      expect(find.text('Telegram'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, '901234567');
      await t.pump();
      await t.ensureVisible(find.text('Telegram'));
      await t.pumpAndSettle();
      await t.tap(find.text('Telegram'));
      await t.pumpAndSettle();
      expect(api.requested, '901234567');
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'Oddiy xizmat so‘rovi AI limiti bo‘lmasa ham serverdan izlanadi',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const AiAssistantScreen(),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(
        find.byType(TextField),
        'Qo‘qonda santexnik xizmati kerak',
      );
      await t.tap(find.byTooltip('Yuborish'));
      await t.pumpAndSettle();
      expect(api.requested, 'SERVICE');
      expect(find.text('Usta sinovi'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Ovoz faqat matnga aylanadi, tasdiqsiz yuborilmaydi', (t) async {
    const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? locale;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'locales') return ['uz_UZ:O‘zbek'];
      if (call.method == 'listen') locale = call.arguments['localeId'];
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(
      GetMaterialApp(
        locale: const Locale('uz'),
        theme: AppTheme.lightTheme,
        home: const AiAssistantScreen(),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ovoz bilan yozish'));
    await t.pump();
    expect(locale, 'uz_UZ');
    final data = jsonEncode({
      'alternates': [
        {'recognizedWords': 'Qo‘qonda ish kerak', 'confidence': 0.95},
      ],
      'resultType': 2,
    });
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall('textRecognition', data)),
      (_) {},
    );
    await t.pump();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      'Qo‘qonda ish kerak',
    );
    expect(api.requested, isNull);
    await t.tap(find.byTooltip('Yuborish'));
    await t.pumpAndSettle();
    expect(api.requested, 'JOB');
    await SpeechToText().cancel();
  });
}
