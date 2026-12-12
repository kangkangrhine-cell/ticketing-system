import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'api.dart';

const navy = Color(0xFF14263D);
const gold = Color(0xFFC6A46A);
const paper = Color(0xFFF7F5F1);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  runApp(const RhineApp());
}

class RhineApp extends StatelessWidget {
  const RhineApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '莱茵艺术厅',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, secondary: gold),
      appBarTheme: const AppBarTheme(backgroundColor: paper, foregroundColor: navy, elevation: 0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    ),
    home: const MainShell(),
  );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}
class _MainShellState extends State<MainShell> {
  int index = 0;
  int refreshKey = 0;
  void refresh() => setState(() => refreshKey++);
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: index, children: [
      HomePage(key: ValueKey('home-$refreshKey')),
      CoursesPage(key: ValueKey('courses-$refreshKey')),
      ProfilePage(key: ValueKey('profile-$refreshKey'), onChanged: refresh),
    ]),
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (v) => setState(() => index = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '首页'),
        NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: '课程'),
        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '我的'),
      ],
    ),
  );
}

class BrandHeader extends StatelessWidget {
  final String title, subtitle;
  const BrandHeader({super.key, required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(13)),
          child: const Icon(Icons.music_note, color: gold, size: 26)),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('莱茵艺术厅', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy)),
          Text('RHINE ARTS HALL', style: TextStyle(fontSize: 9, letterSpacing: 2, color: Colors.black54)),
        ])),
        IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none_rounded, color: navy)),
      ]),
      const SizedBox(height: 22),
      Text(title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: navy)),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: Colors.black54, fontSize: 13)),
    ]),
  );
}

class EmptyState extends StatelessWidget {
  final String title;
  final String detail;
  const EmptyState(this.title, this.detail, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(30),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.music_note_outlined, color: gold, size: 42),
      const SizedBox(height: 10),
      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 5),
      Text(detail, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, fontSize: 12)),
    ]),
  );
}

class LoadError extends StatelessWidget {
  final String message;
  final VoidCallback retry;
  const LoadError(this.message, this.retry, {super.key});
  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.cloud_off_outlined, size: 42, color: Colors.black38),
      const SizedBox(height: 12),
      Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: retry, child: const Text('重新加载')),
      const SizedBox(height: 8),
      Text('API：$apiBaseUrl', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: Colors.black38)),
    ]),
  ));
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async => mapList((await Api.get('/events'))['data']);
  void retry() => setState(() => future = _load());
  @override
  Widget build(BuildContext context) => SafeArea(child: FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return LoadError(snapshot.error.toString(), retry);
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final events = snapshot.data!;
      return RefreshIndicator(onRefresh: () async => retry(), child: ListView(padding: EdgeInsets.zero, children: [
        const BrandHeader(title: '让每一次相遇，都有音乐', subtitle: '精选演出 · 艺术现场 · 即刻购票'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Container(
          height: 158, padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [navy, Color(0xFF304B68)]), borderRadius: BorderRadius.circular(22)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('RHINE ARTS HALL', style: TextStyle(color: gold, letterSpacing: 2, fontSize: 11)),
            SizedBox(height: 10),
            Text('在现场，遇见音乐的温度', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('发现近期演出，预订属于你的座位', style: TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        )),
        const Padding(padding: EdgeInsets.fromLTRB(20, 25, 20, 12),
          child: Text('近期演出', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: navy))),
        if (events.isEmpty) const EmptyState('近期暂无开售演出', '新的演出上线后会在这里显示'),
        ...events.map((e) => EventCard(event: e)),
        const SizedBox(height: 20),
      ]));
    },
  ));
}

