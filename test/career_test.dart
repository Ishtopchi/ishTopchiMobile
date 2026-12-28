import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/core/models/post_model.dart' show Data;
import 'package:ishtopchi/modules/main/views/job_matches.dart';
import 'package:ishtopchi/modules/profile/views/premium_trial.dart';

void main() {
  test('Tashkent midnight and daily listings', () {
    final p = Data(
      jobType: 'DAILY',
      content: 'Ish\nBoshlanish sanasi: 02.01.2027',
    );
    expect(startsToday(p, DateTime.utc(2027, 1, 1, 18, 59)), false);
    expect(startsToday(p, DateTime.utc(2027, 1, 1, 19)), true);
    p.jobType = 'FULL_TIME';
    expect(startsToday(p, DateTime.utc(2027, 1, 1, 19)), false);
  });
  test('Median ignores missing salary, requires three comparable listings', () {
    final rows = [
      Data(salaryFrom: '10000.00'),
      Data(),
      Data(salaryFrom: '30000'),
    ];
    expect(salarySummary(rows), '');
    rows.add(Data(salaryFrom: '20000'));
    expect(salarySummary(rows), contains('20 000'));
  });
  testWidgets('Trial has no payment and only changes preview', (t) async {
    await t.pumpWidget(const MaterialApp(home: PremiumTrial()));
    await t.tap(find.text('TOP'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('TOP · Sotuvchi'), 200);
    expect(find.text('TOP · Sotuvchi'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Sinov sozlamalarini tozalash'),150);
    await t.pumpAndSettle();
    await t.tap(find.text('Sinov sozlamalarini tozalash'));
    await t.pumpAndSettle();
    expect(find.text('TOP · Sotuvchi'), findsNothing);
  });
}
