import 'package:flutter_test/flutter_test.dart';
import 'package:rhine_arts_hall/api.dart';

void main() {
  test('formats ticket prices consistently', () {
    expect(money(128), '¥128.00');
    expect(money('88.5'), '¥88.50');
  });

  test('handles missing date values', () {
    expect(formatDate(null), '时间待定');
  });

  test('normalizes API arrays safely', () {
    expect(mapList(null), isEmpty);
    expect(mapList([{'id': 1}]).single['id'], 1);
  });
}