class EventCard extends StatelessWidget {
  final Map<String, dynamic> event;
  const EventCard({super.key, required this.event});
  @override
  Widget build(BuildContext context) {
    final poster = event['poster_url']?.toString() ?? '';
    return Card(
      margin: const EdgeInsets.fromLTRB(20, 7, 20, 7), elevation: 0, color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailPage(event: event))),
        child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
          Container(width: 94, height: 112, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: const LinearGradient(colors: [navy, Color(0xFF65768A)]),
            image: poster.isEmpty ? null : DecorationImage(image: NetworkImage(poster), fit: BoxFit.cover),
          ), child: poster.isEmpty ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.music_note, color: gold, size: 32), SizedBox(height: 5),
            Text('LIVE MUSIC', style: TextStyle(color: Colors.white70, fontSize: 8, letterSpacing: 1)),
          ]) : null),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event['category']?.toString() ?? '演出', style: const TextStyle(color: Color(0xFF9B7B48), fontSize: 11)),
            const SizedBox(height: 5),
            Text(event['title']?.toString() ?? '', maxLines: 2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy)),
            const SizedBox(height: 8),
            Text(formatDate(event['starts_at']), style: const TextStyle(color: Colors.black54, fontSize: 11)),
            const SizedBox(height: 8),
            Row(children: [
              Text('${money(event['base_price'])} 起', style: const TextStyle(color: Color(0xFFB45C48), fontWeight: FontWeight.bold)),
              const Spacer(), const Text('查看详情', style: TextStyle(color: navy, fontSize: 11)),
              const Icon(Icons.chevron_right, size: 16, color: navy),
            ]),
          ])),
        ])),
      ),
    );
  }
}

class EventDetailPage extends StatefulWidget {
  final Map<String, dynamic> event;
  const EventDetailPage({super.key, required this.event});
  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}
class _EventDetailPageState extends State<EventDetailPage> {
  late Future<List<Map<String, dynamic>>> sessionsFuture;
  @override
  void initState() {
    super.initState();
    sessionsFuture = _loadSessions();
  }
  Future<List<Map<String, dynamic>>> _loadSessions() async =>
      mapList((await Api.get('/events/${widget.event['id']}/sessions'))['data']);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('演出详情')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: sessionsFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) return LoadError(snapshot.error.toString(), () => setState(() => sessionsFuture = _loadSessions()));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final sessions = snapshot.data!;
        final poster = widget.event['poster_url']?.toString() ?? '';
        return ListView(padding: const EdgeInsets.all(20), children: [
          Container(height: 175, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(colors: [navy, Color(0xFF65768A)]),
            image: poster.isEmpty ? null : DecorationImage(image: NetworkImage(poster), fit: BoxFit.cover),
          ), child: poster.isEmpty ? const Center(child: Icon(Icons.graphic_eq, color: gold, size: 76)) : null),
          const SizedBox(height: 18),
          Text(widget.event['title']?.toString() ?? '', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 10),
          Text(widget.event['category']?.toString() ?? '演出'),
          const SizedBox(height: 6),
          Text(widget.event['venue']?.toString() ?? '莱茵艺术厅'),
          const SizedBox(height: 6),
          Text(widget.event['description']?.toString() ?? '', style: const TextStyle(height: 1.7, color: Colors.black54)),
          const SizedBox(height: 24),
          const Text('选择演出场次', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 10),
          if (sessions.isEmpty) const EmptyState('该演出暂未开放场次', '请稍后再来查看'),
          ...sessions.map((s) => Card(
            elevation: 0, color: Colors.white,
            child: ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFF0E9DD), child: Icon(Icons.event, color: navy)),
              title: Text(formatDate(s['starts_at']), style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
              subtitle: Text(s['title']?.toString().isNotEmpty == true ? s['title'].toString() : '莱茵艺术厅'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionPurchasePage(event: widget.event, session: s))),
            ),
          )),
        ]);
      },
    ),
  );
}

