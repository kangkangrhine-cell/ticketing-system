import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const RhineApp());

const navy = Color(0xFF14263D);
const gold = Color(0xFFC6A46A);
const paper = Color(0xFFF7F5F1);
const defaultApi = 'http://192.168.31.20:4000';

class Api {
  static String baseUrl = defaultApi;
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    baseUrl = _clean(p.getString('api_base_url') ?? defaultApi);
  }
  static String _clean(String value) {
    var v = value.trim().replaceFirst(RegExp(r'/+$'), '');
    v = v.replaceFirst(RegExp(r'/api$', caseSensitive: false), '');
    return v;
  }
  static Future<void> saveBaseUrl(String value) async {
    baseUrl = _clean(value);
    final p = await SharedPreferences.getInstance();
    await p.setString('api_base_url', baseUrl);
  }
  static Uri _uri(String path) => Uri.parse(baseUrl + (path.startsWith('/') ? path : '/' + path));
  static dynamic _decode(http.Response r) {
    dynamic data;
    try { data = jsonDecode(utf8.decode(r.bodyBytes)); } catch (_) { data = <String, dynamic>{}; }
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final msg = data is Map ? (data['error'] ?? data['message']) : null;
      throw Exception(msg?.toString() ?? ('HTTP ' + r.statusCode.toString()));
    }
    return data;
  }
  static Future<dynamic> get(String path) async {
    try {
      final r = await http.get(_uri(path), headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 15));
      return _decode(r);
    } catch (e) {
      throw Exception('连接 ' + _uri(path).toString() + ' 失败：' + e.toString());
    }
  }
  static Future<dynamic> post(String path, Map<String, dynamic> body) async {
    try {
      final r = await http.post(_uri(path), headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode(body)).timeout(const Duration(seconds: 15));
      return _decode(r);
    } catch (e) {
      throw Exception('提交失败：' + e.toString());
    }
  }
  static Future<bool> health() async {
    final d = await get('/api/health');
    return d is Map && d['ok'] == true && d['database'] == 'connected';
  }
  static List<Map<String, dynamic>> rows(dynamic response) {
    if (response is Map && response['data'] is List) {
      return (response['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }
}

class RhineApp extends StatelessWidget {
  const RhineApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '莱茵艺术厅', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, secondary: gold)),
    home: const StartupPage(),
  );
}
class StartupPage extends StatefulWidget {
  const StartupPage({super.key});
  @override
  State<StartupPage> createState() => _StartupPageState();
}
class _StartupPageState extends State<StartupPage> {
  @override
  void initState() { super.initState(); Api.load().then((_) { if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainShell())); }); }
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}
class _MainShellState extends State<MainShell> {
  int index = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: index, children: const [HomePage(), CoursesPage(), ProfilePage()]),
    bottomNavigationBar: NavigationBar(selectedIndex: index,
      onDestinationSelected: (v) => setState(() => index = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '首页'),
        NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: '课程'),
        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '我的'),
      ]),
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
String textOf(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();
String dateOf(dynamic v) {
  if (v == null) return '时间待定';
  try {
    final d = DateTime.parse(v.toString()).toLocal();
    return d.year.toString() + '年' + d.month.toString().padLeft(2, '0') + '月' + d.day.toString().padLeft(2, '0') + '日';
  } catch (_) { return v.toString(); }
}
class ShowEvent {
  final Map<String, dynamic> data;
  const ShowEvent(this.data);
  String get id => textOf(data['id']);
  String get title => textOf(data['title'], '未命名演出');
  String get category => textOf(data['category'], '音乐会');
  String get description => textOf(data['description'], '演出详情敬请期待。');
  String get venue => textOf(data['venue'], '莱茵艺术厅');
  String get date => dateOf(data['starts_at'] ?? data['startsAt']);
  String get price => '¥' + textOf(data['base_price'], '待定') + ' 起';
}
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = load(); }
  Future<List<Map<String, dynamic>>> load() async => Api.rows(await Api.get('/api/events'));
  Future<void> refresh() async { setState(() { future = load(); }); await future; }
  @override
  Widget build(BuildContext context) => SafeArea(child: RefreshIndicator(onRefresh: refresh,
    child: ListView(padding: EdgeInsets.zero, children: [
      const BrandHeader(title: '让每一次相遇，都有音乐', subtitle: '精选演出 · 艺术现场 · 即刻购票'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Container(height: 150, padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [navy, Color(0xFF304B68)]), borderRadius: BorderRadius.circular(22)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('RHINE ARTS HALL', style: TextStyle(color: gold, letterSpacing: 2, fontSize: 11)),
          SizedBox(height: 10), Text('在现场，遇见音乐的温度', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
          SizedBox(height: 8), Text('演出信息来自莱茵艺术厅后台', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ]))),
      const Padding(padding: EdgeInsets.fromLTRB(20, 25, 20, 12), child: Text('近期演出', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: navy))),
      FutureBuilder<List<Map<String, dynamic>>>(future: future, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
        if (snap.hasError) return ErrorPanel(message: snap.error.toString(), retry: refresh);
        final list = snap.data ?? [];
        if (list.isEmpty) return const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('暂无正在售票的演出', style: TextStyle(color: Colors.black54))));
        return Column(children: list.map((e) => EventCard(event: ShowEvent(e))).toList());
      }),
      const SizedBox(height: 20),
    ])));
}
class ErrorPanel extends StatelessWidget {
  final String message;
  final VoidCallback retry;
  const ErrorPanel({super.key, required this.message, required this.retry});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(22), child: Column(children: [
    const Icon(Icons.cloud_off_outlined, size: 38, color: Colors.grey),
    const SizedBox(height: 10), const Text('暂时无法获取服务器数据', style: TextStyle(fontWeight: FontWeight.bold)),
    const SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, fontSize: 11)),
    const SizedBox(height: 12), OutlinedButton(onPressed: retry, child: const Text('重新加载')),
  ]));
}
class EventCard extends StatelessWidget {
  final ShowEvent event;
  const EventCard({super.key, required this.event});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(20, 7, 20, 7), elevation: 0, color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    child: InkWell(borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailPage(event: event))),
      child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Container(width: 88, height: 105, decoration: BoxDecoration(borderRadius: BorderRadius.circular(13),
          gradient: const LinearGradient(colors: [navy, Color(0xFF65768A)])),
          child: const Center(child: Icon(Icons.music_note, color: gold, size: 38))),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(event.category, style: const TextStyle(color: Color(0xFF9B7B48), fontSize: 11)),
          const SizedBox(height: 5), Text(event.title, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy)),
          const SizedBox(height: 8), Text(event.date, style: const TextStyle(color: Colors.black54, fontSize: 11)),
          const SizedBox(height: 8),
          Row(children: [Text(event.price, style: const TextStyle(color: Color(0xFFB45C48), fontWeight: FontWeight.bold)),
            const Spacer(), const Text('查看详情', style: TextStyle(color: navy, fontSize: 11)), const Icon(Icons.chevron_right, size: 16, color: navy)])
        ]))
      ])),
    ),
  );
}
class EventDetailPage extends StatelessWidget {
  final ShowEvent event;
  const EventDetailPage({super.key, required this.event});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('演出详情')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(height: 175, decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [navy, Color(0xFF65768A)])), child: const Center(child: Icon(Icons.graphic_eq, color: gold, size: 76))),
      const SizedBox(height: 18), Text(event.title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 12), Text(event.date), const SizedBox(height: 6), Text(event.venue),
      const SizedBox(height: 6), Text('票价 ' + event.price),
      const SizedBox(height: 18), const Text('演出介绍', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), Text(event.description, style: const TextStyle(height: 1.7, color: Colors.black54)),
      const SizedBox(height: 20), const Text('购票功能正在接入正式订单和支付服务。', style: TextStyle(color: Colors.black54)),
    ]));
}
class CoursesPage extends StatefulWidget {
  const CoursesPage({super.key});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}
