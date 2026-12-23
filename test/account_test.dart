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
import 'package:ishtopchi/core/models/user_me.dart';
import 'package:ishtopchi/core/models/me_post_model.dart';
import 'package:ishtopchi/modules/profile/views/my_profile_screen.dart';
import 'package:ishtopchi/modules/profile/views/account_stats.dart';
import 'package:ishtopchi/modules/profile/views/my_posts_screen.dart';
import 'package:ishtopchi/modules/profile/views/my_resumes_screen.dart';

import 'package:ishtopchi/core/models/notification_model.dart'
    show NotificationResponse;
import 'package:ishtopchi/core/models/devices_model.dart'
    show DevicesData, DevicesModel;
import 'package:ishtopchi/modules/main/controllers/notification_controller.dart';
import 'package:ishtopchi/modules/main/views/notifications_screen.dart'
    show NotificationsScreen;
import 'package:ishtopchi/modules/profile/views/devices_screen.dart';
import 'package:ishtopchi/modules/profile/views/service_provider_screen.dart';

class _Fake extends ApiController {
  @override
  Future<List<Map<String, dynamic>>> fetchRegions() async => [];
  @override
  Future<Map<String, dynamic>?> fetchServiceProviderProfile() async => null;
  @override
  Future<List<Map<String, dynamic>>> fetchMyServiceListings() async => [];
  bool fail = false;
  @override
  Future<bool> fetchDevices() async {
    if (fail) return false;
    funcController.deviceId.value = 'here';
    funcController.devicesModel.value = DevicesModel(
      data: [
        DevicesData(
          id: 1,
          deviceId: 'here',
          deviceName: 'Pixel',
          isActive: true,
        ),
        DevicesData(id: 2, deviceId: 'old', deviceName: 'Old', isActive: false),
      ],
    );
    return true;
  }

  @override
  Future<NotificationResponse?> fetchNotifications({
    int page = 1,
    int limit = 10,
  }) async =>
      fail
          ? null
          : NotificationResponse.fromJson({
            'data': [
              {
                'id': page,
                'title': 'Inbox $page',
                'body': 'Body',
                'createdAt': '2026-01-10T00:00:00Z',
                'data': {'postId': '314'},
                'isRead': page == 1,
              },
            ],
            'meta': {'page': page, 'limit': 1, 'total': 2, 'totalPages': 2},
          });