class SessionPurchasePage extends StatefulWidget {
  final Map<String, dynamic> event;
  final Map<String, dynamic> session;
  const SessionPurchasePage({super.key, required this.event, required this.session});
  @override
  State<SessionPurchasePage> createState() => _SessionPurchasePageState();
}
class _SessionPurchasePageState extends State<SessionPurchasePage> {
  late Future<Map<String, dynamic>> inventoryFuture;
  final Set<int> selectedSeats = {};
  int? selectedTier;
  int quantity = 1;
  bool busy = false;
  String mode = 'tiered';
  @override
  void initState() {
    super.initState();
    final t = widget.session['ticket_mode']?.toString() ?? 'both';
    mode = t == 'assigned_seat' ? 'assigned_seat' : 'tiered';
    inventoryFuture = Api.get('/sessions/${widget.session['id']}/seats');
  }
  Future<void> reload() => setState(() => inventoryFuture = Api.get('/sessions/${widget.session['id']}/seats'));
  Future<void> checkout(Map<String, dynamic> inventory) async {
    if (!Api.isLoggedIn) {
      final logged = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginPage()));
      if (logged != true || !mounted) return;
    }
    final contact = await showDialog<String>(context: context, builder: (ctx) {
      final name = TextEditingController();
      return AlertDialog(
        title: const Text('填写购票人姓名'),
        content: TextField(controller: name, decoration: const InputDecoration(labelText: '购票人姓名')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim()), child: const Text('继续')),
        ],
      );
    });
    if (contact == null || contact.isEmpty || !mounted) return;
    setState(() => busy = true);
    try {
      final body = <String, dynamic>{
        'sessionId': widget.session['id'],
        'purchaseMode': mode,
        'contactName': contact,
        'phone': (await Api.get('/me'))['data']['phone'],
      };
      if (mode == 'tiered') {
        body['tierId'] = selectedTier;
        body['quantity'] = quantity;
      } else {
        body['seatIds'] = selectedSeats.toList();
      }
      final result = await Api.post('/orders', body);
      if (!mounted) return;
      final order = Map<String, dynamic>.from(result['data'] as Map);
      Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(orderNo: order['order_no'].toString())));
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('选择门票')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: inventoryFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) return LoadError(snapshot.error.toString(), reload);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final data = snapshot.data!;
        final seats = mapList(data['seats']);
        final tiers = mapList(data['tiers']);
        final ticketMode = widget.session['ticket_mode']?.toString() ?? 'both';
        return ListView(padding: const EdgeInsets.all(20), children: [
          Text(widget.event['title']?.toString() ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 5),
          Text(formatDate(widget.session['starts_at']), style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 20),
          if (ticketMode == 'both') SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'tiered', label: Text('按票档购买')),
              ButtonSegment(value: 'assigned_seat', label: Text('座位图选座')),
            ],
            selected: {mode},
            onSelectionChanged: (v) => setState(() { mode = v.first; selectedSeats.clear(); selectedTier = null; }),
          ),
          const SizedBox(height: 14),
          if (mode == 'tiered') ...[
            const Text('选择票档', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
            if (tiers.isEmpty) const EmptyState('暂时没有可售票档', '请联系剧院工作人员'),
            ...tiers.map((t) {
              final available = int.tryParse(t['available_quantity'].toString()) ?? 0;
              final id = int.tryParse(t['id'].toString());
              return Card(
                elevation: 0, color: selectedTier == id ? const Color(0xFFFFF8EA) : Colors.white,
                child: ListTile(
                  onTap: available > 0 ? () => setState(() => selectedTier = id) : null,
                  leading: Icon(selectedTier == id ? Icons.radio_button_checked : Icons.radio_button_off, color: gold),
                  title: Text(t['name']?.toString() ?? '票档'),
                  subtitle: Text('${t['description'] ?? ''} · 剩余 $available 张'),
                  trailing: Text(money(t['price']), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFB45C48))),
                ),
              );
            }),
            if (selectedTier != null) Row(children: [
              const Text('购买数量'),
              const Spacer(),
              IconButton(onPressed: quantity > 1 ? () => setState(() => quantity--) : null, icon: const Icon(Icons.remove_circle_outline)),
              Text('$quantity'),
              IconButton(onPressed: quantity < 6 ? () => setState(() => quantity++) : null, icon: const Icon(Icons.add_circle_outline)),
            ]),
          ] else ...[
            const Text('选择座位（最多6个）', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
            const SizedBox(height: 12),
            Container(width: double.infinity, padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(8)),
              child: const Text('舞 台', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, letterSpacing: 8))),
            const SizedBox(height: 12),
            Wrap(spacing: 7, runSpacing: 7, children: seats.map((seat) {
              final id = int.tryParse(seat['id'].toString()) ?? -1;
              final available = seat['status'] == 'available';
              final chosen = selectedSeats.contains(id);
              return ChoiceChip(
                label: Text('${seat['row_label']}-${seat['seat_number']}'),
                selected: chosen,
                onSelected: !available ? null : (v) => setState(() {
                  if (v && selectedSeats.length < 6) selectedSeats.add(id);
                  if (!v) selectedSeats.remove(id);
                }),
                selectedColor: gold,
                backgroundColor: available ? Colors.white : const Color(0xFFE4E7EA),
                labelStyle: TextStyle(fontSize: 11, color: available ? navy : Colors.black38),
              );
            }).toList()),
            const SizedBox(height: 10),
            Text('已选 ${selectedSeats.length} 个座位 · 可售 ${seats.where((s) => s['status'] == 'available').length} 个',
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy || (mode == 'tiered' ? selectedTier == null : selectedSeats.isEmpty) ? null : () => checkout(data),
            child: Padding(padding: const EdgeInsets.all(14), child: Text(busy ? '正在创建订单…' : '确认订单')),
          ),
          const SizedBox(height: 10),
          const Text('订单创建后将锁定库存15分钟。在线支付功能需完成微信支付商户配置后开放。',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.black54)),
        ]);
      },
    ),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final phone = TextEditingController();
  final code = TextEditingController();
  String? debugCode;
  bool sending = false, logging = false;
  @override
  void dispose() { phone.dispose(); code.dispose(); super.dispose(); }
  Future<void> sendCode() async {
    setState(() => sending = true);
    try {
      final result = await Api.post('/auth/phone/send-code', {'phone': phone.text.trim()});
      setState(() => debugCode = result['debugCode']?.toString());
      if (mounted) _snack(context, debugCode == null ? '验证码已发送' : '开发环境验证码：$debugCode');
    } catch (e) { if (mounted) _snack(context, e.toString()); }
    finally { if (mounted) setState(() => sending = false); }
  }
  Future<void> login() async {
    setState(() => logging = true);
    try {
      final result = await Api.post('/auth/phone/login', {'phone': phone.text.trim(), 'code': code.text.trim()});
      await Api.saveToken(result['token'].toString());
      if (mounted) Navigator.pop(context, true);
    } catch (e) { if (mounted) _snack(context, e.toString()); }
    finally { if (mounted) setState(() => logging = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('手机号登录')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 30),
      const Icon(Icons.music_note, size: 58, color: gold),
      const SizedBox(height: 12),
      const Text('欢迎来到莱茵艺术厅', textAlign: TextAlign.center, style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8),
      const Text('登录后享受便捷购票与课程预约服务', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 32),
      TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_android), hintText: '请输入中国大陆手机号')),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: TextField(controller: code, keyboardType: TextInputType.number, decoration: const InputDecoration(prefixIcon: Icon(Icons.verified_user_outlined), hintText: '短信验证码'))),
        const SizedBox(width: 8),
        OutlinedButton(onPressed: sending ? null : sendCode, child: Text(sending ? '发送中' : '获取验证码')),
      ]),
      if (debugCode != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('开发测试验证码：$debugCode', style: const TextStyle(color: Color(0xFF9B7B48), fontSize: 12))),
      const SizedBox(height: 18),
      FilledButton(onPressed: logging ? null : login, child: Padding(padding: const EdgeInsets.all(13), child: Text(logging ? '登录中…' : '手机号登录'))),
      const SizedBox(height: 18),
      const Text('微信登录将在配置微信开放平台后启用。登录即表示您已阅读并同意用户协议与隐私政策。',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.black45)),
    ]),
  );
}

