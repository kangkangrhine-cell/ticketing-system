import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

typedef RowData = Map<String, dynamic>;

// Separate local data, never sent to a payment service or the venue.
class Rehearsal {
  static const key = 'rhine_preview_v1',
      phone = '13800000000',
      session = 'local-only';
  static late SharedPreferences prefs;
  static late RowData store;
  static List get orders => store['orders'];
  static List get tickets => store['tickets'];
  static List get bookings => store['bookings'];
  static void open(SharedPreferences p) {
    prefs = p;
    try {
      store = jsonDecode(p.getString(key) ?? '') as RowData;
    } catch (_) {
      store = {
        'orders': [],
        'tickets': [],
        'bookings': [],
        'name': '莱茵体验会员',
        'anchor': DateTime.now().toUtc().toIso8601String()
      };
    }
  }

  static Future<void> reset() async {
    await prefs.remove(key);
    open(prefs);
  }

  static List<RowData> events() {
    final a = DateTime.parse(store['anchor']).add(const Duration(hours: 8));
    RowData concert(int id, String title, String category, int price, int days,
            String mode, String description) =>
        {
          'id': id,
          'title': title,
          'category': category,
          'base_price': price,
          'venue': '无锡 · 莱茵艺术厅',
          'ticket_mode': mode,
          'status': 'on_sale',
          'starts_at': DateTime.utc(a.year, a.month, a.day + days, 11, 30)
              .toIso8601String(),
          'description': description
        };
    return [
      concert(1, '星河金韵 · 交响音乐会', '交响乐', 80, 12, 'both',
          '弦乐铺开夜幕，木管与铜管次第加入。从轻盈的圆舞曲到灿烂的交响终章，听见乐团中不同声部的对话。'),
      concert(2, '千禧音浪 · 你是主角', '融合音乐', 120, 18, 'assigned_seat',
          '无锡莱茵乐团将管乐、电声与民乐放在同一个舞台。记忆里的千禧旋律，等你唱出下一句。'),
      concert(3, '六弦之旅 · 古典吉他之夜', '独奏会', 60, 25, 'tiered',
          '跟随六根琴弦，从西班牙的舞步到南美的节奏，感受古典吉他细腻的音色变化。'),
      concert(4, '以琴为语，以乐暖心', '师生音乐会', 0, 32, 'tiered',
          '一场由学生和老师共同完成的钢琴音乐会。乐曲间的掌声，送给每一位第一次走上舞台的小演奏家。')
    ];
  }

  static const courses = [
    {
      'id': 1,
      'title': '古典吉他大师班',
      'category': '大师班',
      'price_label': '一对一指导 · 45 分钟',
      'description': '带一首正在练习的曲子，和老师一起处理音色、分句和舞台表达。可在备注里写下曲名和学习年限。'
    },
    {
      'id': 2,
      'title': '儿童钢琴启蒙',
      'category': '钢琴',
      'price_label': '体验课 · 30 分钟',
      'description': '从听辨高低音、节拍游戏到第一次双手合奏，适合初次接触钢琴的孩子。'
    },
    {
      'id': 3,
      'title': '节奏实验室 · 架子鼓',
      'category': '打击乐',
      'price_label': '小组课 · 45 分钟',
      'description': '用底鼓、军鼓和踩镲建立稳定的节拍，跟着伴奏完成一次小型合奏。'
    }
  ];
  static Iterable items(int eid) => orders
      .where((o) =>
          o['event_id'] == eid &&
          ['pending_payment', 'paid'].contains(o['status']))
      .expand((o) => o['items'] as List);
  static List<RowData> tiers(int eid) {
    final base = events()[eid - 1]['base_price'] as int;
    return List.generate(eid == 4 ? 1 : 2, (i) {
      final id = eid * 10 + i;
      final count = items(eid)
          .where((it) => it['ticket_type_id'] == id)
          .fold<int>(0, (a, it) => a + (it['quantity'] as int));
      return {
        'id': id,
        'name': eid == 4
            ? '观摩席'
            : i == 0
                ? '楼座 · 自由入座'
                : '池座 · 自由入座',
        'price': base + 60 * i,
        'available': (i == 0 ? 6 : 20) - count
      };
    });
  }

  static List<RowData> seats(int eid) {
    final used = {for (final it in items(eid)) it['seat_id']: true};
    return List.generate(60, (i) {
      final id = eid * 1000 + i, row = 1 + i ~/ 10, seat = 1 + i % 10;
      final zone = row < 4 ? 'A 区' : 'B 区';
      return {
        'id': id,
        'seat_code': '$zone · $row排$seat座',
        'section_name': zone,
        'row_label': '$row排',
        'seat_label': '$seat',
        'price': (row < 4 ? 160 : 100) + (eid == 2 ? 20 : 0),
        'status': used[id] == true ||
                [2, 3, 16, 19, 20, 28, 29, 33, 48, 52].contains(i)
            ? 'sold'
            : 'available'
      };
    });
  }