  @override
  Future<void> fetchUserStats() async {}
  @override
  Future<void> fetchWishlist() async {}
  @override
  Future<void> fetchMeResumes({int page = 1, int limit = 10}) async {}
  @override
  Future<List<Map<String, dynamic>>> fetchMyServiceOrders() async => [
    {'id': 1},
  ];
  @override
  Future<List<MeData>> accountPosts() async => [
    MeData(
      id: 1,
      status: 'APPROVED',
      isOpen: true,
      title: 'Oshpaz',
      views: 26,
      postType: 'JOB',
    ),
    MeData(
      id: 2,
      status: 'PENDING',
      isOpen: true,
      title: 'Usta',
      views: 12,
      postType: 'SERVICE',
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ishtopchi_account_test_');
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

    f.userMe.value = UserMe.fromJson({
      'data': {
        'id': 91,
        'first_name': 'Ali',
        'last_name': 'Valiyev',
        'verified': true,
        'contact_email': 'test@example.org',
      },
    });
  });
  tearDown(Get.reset);
  test('Active limit counts only open approved jobs', () {
    expect(
      ApiController.activeJobCount([
        MeData(status: 'APPROVED', isOpen: true, postType: 'JOB'),
        MeData(status: 'PENDING', isOpen: true, postType: 'JOB'),
        MeData(status: 'APPROVED', isOpen: false, postType: 'JOB'),
        MeData(status: 'APPROVED', isOpen: true, postType: 'SERVICE'),
      ]),
      1,
    );
    expect(ApiController.maxActiveJobs, 3);
  });
  Future<void> render(
    WidgetTester t,
    Widget page, {
    double width = 360,
    double scale = 1,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 820);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
        home: page,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('Inbox retries and loads unread messages on next page', (
    t,
  ) async {
    final api = Get.find<ApiController>() as _Fake;
    api.fail = true;
    final inbox = Get.put(NotificationController());
    await render(t, const NotificationsScreen(), width: 320);
    expect(inbox.loadFailed.value, isTrue);
    api.fail = false;
    await inbox.refreshNotifications();
    await t.pumpAndSettle();
    expect(inbox.notifications.single.postId, 314);
    inbox.unreadOnly.value = true;
    await t.pumpAndSettle();
    await t.tap(find.text('Yana yuklash'));
    await t.pumpAndSettle();
    expect(inbox.hasMore.value, isFalse);
    expect(find.text('Inbox 2'), findsOneWidget);
    expect(find.text('Inbox 1'), findsNothing);
  });
  testWidgets('Sessions exclude inactive records and protect this device', (
    t,
  ) async {
    await render(t, const DevicesScreen(), width: 320);
    expect(find.text('Old'), findsNothing);
    await t.tap(find.text('Pixel'));
    await t.pumpAndSettle();
    expect(find.text('Yopish'), findsOneWidget);
    expect(find.text('Qurilmani o‘chirish'), findsNothing);
    await t.tap(find.text('Yopish'));
    await t.pumpAndSettle();
  });
  testWidgets('Service form opens on narrow phones', (t) async {
    await render(t, const ServiceProviderScreen(), width: 320);
    final add = find.text('Xizmat qo‘shish');
    await t.ensureVisible(add);
    await t.tap(add);
    await t.pumpAndSettle();
    expect(find.text('Yangi xizmat'), findsOneWidget);
  });
  testWidgets('Orders fit compact displays', (t) async {
    await render(t, const ServiceProviderScreen(openOrders: true), width: 320);
    expect(find.text('Jarayonda'), findsOneWidget);
    await t.tap(find.text('Yopilgan'));
    await t.pumpAndSettle();
    expect(find.text('Bu holatda buyurtma yo‘q'), findsOneWidget);
  });
  testWidgets('Personal details only appear after opening profile', (t) async {
    await render(t, const MyProfileScreen());
    expect(find.text('test@example.org'), findsNothing);
    await t.tap(find.text('Ali Valiyev'));
    await t.pumpAndSettle();
    expect(find.text('test@example.org'), findsOneWidget);
    expect(find.text('ID #91'), findsOneWidget);
  });
  for (final w in [320.0, 390.0, 768.0]) {
    testWidgets('Profile layout $w', (t) async {
      await render(t, const MyProfileScreen(), width: w, scale: 1.7);
      await t.drag(find.byType(ListView), const Offset(0, -1200));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Statistics use actual post views by type', (t) async {
    await render(t, const AccountStats());
    expect(find.text('38'), findsOneWidget);
    await t.tap(find.text('Xizmatlar'));
    await t.pumpAndSettle();
    expect(find.text('Oshpaz'), findsNothing);
    expect(find.text('Usta'), findsOneWidget);
    expect(find.text('12'), findsNWidgets(2));
  });
  testWidgets('Jobs exclude services', (t) async {
    await render(t, const MyPostsScreen(), width: 320);
    expect(find.text('Faol (1)'), findsOneWidget);
    expect(find.text('Usta'), findsNothing);
    await t.tap(find.text('Tekshiruvda (0)'));
    await t.pumpAndSettle();
    expect(find.text('Mos natija topilmadi'), findsOneWidget);
  });
  testWidgets('Security linked to profile visibility', (t) async {
    await render(t, const MyProfileScreen(section: 'security'), width: 320);
    expect(find.byType(SwitchListTile), findsOneWidget);
  });
  testWidgets('CV count reflects new limit', (t) async {
    await render(t, const MyResumesScreen(), width: 320);
    expect(find.text('Rezyumelar: 0 / 3'), findsOneWidget);
  });
}