class _CoursesPageState extends State<CoursesPage> {
  late Future<List<Map<String, dynamic>>> future;
  @override
  void initState() { super.initState(); future = load(); }
  Future<List<Map<String, dynamic>>> load() async => Api.rows(await Api.get('/api/courses'));
  Future<void> refresh() async { setState(() { future = load(); }); await future; }
  @override
  Widget build(BuildContext context) => SafeArea(child: RefreshIndicator(onRefresh: refresh,
    child: ListView(padding: EdgeInsets.zero, children: [
      const BrandHeader(title: '艺术课程', subtitle: '在专业指导中，探索音乐的更多可能'),
      FutureBuilder<List<Map<String, dynamic>>>(future: future, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
        if (snap.hasError) return ErrorPanel(message: snap.error.toString(), retry: refresh);
        final list = snap.data ?? [];
        if (list.isEmpty) return const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('暂无开放预约的课程')));
        return Column(children: list.map((c) => Card(margin: const EdgeInsets.fromLTRB(20, 7, 20, 7), elevation: 0, color: Colors.white,
          child: ListTile(contentPadding: const EdgeInsets.all(14),
            leading: Container(width: 52, height: 52, decoration: BoxDecoration(color: const Color(0xFFF0E9DD), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.school, color: navy, size: 27)),
            title: Text(textOf(c['title'], '艺术课程'), style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
            subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text(textOf(c['description'], textOf(c['category'])))),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CourseBookingPage(course: c)))))).toList());
      }),
    ])));
}
class CourseBookingPage extends StatefulWidget {
  final Map<String, dynamic> course;
  const CourseBookingPage({super.key, required this.course});
  @override
  State<CourseBookingPage> createState() => _CourseBookingPageState();
}
class _CourseBookingPageState extends State<CourseBookingPage> {
  final name = TextEditingController(), phone = TextEditingController(), note = TextEditingController();
  bool sending = false;
  @override
  void dispose() { name.dispose(); phone.dispose(); note.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写姓名和联系电话'))); return;
    }
    setState(() => sending = true);
    try {
      await Api.post('/api/courses/' + textOf(widget.course['id']) + '/bookings',
        {'contactName': name.text.trim(), 'phone': phone.text.trim(), 'note': note.text.trim()});
      if (!mounted) return;
      await showDialog(context: context, builder: (_) => const AlertDialog(title: Text('预约已提交'), content: Text('后台已收到您的课程预约，工作人员将与您联系。')));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted) setState(() => sending = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('课程预约')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(textOf(widget.course['title'], '艺术课程'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), Text(textOf(widget.course['description'], '欢迎预约课程体验。'), style: const TextStyle(color: Colors.black54, height: 1.6)),
      const SizedBox(height: 22), TextField(controller: name, decoration: const InputDecoration(labelText: '学员姓名')),
      const SizedBox(height: 12), TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '联系电话')),
      const SizedBox(height: 12), TextField(controller: note, maxLines: 3, decoration: const InputDecoration(labelText: '备注（选填）')),
      const SizedBox(height: 22), FilledButton(onPressed: sending ? null : submit,
        child: Padding(padding: const EdgeInsets.all(14), child: Text(sending ? '提交中…' : '提交预约'))),
    ]));
}
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    const BrandHeader(title: '我的', subtitle: '管理您的演出订单、电子票与课程预约'),
    Container(margin: const EdgeInsets.symmetric(horizontal: 20), padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
      child: const Row(children: [
        CircleAvatar(radius: 27, backgroundColor: Color(0xFF40546C), child: Icon(Icons.person, color: Colors.white, size: 30)),
        SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('欢迎来到莱茵艺术厅', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text('演出与课程服务', style: TextStyle(color: Colors.white70, fontSize: 11)),
        ])),
      ])),
    const SizedBox(height: 18),
    _menu(context, Icons.settings_ethernet, '服务器连接设置', '配置后台 API 并测试连接', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage()))),
    _menu(context, Icons.confirmation_number_outlined, '我的演出订单', '正式订单服务尚未接入', () => _notice(context)),
    _menu(context, Icons.qr_code_2, '我的电子票', '支付与电子票服务尚未接入', () => _notice(context)),
    _menu(context, Icons.school_outlined, '我的课程预约', '预约信息已提交至后台', () => _notice(context)),
    _menu(context, Icons.support_agent, '联系客服', '咨询演出与课程', () => _notice(context)),
    _menu(context, Icons.privacy_tip_outlined, '设置与隐私', '账号及隐私管理', () => _notice(context)),
  ]));
  static void _notice(BuildContext context) => showDialog(context: context, builder: (_) => const AlertDialog(title: Text('提示'), content: Text('该功能将在后续版本接入。')));
  Widget _menu(BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) => Card(margin: const EdgeInsets.fromLTRB(20, 6, 20, 6), elevation: 0, color: Colors.white,
    child: ListTile(onTap: onTap, leading: Icon(icon, color: gold), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)), trailing: const Icon(Icons.chevron_right)));
}
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}
class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController controller;
  bool testing = false;
  String status = '尚未测试连接';
  bool? connected;
  @override
  void initState() { super.initState(); controller = TextEditingController(text: Api.baseUrl); }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  Future<void> test() async {
    setState(() { testing = true; status = '正在连接服务器…'; connected = null; });
    try {
      await Api.saveBaseUrl(controller.text);
      final ok = await Api.health();
      if (!mounted) return;
      setState(() { connected = ok; status = ok ? '连接成功，数据库正常' : '服务器响应异常'; });
    } catch (e) {
      if (!mounted) return;
      setState(() { connected = false; status = e.toString(); });
    } finally { if (mounted) setState(() => testing = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('服务器连接设置')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('后台 API 地址', style: TextStyle(fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), TextField(controller: controller, keyboardType: TextInputType.url,
        decoration: const InputDecoration(hintText: 'http://192.168.31.20:4000', border: OutlineInputBorder())),
      const SizedBox(height: 8), const Text('请填写电脑局域网 IP 和端口，不要填写 /api。电脑上的 API 服务必须保持运行，手机/模拟器与电脑需处于可互通网络。', style: TextStyle(fontSize: 12, color: Colors.black54)),
      const SizedBox(height: 18), FilledButton(onPressed: testing ? null : test,
        child: Padding(padding: const EdgeInsets.all(13), child: Text(testing ? '测试中…' : '保存并测试连接'))),
      const SizedBox(height: 18),
      if (connected != null) Row(children: [Icon(connected! ? Icons.check_circle : Icons.error, color: connected! ? Colors.green : Colors.red), const SizedBox(width: 8), Expanded(child: Text(status, style: TextStyle(color: connected! ? Colors.green : Colors.red)))])
      else Text(status, style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 12), const Text('健康检查接口：/api/health', style: TextStyle(fontSize: 11, color: Colors.black45)),
    ]));
}