class OrderPage extends StatefulWidget {
  final String orderNo;
  const OrderPage({super.key, required this.orderNo});
  @override
  State<OrderPage> createState() => _OrderPageState();
}
class _OrderPageState extends State<OrderPage> {
  late Future<Map<String, dynamic>> future;
  bool busy = false;
  @override
  void initState() { super.initState(); future = Api.get('/orders/${widget.orderNo}'); }
  void reload() => setState(() => future = Api.get('/orders/${widget.orderNo}'));
  Future<void> cancel() async {
    setState(() => busy = true);
    try { await Api.post('/orders/${widget.orderNo}/cancel'); reload(); }
    catch (e) { if (mounted) _snack(context, e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> devPay() async {
    setState(() => busy = true);
    try {
      await Api.post('/orders/${widget.orderNo}/pay/dev');
      reload();
      if (mounted) _snack(context, '开发环境模拟支付完成，不会产生真实扣款');
    } catch (e) { if (mounted) _snack(context, e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('订单详情')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) return LoadError(snapshot.error.toString(), reload);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final order = Map<String, dynamic>.from(snapshot.data!['order'] as Map);
        final items = mapList(snapshot.data!['items']);
        final tickets = mapList(snapshot.data!['tickets']);
        final status = order['status']?.toString() ?? '';
        return ListView(padding: const EdgeInsets.all(20), children: [
          Card(elevation: 0, color: Colors.white, child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('订单号：${order['order_no']}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 10),
            Text(statusLabel(status), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: navy)),
            const SizedBox(height: 6),
            Text('订单金额：${money(order['total_amount'])}', style: const TextStyle(fontSize: 16, color: Color(0xFFB45C48))),
            if (order['expires_at'] != null) Text('支付截止：${formatDate(order['expires_at'])}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ]))),
          const SizedBox(height: 12),
          const Text('订单项目', style: TextStyle(fontWeight: FontWeight.bold, color: navy, fontSize: 17)),
          ...items.map((i) => ListTile(contentPadding: EdgeInsets.zero, title: Text(i['item_name']?.toString() ?? ''),
            subtitle: Text('数量：${i['quantity']}'), trailing: Text(money(i['unit_price'])))),
          if (tickets.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('电子票已生成', style: TextStyle(fontWeight: FontWeight.bold, color: navy, fontSize: 17)),
            ...tickets.map((t) => ListTile(leading: const Icon(Icons.confirmation_number, color: gold),
              title: Text(t['ticket_no']?.toString() ?? ''), subtitle: Text(statusLabel(t['status']?.toString() ?? '')))),
          ],
          if (status == 'pending') ...[
            const SizedBox(height: 16),
            if (kDebugMode) OutlinedButton.icon(
              onPressed: busy ? null : devPay,
              icon: const Icon(Icons.science_outlined),
              label: const Text('开发测试：模拟支付（不扣款）'),
            ),
            OutlinedButton(onPressed: busy ? null : cancel, child: Text(busy ? '处理中…' : '取消订单')),
            const Text('正式在线支付尚未配置。开发测试模拟支付仅供联调，不能用于真实购票。',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.black54)),
          ],
          const SizedBox(height: 16),
          if (tickets.isNotEmpty) FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TicketPage())),
            child: const Text('查看我的电子票')),
        ]);
      },
    ),
  );
}

