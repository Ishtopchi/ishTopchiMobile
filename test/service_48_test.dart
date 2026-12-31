import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/core/utils/district_options.dart';
import 'package:ishtopchi/core/utils/salary_format.dart';

void main() {
  test('Stored service prices keep their scale on edit', () {
    expect(parseServicePrice(formatSalary('100000.00')), 100000);
    expect(parseServicePrice('100 000 000'), 100000000);
    expect(parseServicePrice('9 999 999 999 999'), 9999999999999);
    for (final invalid in ['0', '-20', '', '10000000000000']) {
      expect(parseServicePrice(invalid), isNull);
    }
  });
  test('Switching regions uses only the selected districts', () {
    final regions = <Map<String, dynamic>>[
      {
        'id': 1,
        'districts': [
          {'id': 10, 'name': 'Qo‘qon'},
        ],
      },
      {
        'id': 2,
        'districts': [
          {'id': 20, 'name': 'Buxoro'},
        ],
      },
    ];
    expect(districtOptions(1, regions).single['id'], 10);
    expect(districtOptions(2, regions).single['id'], 20);
    expect(districtOptions(3, regions), isEmpty);
    expect(
      districtOptions(1, regions, [
        {
          'id': 10,
          'name': 'Qo‘qon',
          'region': {'id': 1},
        },
        {
          'id': 20,
          'name': 'Buxoro',
          'region': {'id': 2},
        },
        {'id': 10, 'name': 'Qo‘qon', 'region_id': 1},
      ]).single['id'],
      10,
    );
  });
}
