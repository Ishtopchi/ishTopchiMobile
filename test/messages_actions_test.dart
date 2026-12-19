import 'dart:io';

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
    Get.put<MessagesController>(_OfflineMessages());
    await GetStorage().write('token', 'widget-test');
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
          home: const MessagesScreen(),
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
}