class CoursesPage extends StatefulWidget {
  const CoursesPage({super.key});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}
class _CoursesPageState extends State<CoursesPage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async => mapList((await Api.get('/courses'))['data']);
  void retry() => setState(() => future = _load());
  @override
  Widget build(BuildContext context) => SafeArea(child: FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return LoadError(snapshot.error.toString(), retry);
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final courses = snapshot.data!;
      return RefreshIndicator(onRefresh: () async => retry(), child: ListView(padding: EdgeInsets.zero, children: [
        const BrandHeader(title: '艺术课程', subtitle: '在专业指导中，探索音乐的更多可能'),
        if (courses.isEmpty) const EmptyState('暂时没有开放预约的课程', '课程开放后会在这里显示'),
        ...courses.map((c) => Card(
          margin: const EdgeInsets.fromLTRB(20, 7, 20, 7), elevation: 0, color: Colors.white,
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: Container(width: 52, height: 52, decoration: BoxDecoration(color: const Color(0xFFF0E9DD), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.music_note, color: navy, size: 27)),
            title: Text(c['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
            subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text('${c['description'] ?? ''}\n${c['price_label'] ?? '咨询报价'}')),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CourseBookingPage(course: c))),
          ),
        )),
      ]));
    },
  ));
}

class CourseBookingPage extends StatefulWidget {
  final Map<String, dynamic> course;
  const CourseBookingPage({super.key, required this.course});
  @override
  State<CourseBookingPage> createState() => _CourseBookingPageState();
}
class _CourseBookingPageState extends State<CourseBookingPage> {
  final name = TextEditingController(), phone = TextEditingController(), note = TextEditingController();
  bool busy = false;
  @override
  void dispose() { name.dispose(); phone.dispose(); note.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) { _snack(context, '请填写学员姓名和联系电话'); return; }
    setState(() => busy = true);
    try {
      await Api.post('/courses/${widget.course['id']}/bookings', {
        'contactName': name.text.trim(), 'phone': phone.text.trim(), 'note': note.text.trim(),
      });
      if (!mounted) return;
      await showDialog(context: context, builder: (_) => const AlertDialog(
        title: Text('预约已提交'), content: Text('莱茵艺术厅已收到您的课程预约信息，工作人员将与您联系确认。'),
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) { if (mounted) _snack(context, e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('课程预约')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.course['title']?.toString() ?? '', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8),
      Text(widget.course['description']?.toString() ?? '', style: const TextStyle(color: Colors.black54, height: 1.6)),
      const SizedBox(height: 6),
      Text(widget.course['price_label']?.toString() ?? '咨询报价', style: const TextStyle(color: Color(0xFF9B7B48))),
      const SizedBox(height: 22),
      TextField(controller: name, decoration: const InputDecoration(labelText: '学员姓名')),
      const SizedBox(height: 12),
      TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '联系电话')),
      const SizedBox(height: 12),
      TextField(controller: note, maxLines: 3, decoration: const InputDecoration(labelText: '备注（选填）')),
      const SizedBox(height: 22),
      FilledButton(onPressed: busy ? null : submit, child: Padding(padding: const EdgeInsets.all(14), child: Text(busy ? '提交中…' : '提交预约'))),
    ]),
  );
}

