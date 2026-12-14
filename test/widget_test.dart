import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rhine_arts_hall/main.dart';
import 'package:rhine_arts_hall/rehearsal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Api.load();
  });
  test('venue times, numeric sorting and server validation', () {
    expect(dateOf('2026-12-01T11:30Z'), '2026.12.01  周二  19:30');
    expect(labelOrder('2排', '10排'), lessThan(0));
    expect(Api.normalize(' http://192.168.0.6:4000/api/ '),
        'http://192.168.0.6:4000');
    for (final bad in [
      'http://example.com',
      'https://a@b',
      'https://host?extra=1',
      'https://host/path',
      'file:///tmp'
    ]) {
      expect(() => Api.normalize(bad), throwsException);
    }
  });
  test('tier reservation, capacity, cancellation and expiry on restart',
      () async {
    await Api.saveCustomerSession(Rehearsal.session, Rehearsal.phone);
    Future<int> left() async =>
        Api.rows(await Api.get('/api/ticketing/events/1/ticket-types'))
            .first['available'];
    Future<dynamic> buy() => Api.post('/api/ticketing/orders',
        {'eventId': '1', 'ticketTypeId': 10, 'quantity': 6});
    expect(await left(), 6);
    final d = (await buy())['data'];
    expect(await left(), 0);
    await expectLater(buy(), throwsException);
    await Api.post('/api/ticketing/orders/${d['id']}/cancel', {});
    expect(await left(), 6);
    await buy();
    await Api.load();
    expect(await left(), 0);
    Rehearsal.orders.first['expires_at'] = '2000-01-01T00:00:00Z';
    expect(await left(), 6);
  });
  Future<void> start(WidgetTester tester, {double width = 390}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 820);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const RhineApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final f = find.text(label).first;
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('two seats through checkout, wallet and single-use check-in',
      (t) async {
    await start(t);
    await tap(t, '查看演出   →');
    await tap(t, '1');
    await tap(t, '2');
    expect(find.text('已选 2 张'), findsOneWidget);
    expect(find.text('¥320'), findsOneWidget);
    await tap(t, '确认购票');
    await tap(t, '使用体验会员');
    await tap(t, '确认订单');
    await tap(t, '生成体验票');
    await tap(t, '查看本单电子票');
    expect(Rehearsal.tickets.length, 2);
    await tap(t, '模拟入场');
    await tap(t, '模拟核销');
    expect(find.textContaining('已核销'), findsOneWidget);
    expect(Rehearsal.tickets.where((e) => e['status'] == 'valid').length, 1);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('phone-size home, filters, course reservation and cancellation',
      (t) async {
    await start(t, width: 350);
    await tap(t, '选座购票');
    await t.enterText(find.byType(TextField).first, '吉他');
    await t.pumpAndSettle();
    expect(find.byType(EventCard), findsOneWidget);
    await tap(t, '艺术课程');
    await tap(t, '古典吉他大师班');
    await tap(t, '使用体验会员');
    await tap(t, '提交预约');
    await tap(t, '知道了');
    await tap(t, '我的');
    await tap(t, '我的课程预约');
    await tap(t, '取消预约');
    await tap(t, '确认取消');
    expect(find.text('已取消'), findsOneWidget);
  });
}
