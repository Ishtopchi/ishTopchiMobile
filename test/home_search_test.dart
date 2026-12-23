import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/core/utils/home_search.dart';

void main() {
  test('Hudud va qidiruv niyati taklifda saqlanadi', () {
    expect(
      homeSearchProposal('Koqonda santxnik kerak', []),
      'Qo‘qon santexnik',
    );
    expect(
      homeSearchProposal('Qoqon santexnik ish bormi', []),
      'Qo‘qon santexnik ish',
    );
    expect(
      homeSearchProposal('Toshkentdan ish kerak', ['Toshkent shahri']),
      'Toshkent ish',
    );
    expect(homeSearchProposal('omborda ish', []), isNull);
  });
  test('Taklif asl matnni o‘zgartirmaydi', () {
    expect(
      homeSuggestion('Koqonda santxnik kerak'),
      'Qo‘qonda santexnik kerak',
    );
    expect(
      homeSuggestion('Qoqon santexnik ish bormi'),
      'Qo‘qon santexnik ish bormi',
    );
    expect(homeSuggestion('Qo‘qonda ish'), isNull);
    expect(homeSuggestion('Toshkentdan ish kerak'), isNull);
  });
  test('Viloyat va tumanni ikki marta hisoblamaydi', () {
    final batch = areaQueries(
      {'district_id': 6, 'page': 2, 'limit': 10},
      [
        (region: 1, district: 3, name: 'a'),
        (region: 1, district: null, name: 'b'),
        (region: 2, district: 6, name: 'c'),
      ],
      2,
      6,
    );
    expect(batch, [
      {'region_id': 1, 'page': 2, 'limit': 10},
      {'district_id': 6, 'page': 2, 'limit': 10},
    ]);
  });
  test('Standart bitta hudud so‘rovi saqlanadi', () {
    final query = {'region_id': 8, 'search': 'Usta'};
    expect(areaQueries(query, [], 8, null), [query]);
  });
}