class ProfilePage extends StatelessWidget {
  final VoidCallback onChanged;
  const ProfilePage({super.key, required this.onChanged});
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    const BrandHeader(title: '我的', subtitle: '管理您的演出订单、电子票与课程预约'),
    Container(margin: const EdgeInsets.symmetric(horizontal: 20), padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        const CircleAvatar(radius: 27, backgroundColor: Color(0xFF40546C), child: Icon(Icons.person, color: Colors.white, size: 30)),
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(Api.isLoggedIn ? '已登录莱茵艺术厅' : '欢迎来到莱茵艺术厅', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text(Api.isLoggedIn ? '手机号账号已连接' : '登录后查看订单、电子票与预约', style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ])),
        FilledButton.tonal(onPressed: () async {
          if (Api.isLoggedIn) { await Api.logout(); onChanged(); }
          else {
            final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginPage()));
            if (ok == true) onChanged();
          }
        }, child: Text(Api.isLoggedIn ? '退出' : '登录')),
      ])),
    const SizedBox(height: 18),
    _menu(context, Icons.confirmation_number_outlined, '我的演出订单', '查看购票记录', () => _open(context, const OrdersPage())),
    _menu(context, Icons.qr_code_2, '我的电子票', '入场时出示电子票', () => _open(context, const TicketPage())),
    _menu(context, Icons.school_outlined, '我的课程预约', '查看预约进度', () => _open(context, const CourseBookingsPage())),
    _menu(context, Icons.support_agent, '联系客服', '咨询演出与课程', () => showDialog(context: context, builder: (_) => const AlertDialog(title: Text('联系莱茵艺术厅'), content: Text('客服联系方式将在正式上线前配置。')))),
    _menu(context, Icons.settings_outlined, '设置与隐私', '账号及隐私管理', () => _open(context, const SettingsPage())),
  ]));
  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }
  Widget _menu(BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
    margin: const EdgeInsets.fromLTRB(20, 6, 20, 6), elevation: 0, color: Colors.white,
    child: ListTile(onTap: onTap, leading: Icon(icon, color: gold), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)), trailing: const Icon(Icons.chevron_right)),
  );
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}
class _OrdersPageState extends State<OrdersPage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async => mapList((await Api.get('/me/orders'))['data']);
  void retry() => setState(() => future = _load());
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('我的演出订单')),
    body: !Api.isLoggedIn ? const EmptyState('请先登录', '登录后即可查看您的演出订单') : FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) return LoadError(snapshot.error.toString(), retry);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final orders = snapshot.data!;
        if (orders.isEmpty) return const EmptyState('暂无演出订单', '选一场喜欢的演出，开启音乐现场');
        return RefreshIndicator(onRefresh: () async => retry(), child: ListView(children: orders.map((o) => Card(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8), elevation: 0, color: Colors.white,
          child: ListTile(
            title: Text(o['event_title']?.toString() ?? '演出订单', style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
            subtitle: Text('${formatDate(o['starts_at'])}\n订单号：${o['order_no']}\n${statusLabel(o['status']?.toString() ?? '')}'),
            isThreeLine: true,
            trailing: Text(money(o['total_amount']), style: const TextStyle(color: Color(0xFFB45C48), fontWeight: FontWeight.bold)),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(orderNo: o['order_no'].toString()))),
          ),
        )).toList()));
      },
    ),
  );
}

