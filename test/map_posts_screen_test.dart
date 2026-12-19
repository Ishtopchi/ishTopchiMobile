import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ishtopchi/modules/main/views/map_posts_screen.dart';

void main() {
  testWidgets('map page keeps its controls visible if listings cannot load', (
    tester,
  ) async {
    Get.testMode = true;
    Get.reset();
    await tester.pumpWidget(const GetMaterialApp(home: MapPostsScreen()));
    expect(find.text('Xaritadagi e’lonlar'), findsOneWidget);
    expect(find.byTooltip('Yaqinlashtirish'), findsOneWidget);
    expect(find.byTooltip('Turgan joyimni ko‘rsatish'), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Xaritadagi e’lonlar'), findsOneWidget);
    expect(find.textContaining('yuklab bo‘lmadi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
