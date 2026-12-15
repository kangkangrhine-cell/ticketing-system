import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
  test('pairing only accepts local addresses on the rehearsal port', () {
    expect(Api.pairingAddress(' 192.168.1.31 '), 'http://192.168.1.31:4180');
    expect(Api.pairingAddress('10.0.2.2:4180'), 'http://10.0.2.2:4180');
    expect(Api.pairingAddress('http://172.18.0.1:4180/'),
        'http://172.18.0.1:4180');
    for (final invalid in [
      '',
      '192.168.4.300',
      'https://example.com:4180',
      '10.0.0.1:4000',
      '10.0.0.1:4180/orders',
      '172.32.0.1',
      '8.8.8.8'
    ]) {
      expect(() => Api.pairingAddress(invalid), throwsException);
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

  testWidgets('small screen pairing keeps current session on input errors',
      (t) async {
    await Api.saveCustomerSession(Rehearsal.session, Rehearsal.phone);
    await start(t, width: 350);
    await tap(t, '我的');
    await tap(t, '连接电脑');
    expect(find.text('粘贴电脑配对信息'), findsOneWidget);
    await tap(t, '配对并登录');
    expect(find.textContaining('请输入电脑网页显示的地址'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '192.168.1.10');
    await t.enterText(find.byType(TextField).last, '123');
    await tap(t, '配对并登录');
    expect(find.textContaining('请输入网页生成的 8 位配对码'), findsOneWidget);
    expect(Api.customerToken, Rehearsal.session);
    expect(Api.demo, isTrue);
  });
  testWidgets('desktop pairing, ticket issue and automatic wallet update',
      (t) async {
    FlutterSecureStorage.setMockInitialValues({});
    final requests = <String>[];
    Future<http.Response> handle(http.Request request) async {
      final path = request.url.path;
      requests.add(path);
      expect(request.url.origin, 'http://192.168.1.21:4180');
      http.Response reply(Object value) =>
          http.Response.bytes(utf8.encode(jsonEncode(value)), 200);
      if (path == '/api/health') {
        return reply({
          'service': 'rhine-arts-hall-api',
          'mode': 'practice',
          'database': 'connected'
        });
      }
      if (path == '/api/auth/pair') {
        expect(jsonDecode(request.body)['code'], '00123456');
        return reply({
          'mode': 'practice',
          'user': {'phone': '13800000001'},
          'token': 'test-session'
        });
      }
      if (path.startsWith('/api/ticketing/orders') ||
          path == '/api/ticketing/tickets') {
        expect(request.headers['Authorization'], 'Bearer test-session');
      }
      // Reuse local fixtures only as the HTTP response source in this test.
      return reply(await Rehearsal.request(
          path.replaceAll('/practice-issue', '/rehearse'),
          request.method == 'GET' ? null : jsonDecode(request.body)));
    }

    await http.runWithClient(() async {
      await start(t);
      await tap(t, '我的');
      await tap(t, '连接电脑');
      await t.enterText(find.byType(TextField).first, '192.168.1.21');
      await t.enterText(find.byType(TextField).last, '00123456');
      await tap(t, '配对并登录');
      expect(Api.practice, isTrue);
      await tap(t, '查看演出   →');
      await tap(t, '1');
      await tap(t, '确认购票');
      await tap(t, '确认订单');
      expect(find.text('生成付款码'), findsNothing);
      await tap(t, '生成联调票');
      await tap(t, '查看本单电子票');
      expect(find.text('复制联调票码'), findsOneWidget);
      expect(find.text('模拟入场'), findsNothing);
      expect(requests.any((p) => p.endsWith('/practice-issue')), isTrue);
      expect(requests.any((p) => p.endsWith('/payments')), isFalse);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      Rehearsal.tickets.first['status'] = 'used';
      Rehearsal.tickets.first['used_at'] = '2026-12-14T11:30:00.000Z';
      final count = requests.length;
      await t.pump(const Duration(seconds: 6));
      expect(requests.length, count);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(find.textContaining('已核销'), findsOneWidget);
      expect(find.text('复制联调票码'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    }, () => MockClient(handle));
  });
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