  static Future<RowData> request(String path, [RowData? body]) async {
    final now = DateTime.now().toUtc(), b = body ?? {};
    final stamp = now.toIso8601String(),
        id = now.microsecondsSinceEpoch.toString();
    var dirty = body != null;
    for (final o in orders) {
      if (o['status'] == 'pending_payment' &&
          !DateTime.parse(o['expires_at']).isAfter(now)) {
        o['status'] = 'expired';
        dirty = true;
      }
    }
    dynamic data;
    final p = path.split('/');
    if (path == '/api/events') {
      data = events();
    } else if (path == '/api/courses') {
      data = courses;
    } else if (path == '/api/me') {
      if (body != null) store['name'] = b['displayName'];
      data = {'display_name': store['name'], 'phone': phone};
    } else if (path.startsWith('/api/ticketing/events/')) {
      final eid = int.parse(p[4]);
      data = p.last == 'seats' ? seats(eid) : tiers(eid);
    } else if (path == '/api/course-bookings') {
      data = bookings;
    } else if (path.startsWith('/api/courses/') && p.last == 'bookings') {
      final course = courses.firstWhere((c) => c['id'].toString() == p[3]);
      if (bookings.any((e) =>
          e['course_id'] == course['id'] &&
          e['status'] == 'pending' &&
          e['contact_name'] == b['contactName']))
        throw Exception('已预约该课程，可在「我的课程预约」中查看');
      data = {
        'id': id,
        'course_id': course['id'],
        'course_title': course['title'],
        'contact_name': b['contactName'],
        'phone': b['phone'],
        'note': b['note'],
        'created_at': stamp,
        'status': 'pending'
      };
      bookings.insert(0, data);
    } else if (path.startsWith('/api/course-bookings/') && p.last == 'cancel') {
      data = bookings.firstWhere((e) => e['id'] == p[3]);
      data['status'] = 'cancelled';
    } else if (path == '/api/ticketing/orders' && body == null) {
      data = orders;
    } else if (path == '/api/ticketing/orders') {
      final eid = int.parse(b['eventId'].toString()), q = b['quantity'] as int;
      final event = events().firstWhere((e) => e['id'] == eid);
      final lines = <RowData>[];
      if (q < 1 || q > 8) throw Exception('每单限购 1 至 8 张');
      if (b['seatIds'] != null) {
        final chosen = seats(eid).where((s) =>
            b['seatIds'].contains(s['id']) && s['status'] == 'available');
        if (chosen.length != q) throw Exception('座位已被占用，请刷新');
        for (final s in chosen) {
          lines.add({
            'seat_id': s['id'],
            'item_name': s['seat_code'],
            'quantity': 1,
            'unit_price': s['price']
          });
        }
      } else {
        final tier = tiers(eid).firstWhere((t) => t['id'] == b['ticketTypeId']);
        if (tier['available'] < q) throw Exception('余票不足，请刷新');
        lines.add({
          'ticket_type_id': tier['id'],
          'item_name': tier['name'],
          'quantity': q,
          'unit_price': tier['price']
        });
      }
      final total = lines.fold<int>(
          0, (sum, it) => sum + ((it['unit_price'] * it['quantity']) as int));
      data = {
        'id': id,
        'event_id': eid,
        'order_no': 'DEMO-$id',
        'items': lines,
        'event_title': event['title'],
        'starts_at': event['starts_at'],
        'venue': event['venue'],
        'status': 'pending_payment',
        'created_at': stamp,
        'expires_at': now.add(const Duration(minutes: 15)).toIso8601String(),
        'total_amount': total.toStringAsFixed(2)
      };
      orders.insert(0, data);
    } else if (path.startsWith('/api/ticketing/orders/')) {
      data = orders.firstWhere((o) => o['id'] == p[4]);
      if (body != null) {
        if (data['status'] != 'pending_payment') throw Exception('订单状态已变更，请刷新');
        if (p.last == 'cancel') {
          data['status'] = 'cancelled';
        } else if (p.last == 'rehearse') {
          data['status'] = 'paid';
          int index = 0;
          for (final it in data['items']) {
            for (int n = 0; n < it['quantity']; n++) {
              index++;
              tickets.insert(0, {
                'ticket_code': 'DEMO-ONLY-$id-$index',
                'order_no': data['order_no'],
                'event_title': data['event_title'],
                'item_name': it['item_name'],
                'status': 'valid',
                'starts_at': data['starts_at'],
                'venue': data['venue']
              });
            }
          }
        } else {
          throw Exception('体验模式不发起支付');
        }
      }
    } else if (path == '/api/ticketing/tickets') {
      data = tickets;
    } else if (path == '/local/use') {
      data = tickets.firstWhere((t) => t['ticket_code'] == b['code']);
      if (data['status'] != 'valid') throw Exception('此体验票已使用');
      data['status'] = 'used';
      data['used_at'] = stamp;
    } else {
      throw Exception('该功能需要连接剧院服务器');
    }
    if (dirty) await prefs.setString(key, jsonEncode(store));
    return {'data': data};
  }
}
