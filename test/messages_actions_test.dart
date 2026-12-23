import 'dart:io';
import 'package:ishtopchi/core/models/message_model.dart'
    show ChatRoomMessagesResponse;
import 'package:ishtopchi/modules/messages/views/message_detail_screen.dart';
import 'package:flutter/material.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart' hide Data;
import 'package:ishtopchi/config/theme/app_theme.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/core/models/chat_rooms.dart';
import 'package:ishtopchi/core/models/user_me.dart' as me;
import 'package:ishtopchi/modules/messages/controllers/messages_controller.dart';
import 'package:ishtopchi/modules/messages/views/messages_screen.dart';

class _OfflineApi extends ApiController {
  @override
  Future<List<Map<String, dynamic>>> fetchMyServiceOrders() async => [];
  @override
  Future<ChatRoomMessagesResponse> fetchChatRoomMessages(
    int chatRoomId, {
    int page = 1,
    int limit = 20,
  }) async => ChatRoomMessagesResponse.fromJson({
    'data': [
      {
        'id': page,
        'sender': {'id': 91002},
        'receiver': {'id': 91001},
        'chatRoom': {'id': chatRoomId},
        'content': page == 1 ? 'Salom' : 'Oldingi matn',
        'created_at': '2026-01-0${3 - page}T09:00:00Z',
      },
    ],
    'meta': {'page': page, 'totalPages': 2, 'total': 2, 'limit': 1},
  });
  final prompts = <String>[];
  @override
  Future<Map<String, dynamic>> sendAiChat(String message) async {
    prompts.add(message);
    return {
      'data': {
        'messages': [
          {'role': 'assistant', 'content': 'Sinov taklifi'},
        ],
      },
    };
  }

  final deleted = <(int, bool)>[];

  @override
  Future<void> deleteConversation(
    int roomId, {
    bool forEveryone = false,
  }) async {
    deleted.add((roomId, forEveryone));
  }
}

class _OfflineMessages extends MessagesController {
  @override
  void onInit() {
    super.onInit();
    chatRoomsModel.value = ChatRooms(
      data: Data(
        postOwnerRooms: [],
        applicationRooms: [],
        otherRooms: [
          for (final id in [11, 12])
            OtherRoom(
              id: id,
              user1: User(
                id: 91001,
                firstName: 'Men',
                verified: false,
                isBlocked: false,
                createdAt: '2026-12-16T08:00:00Z',
                updatedAt: '2026-12-16T08:00:00Z',
              ),
              user2: User(
                id: 91002,
                firstName: 'Ali',
                lastName: 'Valiyev',
                verified: false,
                isBlocked: false,
                createdAt: '2026-12-16T08:00:00Z',
                updatedAt: '2026-12-16T08:00:00Z',
              ),
              createdAt: '2026-12-16T08:00:00Z',
              updatedAt: '2026-12-16T08:00:00Z',
              isApplicantRejected: false,
            ),
        ],
        meta: Meta(total: 2, page: 1, limit: 100, totalPages: 1),
      ),
    );
  }