class TicketPage extends StatefulWidget {
  const TicketPage({super.key});
  @override
  State<TicketPage> createState() => _TicketPageState();
}
class _TicketPageState extends State<TicketPage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async => mapList((await Api.get('/me/tickets'))['data']);
  void retry() => setState(() => future = _load());
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('我的电子票')),
    body: !Api.isLoggedIn ? const EmptyState('请先登录', '登录后即可查看电子票') : FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) return LoadError(snapshot.error.toString(), retry);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final tickets = snapshot.data!;
        if (tickets.isEmpty) return const EmptyState('暂无电子票', '完成支付后，电子票会显示在这里');
        return RefreshIndicator(onRefresh: () async => retry(), child: ListView(padding: const EdgeInsets.all(16), children: tickets.map((t) {
          final token = t['qr_token']?.toString() ?? '';
          return Card(elevation: 0, color: Colors.white, margin: const EdgeInsets.only(bottom: 14),
            child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
              const Row(children: [Icon(Icons.music_note, color: gold), SizedBox(width: 8), Text('莱茵艺术厅 · 电子票', style: TextStyle(fontWeight: FontWeight.bold, color: navy))]),
              const Divider(height: 28),
              Text(t['event_title']?.toString() ?? '演出', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
              const SizedBox(height: 5),
              Text(formatDate(t['starts_at'])),
              const SizedBox(height: 5),
              Text('座位/票档：${t['item_name'] ?? ''}'),
              const SizedBox(height: 12),
              if (token.isNotEmpty) QrImageView(data: token, size: 190, backgroundColor: Colors.white)
              else const Icon(Icons.qr_code_2, size: 150, color: Colors.black26),
              Text(t['ticket_no']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
              const SizedBox(height: 5),
              Text(statusLabel(t['status']?.toString() ?? ''), style: TextStyle(color: t['status'] == 'valid' ? Colors.green : Colors.black54)),
              const SizedBox(height: 5),
              const Text('请在入场时出示此二维码；每张票仅可核销一次。', style: TextStyle(fontSize: 11, color: Colors.black54)),
            ])),
          );
        }).toList()));
      },
    ),
  );
}

class CourseBookingsPage extends StatefulWidget {
  const CourseBookingsPage({super.key});
  @override
  State<CourseBookingsPage> createState() => _CourseBookingsPageState();
}
class _CourseBookingsPageState extends State<CourseBookingsPage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = _load(); }
  Future<List<Map<String, dynamic>>> _load() async => mapList((await Api.get('/me/course-bookings'))['data']);
  void retry() => setState(() => future = _load());
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('我的课程预约')),
    body: !Api.isLoggedIn ? const EmptyState('请先登录', '登录后可按手机号查看课程预约记录') : FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) return LoadError(snapshot.error.toString(), retry);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) return const EmptyState('暂无课程预约', '欢迎浏览艺术课程并提交预约');
        return ListView(children: snapshot.data!.map((b) => Card(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8), elevation: 0, color: Colors.white,
          child: ListTile(
            title: Text(b['course_title']?.toString() ?? '课程预约', style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
            subtitle: Text('提交时间：${formatDate(b['created_at'])}\n联系电话：${b['phone'] ?? ''}'),
            isThreeLine: true,
            trailing: Text(statusLabel(b['status']?.toString() ?? ''), style: const TextStyle(color: Color(0xFF9B7B48))),
          ),
        )).toList());
      },
    ),
  );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('设置与隐私')),
    body: ListView(children: const [
      ListTile(leading: Icon(Icons.privacy_tip_outlined), title: Text('隐私政策'), subtitle: Text('正式上线前补充完整隐私政策内容')),
      ListTile(leading: Icon(Icons.description_outlined), title: Text('用户协议'), subtitle: Text('正式上线前补充购票与退改规则')),
      ListTile(leading: Icon(Icons.info_outline), title: Text('关于莱茵艺术厅'), subtitle: Text('官方演出与艺术课程服务')),
    ]),
  );
}

String statusLabel(String status) {
  switch (status) {
    case 'pending': return '待支付';
    case 'paid': return '已支付';
    case 'cancelled': return '已取消';
    case 'expired': return '已过期';
    case 'refunded': return '已退款';
    case 'valid': return '有效';
    case 'used': return '已核销';
    case 'contacted': return '已联系';
    case 'refunded': return '已退款';
    default: return status;
  }
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
