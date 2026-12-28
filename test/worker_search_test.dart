import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/core/models/resumes_model.dart';
import 'package:ishtopchi/core/models/worker_page.dart';
import 'package:ishtopchi/modules/main/views/worker_search_screen.dart';

Map<String, dynamic> row(int id, {bool visible = true, bool blocked = false}) =>
    {
      'id': id,
      'is_public': visible,
      'title': 'Usta $id',
      'content': 'Besh yil tajriba',
      'user': {'id': id, 'first_name': 'Nomzod', 'is_blocked': blocked},
    };
Resumes page(List<int> ids, {int pages = 1}) => publicWorkerPage({
  'data': ids.map((id) => row(id)).toList(),
  'meta': {'totalPages': pages},
}, 1);

Future<void> open(
  WidgetTester t,
  Future<Resumes> Function(String, int) load,
) async {
  t.view.physicalSize = const Size(320, 700);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(),
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: WorkerSearchScreen(load: load),
      ),
    ),
  );
  await t.pump();
}

void main() {
  test('Only explicit public CVs of other active users', () {
    final r = publicWorkerPage({
      'data': [
        row(1),
        row(2),
        row(3, visible: false),
        row(4, blocked: true),
        row(5)..remove('user'),
        row(6)..remove('is_public'),
        row(7)..['user']['deletedAt'] = 'today',
      ],
    }, 1);
    expect(r.data!.map((e) => e.id), [2]);
  });
  testWidgets(
    'Small screen, empty first page, details and pagination without duplicates',
    (t) async {
      await open(
        t,
        (_, p) async => page(switch (p) {
          1 => [1],
          2 => [2],
          _ => [2, 3],
        }, pages: 3),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Usta 2'));
      await t.pumpAndSettle();
      expect(find.text('Besh yil tajriba'), findsOneWidget);
      await t.ensureVisible(find.text('Yana ko‘rsatish'));
      await t.tap(find.text('Yana ko‘rsatish'));
      await t.pumpAndSettle();
      expect(find.text('Usta 2'), findsOneWidget);
      expect(find.text('Usta 3'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Ignore repeated submit and late results, clear resets the query',
    (t) async {
      final pending = Completer<Resumes>();
      final calls = <String>[];
      await open(t, (q, p) async {
        calls.add(q);
        return q == 'old' ? pending.future : page([q.isEmpty ? 2 : 3]);
      });
      final field = find.byType(TextField);
      await t.enterText(field, ' old ');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump();
      await t.tap(find.text('Qidirish'));
      await t.enterText(field, 'new');
      await t.pump();
      await t.tap(find.text('Qidirish'));
      await t.pump();
      pending.complete(page([4]));
      await t.pumpAndSettle();
      expect(find.text('Usta 3'), findsOneWidget);
      expect(find.text('Usta 4'), findsNothing);
      await t.tap(find.byTooltip('Tozalash'));
      await t.pumpAndSettle();
      expect(calls, ['', 'old', 'new', '']);
      expect(find.text('Usta 2'), findsOneWidget);
    },
  );
  testWidgets('Error, retry and empty state', (t) async {
    int calls = 0;
    await open(t, (_, p) async {
      if (++calls == 1) throw Exception();
      return page([]);
    });
    await t.pumpAndSettle();
    await t.tap(find.text('Qayta urinish'));
    await t.pumpAndSettle();
    expect(find.textContaining('Hozircha'), findsOneWidget);
  });
  testWidgets('Guest sees a single sign in action', (t) async {
    await open(t, (_, p) async => throw const WorkerLoginRequired());
    await t.pumpAndSettle();
    expect(find.text('Kirish'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