  @override
  Future<void> fetchMessages() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ishtopchi_chat_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
  });

  late _OfflineApi api;
  setUp(() async {
    Get.testMode = true;
    await GetStorage().remove('token');
    await GetStorage().remove('pinned_chats_91001');
    final funcs = Get.put(FuncController());
    funcs.userMe.value = me.UserMe(data: me.Data(id: 91001));
    api = Get.put<ApiController>(_OfflineApi()) as _OfflineApi;
    await GetStorage().remove('archived_chats_91001');
    await GetStorage().write('token', 'widget-test');
    Get.put<MessagesController>(_OfflineMessages());
  });
  tearDown(() async {
    await GetStorage().remove('token');
    Get.reset();
  });

  testWidgets(
    'uzoq bosish chatni qadash va barcha xonalarini o‘chirishni ochadi',
    (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: MessagesScreen()),
        ),
      );
      await tester.longPress(find.text('Ali Valiyev'));
      await tester.pumpAndSettle();
      expect(find.text('Qadash'), findsOneWidget);
      await tester.tap(find.text('Qadash'));
      await tester.pumpAndSettle();
      expect(GetStorage().read<List<dynamic>>('pinned_chats_91001'), [91002]);

      await tester.longPress(find.text('Ali Valiyev'));
      await tester.pumpAndSettle();
      expect(find.text('Suhbatni o‘chirish'), findsOneWidget);
      await tester.tap(find.text('Suhbatni o‘chirish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Faqat men uchun'));
      await tester.pumpAndSettle();
      expect(api.deleted.toSet(), {(11, false), (12, false)});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Arxivlash va qayta tiklash barcha bog‘liq xonalarga tegishli', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: MessagesScreen()),
      ),
    );
    Future<void> tap(String title) async {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
    }

    await tester.longPress(find.text('Ali Valiyev'));
    await tester.pumpAndSettle();
    await tap('Arxivga olish');
    expect(find.text('Ali Valiyev'), findsNothing);
    expect(GetStorage().read<List<dynamic>>('archived_chats_91001'), [91002]);
    await tap('Arxiv (1)');
    await tester.longPress(find.text('Ali Valiyev'));
    await tester.pumpAndSettle();
    await tap('Arxivdan chiqarish');
    await tap('Barchasi (1)');
    expect(find.text('Ali Valiyev'), findsOneWidget);
    expect(api.deleted, isEmpty);
  });
  testWidgets('320 dp, katta matn, xizmat bo‘yicha qidirish', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Get.find<MessagesController>().services[11] = 'Elektr xizmati';
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        builder:
            (ctx, child) => MediaQuery(
              data: MediaQuery.of(
                ctx,
              ).copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
        home: const Scaffold(body: MessagesScreen()),
      ),
    );
    await tester.tap(find.text('Xizmatlar (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Qidiruv'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Ali Valiyev'), findsNothing);
    await tester.enterText(find.byType(TextField), 'elektr');
    await tester.pumpAndSettle();
    expect(find.text('Ali Valiyev'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tarix sahifalari va xabarlardan qidirish', (tester) async {
    await GetStorage().remove('token');
    final room =
        Get.find<MessagesController>()
            .chatRoomsModel
            .value
            ?.data
            .otherRooms
            .first;
    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.lightTheme, home: const Scaffold()),
    );
    Get.find<FuncController>().globalToken.value = '';
    Get.to(() => const MessageDetailScreen(), arguments: room);
    await tester.pumpAndSettle();
    expect(find.text('Salom'), findsOneWidget);
    await tester.tap(find.byTooltip('AI javob taklifi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Vaqtni so‘ra');
    expect(api.prompts, isEmpty);
    await tester.tap(find.text('AI ga yuborish'));
    // The composer keeps a progress indicator until the suggestion closes.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.prompts.single, contains('Vaqtni so‘ra'));
    expect(api.prompts.single, isNot(contains('Salom')));
    await tester.tap(find.text('Matn maydoniga qo‘yish'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Sinov taklifi',
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Avvalgi xabarlarni yuklash'));
    await tester.pumpAndSettle();
    expect(find.text('Oldingi matn'), findsOneWidget);
    await tester.tap(find.byTooltip('Xabarlardan qidirish'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'oldin');
    await tester.pumpAndSettle();
    expect(find.text('Salom'), findsNothing);
    expect(find.text('Oldingi matn'), findsOneWidget);
  });

  testWidgets(
    'Filtrni qo‘llash va tozalash, son kelmagan bo‘lsa o‘qilmagan filtri yashirin',
    (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: MessagesScreen()),
        ),
      );
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.byTooltip('Filtrlash'));
      expect(find.text('O‘qilmagan'), findsNothing);
      await tap(find.text('Tasdiqlangan foydalanuvchilar'));
      await tap(find.text('Qo‘llash'));
      expect(find.text('Ali Valiyev'), findsNothing);
      await tap(find.byTooltip('Filtrlash'));
      await tap(find.text('Tozalash').last);
      expect(find.text('Ali Valiyev'), findsOneWidget);
    },
  );
}
