import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'dart:math' as math;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'rehearsal.dart';
part 'connection.dart';
part 'foyer.dart';
part 'box_office.dart';
part 'wallet.dart';
part 'pairing.dart';

void main() => runApp(const RhineApp());

const navy = Color(0xFF14263D);
const gold = Color(0xFFC6A46A);
const paper = Color(0xFFF7F5F1);

class RhineApp extends StatelessWidget {
  const RhineApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '莱茵艺术厅',
        debugShowCheckedModeBanner: false,
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: paper,
            appBarTheme: const AppBarTheme(
                backgroundColor: paper,
                foregroundColor: navy,
                centerTitle: true,
                elevation: 0),
            navigationBarTheme: const NavigationBarThemeData(
                height: 68,
                indicatorColor: Color(0xffeedabb),
                backgroundColor: Colors.white),
            filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 18),
                    backgroundColor: navy,
                    foregroundColor: const Color(0xffffe5b5))),
            colorScheme: ColorScheme.fromSeed(
                seedColor: navy, primary: navy, secondary: gold)),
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
  void initState() {
    super.initState();
    Api.load().then((_) {
      if (mounted)
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const MainShell()));
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  void show(int i) => setState(() => index = i);
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: index, children: [
          HomePage(shows: () => show(1), courses: () => show(2)),
          const ShowsPage(),
          const CoursesPage(),
          ValueListenableBuilder<int>(
              valueListenable: Api.changes,
              builder: (_, n, __) => ProfilePage(key: ValueKey(n)))
        ]),
        bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (v) => setState(() => index = v),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: '首页'),
              NavigationDestination(
                  icon: Icon(Icons.confirmation_number_outlined),
                  selectedIcon: Icon(Icons.confirmation_number),
                  label: '演出购票'),
              NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book),
                  label: '艺术课程'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: '我的'),
            ]),
      );
}

class ShowsPage extends StatefulWidget {
  const ShowsPage({super.key});
  @override
  State<ShowsPage> createState() => _ShowsPageState();
}

class _ShowsPageState extends State<ShowsPage> {
  late Future<List<Map<String, dynamic>>> future;
  final search = TextEditingController();
  String category = '全部';
  @override
  void initState() {
    super.initState();
    future = load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> load() async =>
      Api.rows(await Api.get('/api/events'));
  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      child: RefreshIndicator(
          onRefresh: refresh,
          child: FutureBuilder<List<Map<String, dynamic>>>(
              future: future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                if (snap.hasError)
                  return ErrorPanel(
                      message: snap.error.toString(), retry: refresh);
                final all = snap.data ?? [];
                final categories = [
                  '全部',
                  ...all
                      .map((e) => textOf(e['category'], '音乐会'))
                      .where((e) => e.isNotEmpty)
                      .toSet()
                      .toList()
                    ..sort()
                ];
                final q = search.text.trim().toLowerCase();
                final filtered = all.where((e) {
                  final title = textOf(e['title']).toLowerCase(),
                      cat = textOf(e['category'], '音乐会');
                  final matchesCategory = category == '全部' || category == cat;
                  return matchesCategory &&
                      (q.isEmpty ||
                          title.contains(q) ||
                          cat.toLowerCase().contains(q) ||
                          textOf(e['venue']).toLowerCase().contains(q));
                }).toList();
                return ListView(padding: EdgeInsets.zero, children: [
                  const BrandHeader(title: '演出购票', subtitle: '发现精彩现场，选择心仪演出'),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      child: TextField(
                          controller: search,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                              hintText: '搜索演出名称、类型或场馆',
                              prefixIcon: const Icon(Icons.search, color: gold),
                              suffixIcon: search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      onPressed: () =>
                                          setState(() => search.clear()),
                                      icon: const Icon(Icons.close)),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none)))),
                  SizedBox(
                      height: 44,
                      child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          children: categories
                              .map((c) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                      label: Text(c),
                                      selected: category == c,
                                      onSelected: (_) =>
                                          setState(() => category = c),
                                      selectedColor: navy,
                                      backgroundColor: Colors.white,
                                      labelStyle: TextStyle(
                                          color: category == c ? gold : navy,
                                          fontWeight: FontWeight.w600),
                                      side: BorderSide(
                                          color: category == c
                                              ? navy
                                              : Colors.black12))))
                              .toList())),
                  const Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Text('全部演出',
                          style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: navy))),
                  if (filtered.isEmpty)
                    const Padding(
                        padding: EdgeInsets.all(36),
                        child: Column(children: [
                          Icon(Icons.event_busy_outlined,
                              size: 48, color: Colors.black26),
                          SizedBox(height: 12),
                          Text('没有找到符合条件的演出',
                              style: TextStyle(color: Colors.black54)),
                          Text('试试更换关键词或分类',
                              style: TextStyle(
                                  color: Colors.black38, fontSize: 12))
                        ]))
                  else
                    ...filtered.map((e) => EventCard(event: ShowEvent(e))),
                  const SizedBox(height: 24),
                ]);
              })));
}

class BrandHeader extends StatelessWidget {
  final String title, subtitle;
  const BrandHeader({super.key, required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: navy, borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.music_note, color: gold, size: 26)),
            const SizedBox(width: 11),
            const Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('莱茵艺术厅',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: navy)),
                  Text('RHINE ARTS HALL',
                      style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 2,
                          color: Colors.black54)),
                ])),
            if (Api.testMode)
              TextButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const SettingsPage())),
                  child: Text(Api.badge,
                      style: const TextStyle(
                          color: Color(0xff896536), fontSize: 12))),
            IconButton(
                tooltip: '我的电子票',
                onPressed: () => openPage(context, const MyTicketsPage()),
                icon: const Icon(Icons.qr_code_2, color: navy)),
          ]),
          if (title.isNotEmpty) const SizedBox(height: 22),
          if (title.isNotEmpty)
            Text(title,
                style: const TextStyle(
                    fontSize: 25, fontWeight: FontWeight.w800, color: navy)),
          if (subtitle.isNotEmpty) const SizedBox(height: 5),
          if (subtitle.isNotEmpty)
            Text(subtitle,
                style: const TextStyle(color: Colors.black54, fontSize: 13)),
        ]),
      );
}

class ShowEvent {
  final Map<String, dynamic> data;
  const ShowEvent(this.data);
  String get id => textOf(data['id']);
  String get title => textOf(data['title'], '未命名演出');
  String get category => textOf(data['category'], '音乐会');
  String get description => textOf(data['description'], '演出详情敬请期待。');
  String get venue => textOf(data['venue'], '莱茵艺术厅');
  String get posterUrl => textOf(data['poster_url'] ?? data['posterUrl']);
  String get date => dateOf(data['starts_at'] ?? data['startsAt']);
  String get price {
    final n = num.tryParse(textOf(data['base_price']));
    return n == null
        ? '票价待定'
        : n == 0
            ? '免费'
            : '¥${money(n)} 起';
  }

  String get ticketMode =>
      textOf(data['ticket_mode'] ?? data['ticketMode'], 'both');
}

class ErrorPanel extends StatelessWidget {
  final String message;
  final VoidCallback retry;
  const ErrorPanel({super.key, required this.message, required this.retry});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(22),
      child: Column(children: [
        const Icon(Icons.cloud_off_outlined, size: 38, color: Colors.grey),
        const SizedBox(height: 10),
        const Text('暂时无法获取服务器数据',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, fontSize: 11)),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: retry, child: const Text('重新加载')),
        TextButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsPage())),
            child: const Text('检查服务器设置')),
      ]));
}

class EventCard extends StatelessWidget {
  final ShowEvent event;
  const EventCard({super.key, required this.event});
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(20, 7, 20, 7),
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => EventDetailPage(event: event))),
            child: Padding(
                padding: const EdgeInsets.all(11),
                child: Row(children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: SizedBox(
                          width: 86, height: 120, child: Artwork(event))),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(event.category,
                            style: const TextStyle(
                                color: Color(0xFF9B7B48), fontSize: 11)),
                        const SizedBox(height: 5),
                        Text(event.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: navy)),
                        const SizedBox(height: 7),
                        Row(children: [
                          const Icon(Icons.calendar_today_outlined,
                              size: 12, color: Colors.black45),
                          const SizedBox(width: 5),
                          Expanded(
                              child: Text(event.date,
                                  style: const TextStyle(
                                      color: Colors.black54, fontSize: 11)))
                        ]),
                        const SizedBox(height: 5),
                        Row(children: [
                          const Icon(Icons.location_on_outlined,
                              size: 12, color: Colors.black45),
                          const SizedBox(width: 5),
                          Expanded(
                              child: Text(event.venue,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.black54, fontSize: 11)))
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                              child: Text(event.price,
                                  style: const TextStyle(
                                      color: Color(0xff996323),
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold))),
                          const Text('购票',
                              style: TextStyle(color: navy, fontSize: 12)),
                          const Icon(Icons.chevron_right, size: 16, color: navy)
                        ])
                      ]))
                ]))),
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
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<Map<String, dynamic>>> load() async =>
      Api.rows(await Api.get('/api/courses'));
  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(padding: EdgeInsets.zero, children: [
            const BrandHeader(title: '艺术课程', subtitle: '在专业指导中，探索音乐的更多可能'),
            FutureBuilder<List<Map<String, dynamic>>>(
                future: future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting)
                    return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()));
                  if (snap.hasError)
                    return ErrorPanel(
                        message: snap.error.toString(), retry: refresh);
                  final list = snap.data ?? [];
                  if (list.isEmpty)
                    return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: Text('暂无开放预约的课程')));
                  return Column(
                      children: list
                          .map((c) => Card(
                              margin: const EdgeInsets.fromLTRB(20, 7, 20, 7),
                              elevation: 0,
                              color: Colors.white,
                              child: ListTile(
                                  contentPadding: const EdgeInsets.all(14),
                                  leading: Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                          color: const Color(0xFFF0E9DD),
                                          borderRadius:
                                              BorderRadius.circular(14)),
                                      child: const Icon(Icons.school,
                                          color: navy, size: 27)),
                                  title: Text(textOf(c['title'], '艺术课程'),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: navy)),
                                  subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Text(textOf(c['price_label'], textOf(c['category'])),
                                          style: muted)),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => openPage(
                                      context, CourseBookingPage(course: c)))))
                          .toList());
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
  final name = TextEditingController(),
      phone = TextEditingController(),
      note = TextEditingController();
  bool sending = false;
  @override
  void initState() {
    super.initState();
    phone.text = Api.customerPhone ?? '';
    prefill();
  }

  Future<void> prefill() async {
    if (Api.customerToken == null) return;
    try {
      final r = await Api.get('/api/me');
      final d = r['data'];
      if (d is Map && mounted) {
        if (name.text.isEmpty) name.text = textOf(d['display_name']);
        if (phone.text.isEmpty) phone.text = textOf(d['phone']);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (Api.customerToken == null) {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => const PhoneLoginPage()));
      if (!mounted || Api.customerToken == null) return;
      if (phone.text.isEmpty) phone.text = Api.customerPhone ?? '';
      await prefill();
      if (!mounted) return;
    }
    if (name.text.trim().isEmpty ||
        !RegExp(r'^1[3-9]\d{9}$').hasMatch(phone.text.trim())) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写学员姓名和正确的中国大陆手机号')));
      return;
    }
    setState(() => sending = true);
    try {
      await Api.post(
          '/api/courses/' + textOf(widget.course['id']) + '/bookings', {
        'contactName': name.text.trim(),
        'phone': phone.text.trim(),
        'note': note.text.trim()
      });
      if (!mounted) return;
      await showDialog(
          context: context,
          builder: (c) => AlertDialog(
                  title: Text(Api.demo
                      ? '已保存体验预约'
                      : Api.practice
                          ? '已同步至联调后台'
                          : '预约已提交'),
                  content: Text(Api.demo ? '记录仅保存在本机，未向剧院提交。' : '可在「我的课程预约」中查看进度。'),
                  actions: [
                    FilledButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('知道了'))
                  ]));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('课程预约')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(textOf(widget.course['title'], '艺术课程'),
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.bold, color: navy)),
        const SizedBox(height: 8),
        Text(textOf(widget.course['description'], '欢迎预约课程体验。'),
            style: const TextStyle(color: Colors.black54, height: 1.6)),
        const SizedBox(height: 12),
        Text(textOf(widget.course['price_label']),
            style: const TextStyle(color: navy, fontWeight: FontWeight.w600)),
        if (Api.testMode) Text('${Api.badge}，请使用示例姓名和号码。', style: muted),
        const SizedBox(height: 22),
        TextField(
            controller: name,
            maxLength: 100,
            decoration: const InputDecoration(labelText: '学员姓名')),
        const SizedBox(height: 12),
        TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            maxLength: 11,
            decoration: const InputDecoration(labelText: '联系电话')),
        const SizedBox(height: 12),
        TextField(
            controller: note,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: '备注（选填）')),
        const SizedBox(height: 22),
        FilledButton(
            onPressed: sending ? null : submit,
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(sending ? '提交中…' : '提交预约'))),
        if (!Api.demo && Api.customerToken == null)
          const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('提交预约前需要先使用手机号登录。',
                  style: TextStyle(color: Colors.black54, fontSize: 12))),
      ]));
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<Map<String, dynamic>>? profile;
  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    profile = Api.customerToken == null ? null : loadProfile();
  }

  Future<Map<String, dynamic>> loadProfile() async {
    final r = await Api.get('/api/me');
    return Map<String, dynamic>.from(r['data'] as Map);
  }

  Future<void> login() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const PhoneLoginPage()));
    if (mounted) setState(reload);
  }

  Future<void> signOut() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('退出登录'),
                content: const Text('退出后仍可浏览演出和课程，购票及查看电子票需要重新登录。'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('暂不退出')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('确认退出'))
                ]));
    if (yes != true) return;
    await Api.clearCustomerSession();
    if (mounted) setState(reload);
  }

  Future<void> edit() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ProfileEditPage()));
    if (mounted) setState(reload);
  }

  void openLoginPage(Widget page) => openPage(context, page);
  @override
  Widget build(BuildContext context) => SafeArea(
          child: ListView(padding: EdgeInsets.zero, children: [
        const BrandHeader(title: '我的', subtitle: '管理您的演出订单、电子票与课程预约'),
        Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                gradient:
                    const LinearGradient(colors: [navy, Color(0xFF304B68)]),
                borderRadius: BorderRadius.circular(20)),
            child: Row(children: [
              const CircleAvatar(
                  radius: 27,
                  backgroundColor: Color(0xFF40546C),
                  child: Icon(Icons.person, color: gold, size: 30)),
              const SizedBox(width: 13),
              Expanded(
                  child: Api.customerToken == null
                      ? const Text('欢迎来到莱茵艺术厅',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold))
                      : FutureBuilder<Map<String, dynamic>>(
                          future: profile,
                          builder: (c, s) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        textOf(s.data?['display_name'],
                                            Api.customerPhone ?? '莱茵会员'),
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold)),
                                    Text(Api.customerPhone ?? '',
                                        style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11))
                                  ]))),
              if (Api.customerToken == null)
                TextButton(
                    onPressed: login,
                    child: const Text('登录', style: TextStyle(color: gold)))
              else
                IconButton(
                    onPressed: signOut,
                    icon: const Icon(Icons.logout, color: Colors.white)),
            ])),
        const SizedBox(height: 18),
        menu(
            context,
            Icons.devices_rounded,
            '连接电脑',
            Api.practice ? '已连接联调后台 · 点击可更换会员' : '用电脑网页配对码登录测试会员',
            () => openPairing(context)),
        if (Api.customerToken != null)
          menu(context, Icons.badge_outlined, '个人资料', '编辑会员姓名', edit),
        menu(context, Icons.confirmation_number_outlined, '我的演出订单', '查看购票记录',
            () => openLoginPage(const MyOrdersPage())),
        menu(context, Icons.qr_code_2, '我的电子票', '查看已出票的二维码',
            () => openLoginPage(const MyTicketsPage())),
        menu(context, Icons.school_outlined, '我的课程预约', '查看预约记录和处理状态',
            () => openLoginPage(const MyCourseBookingsPage())),
        menu(
            context,
            Icons.settings_ethernet,
            '服务器连接设置',
            '配置后台 API 并测试连接',
            () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsPage()))),
        menu(
            context,
            Icons.support_agent,
            '联系客服',
            '咨询演出与课程',
            () => showDialog(
                context: context,
                builder: (_) => const AlertDialog(
                    title: Text('联系客服'),
                    content: Text('请通过莱茵艺术厅官方公众号或工作人员公布的联系方式咨询。')))),
      ]));
  Widget menu(
          BuildContext c, IconData i, String t, String sub, VoidCallback tap) =>
      Card(
          margin: const EdgeInsets.fromLTRB(20, 6, 20, 6),
          elevation: 0,
          color: Colors.white,
          child: ListTile(
              onTap: tap,
              leading: Icon(i, color: gold),
              title: Text(t,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: navy)),
              subtitle: Text(sub, style: const TextStyle(fontSize: 11)),
              trailing: const Icon(Icons.chevron_right)));
}

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});
  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final name = TextEditingController();
  bool loading = true, saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await Api.get('/api/me');
      name.text = textOf(r['data']?['display_name']);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写会员姓名')));
      return;
    }
    setState(() => saving = true);
    try {
      await Api.patch('/api/me', {'displayName': name.text.trim()});
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('个人资料已保存')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('个人资料')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
              TextField(
                  controller: name,
                  maxLength: 100,
                  decoration: const InputDecoration(
                      labelText: '会员姓名', border: OutlineInputBorder())),
              const SizedBox(height: 14),
              TextFormField(
                  initialValue: Api.customerPhone ?? '',
                  readOnly: true,
                  decoration: const InputDecoration(
                      labelText: '登录手机号',
                      border: OutlineInputBorder(),
                      helperText: '手机号由验证码登录绑定，暂不支持在此修改。')),
              const SizedBox(height: 22),
              FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(saving ? '保存中…' : '保存资料')),
            ]));
}

class MyCourseBookingsPage extends StatefulWidget {
  const MyCourseBookingsPage({super.key});
  @override
  State<MyCourseBookingsPage> createState() => _MyCourseBookingsPageState();
}

class _MyCourseBookingsPageState extends State<MyCourseBookingsPage> {
  late Future<List<Map<String, dynamic>>> future;
  bool cancelling = false;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<Map<String, dynamic>>> load() async =>
      Api.rows(await Api.get('/api/course-bookings'));
  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {}
  }

  Future<void> cancel(Map<String, dynamic> b) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('取消课程预约'),
                content: const Text('确定取消这条尚未处理的预约吗？'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('返回')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('确认取消'))
                ]));
    if (yes != true) return;
    setState(() => cancelling = true);
    try {
      await Api.post('/api/course-bookings/' + textOf(b['id']) + '/cancel', {});
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('预约已取消')));
        await refresh();
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('我的课程预约')),
      body: RefreshIndicator(
          onRefresh: refresh,
          child: FutureBuilder<List<Map<String, dynamic>>>(
              future: future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                if (snap.hasError)
                  return Center(
                      child: Padding(
                          padding: const EdgeInsets.all(24),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(snap.error.toString(),
                                textAlign: TextAlign.center),
                            TextButton(
                                onPressed: refresh, child: const Text('重新加载'))
                          ])));
                final rows = snap.data ?? [];
                if (rows.isEmpty)
                  return ListView(children: const [
                    SizedBox(height: 130),
                    Center(
                        child: Icon(Icons.school_outlined,
                            size: 48, color: Colors.black26)),
                    SizedBox(height: 10),
                    Center(child: Text('暂无课程预约记录')),
                    Center(
                        child: Text('预约课程后，记录会显示在这里',
                            style:
                                TextStyle(color: Colors.black45, fontSize: 12)))
                  ]);
                return ListView(
                    padding: const EdgeInsets.all(16),
                    children: rows.map((b) {
                      final status = textOf(b['status'], 'pending'),
                          label = status == 'pending'
                              ? '待联系'
                              : status == 'contacted'
                                  ? '已联系'
                                  : status == 'cancelled'
                                      ? '已取消'
                                      : status;
                      return Card(
                          color: Colors.white,
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text(
                                              textOf(b['course_title'], '艺术课程'),
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: navy,
                                                  fontSize: 16))),
                                      Text(label,
                                          style: const TextStyle(
                                              fontSize: 11, color: navy))
                                    ]),
                                    const SizedBox(height: 8),
                                    Text('学员：' + textOf(b['contact_name'])),
                                    Text('联系电话：' + textOf(b['phone'])),
                                    Text('提交时间：' + dateOf(b['created_at']),
                                        style: const TextStyle(
                                            color: Colors.black54,
                                            fontSize: 12)),
                                    if (textOf(b['note']).isNotEmpty)
                                      Text('备注：' + textOf(b['note'])),
                                    if (status == 'pending')
                                      Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                              onPressed: cancelling
                                                  ? null
                                                  : () => cancel(b),
                                              child: Text(cancelling
                                                  ? '处理中…'
                                                  : '取消预约'))),
                                  ])));
                    }).toList());
              })));
}

class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key});
  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage> {
  final phone = TextEditingController(), code = TextEditingController();
  bool sending = false, verifying = false;
  int resendSeconds = 0;
  Timer? resendTimer;
  String hint = '首次登录将自动创建会员账户，验证码 5 分钟内有效。';
  @override
  void dispose() {
    resendTimer?.cancel();
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  void startResendCountdown() {
    resendTimer?.cancel();
    setState(() => resendSeconds = 60);
    resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (resendSeconds <= 1) {
        timer.cancel();
        setState(() => resendSeconds = 0);
      } else
        setState(() => resendSeconds--);
    });
  }

  Future<void> sendCode() async {
    final p = phone.text.trim();
    if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(p)) {
      setState(() => hint = '请输入正确的中国大陆手机号');
      return;
    }
    setState(() => sending = true);
    try {
      await Api.post('/api/auth/sms/send', {'phone': p});
      if (mounted) {
        setState(() => hint = '验证码已发送，请注意查收短信。');
        startResendCountdown();
      }
    } catch (e) {
      if (mounted)
        setState(() => hint = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> verify() async {
    final p = phone.text.trim(), c = code.text.trim();
    if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(p) ||
        !RegExp(r'^\d{6}$').hasMatch(c)) {
      setState(() => hint = '请填写正确手机号和6位验证码');
      return;
    }
    setState(() => verifying = true);
    try {
      final result =
          await Api.post('/api/auth/sms/verify', {'phone': p, 'code': c});
      final data = result is Map ? result['user'] : null;
      await Api.saveCustomerSession(
          textOf(result['token']), textOf(data is Map ? data['phone'] : p));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() => hint = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) => Api.practice
      ? const PairingPage()
      : Api.demo
          ? Scaffold(
              appBar: AppBar(title: const Text('本机体验')),
              body: ListView(padding: const EdgeInsets.all(24), children: [
                const SizedBox(height: 30),
                const Icon(Icons.local_activity_outlined,
                    size: 58, color: gold),
                const SizedBox(height: 24),
                const Text('使用体验会员继续', style: heading),
                const SizedBox(height: 14),
                const Text('演出、座位和课程均为示例。体验记录只保存在本机，无需接收短信，不会扣款。体验票无法入场。',
                    style: muted),
                const SizedBox(height: 24),
                FilledButton(
                    onPressed: verifying
                        ? null
                        : () async {
                            setState(() => verifying = true);
                            await Api.saveCustomerSession(
                                Rehearsal.session, Rehearsal.phone);
                            if (context.mounted) Navigator.pop(context, true);
                          },
                    child: const Text('使用体验会员')),
                OutlinedButton.icon(
                    onPressed: () => openPairing(context),
                    icon: const Icon(Icons.devices_rounded),
                    label: const Text('连接电脑联调')),
                TextButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SettingsPage())),
                    child: const Text('连接剧院后台'))
              ]))
          : Scaffold(
              backgroundColor: paper,
              appBar: AppBar(title: const Text('手机号登录')),
              body: ListView(padding: const EdgeInsets.all(24), children: [
                const SizedBox(height: 28),
                Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                        color: navy, borderRadius: BorderRadius.circular(20)),
                    child: const Icon(Icons.music_note, color: gold, size: 38)),
                const SizedBox(height: 22),
                const Text('欢迎来到莱茵艺术厅',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: navy)),
                const SizedBox(height: 8),
                const Text('使用手机号登录，管理您的演出订单与电子票。',
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 28),
                TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    maxLength: 11,
                    decoration: const InputDecoration(
                        labelText: '中国大陆手机号',
                        prefixText: '+86  ',
                        border: OutlineInputBorder())),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: TextField(
                          controller: code,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          maxLength: 6,
                          decoration: const InputDecoration(
                              labelText: '短信验证码',
                              border: OutlineInputBorder()))),
                  const SizedBox(width: 8),
                  OutlinedButton(
                      onPressed: sending || resendSeconds > 0 ? null : sendCode,
                      child: Text(sending
                          ? '发送中…'
                          : resendSeconds > 0
                              ? '${resendSeconds}s 后重试'
                              : '获取验证码'))
                ]),
                const SizedBox(height: 8),
                Text(hint,
                    style:
                        const TextStyle(color: Colors.black54, fontSize: 12)),
                const SizedBox(height: 20),
                FilledButton(
                    onPressed: verifying ? null : verify,
                    style: FilledButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: gold,
                        padding: const EdgeInsets.all(16)),
                    child: Text(verifying ? '登录中…' : '登录 / 注册')),
                const SizedBox(height: 14),
                const Text('手机号用于身份验证和订单关联。请勿将验证码告知他人。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.black45)),
              ]));
}

class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});
  @override
  State<MyOrdersPage> createState() => _MyOrdersPageState();
}

class _MyOrdersPageState extends State<MyOrdersPage> {
  late Future<List<Map<String, dynamic>>> future;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<Map<String, dynamic>>> load() async =>
      Api.rows(await Api.get('/api/ticketing/orders'));
  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {}
  }

  Future<void> cancel(Map<String, dynamic> order) async {
    final id = textOf(order['id']);
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('取消订单'),
                content: const Text('确定取消这笔未支付订单吗？取消后锁定的票档或座位将释放。'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('暂不取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('确认取消'))
                ]));
    if (yes != true) return;
    setState(() => busy = true);
    try {
      await Api.post('/api/ticketing/orders/$id/cancel', {});
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('订单已取消')));
        await refresh();
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('我的演出订单')),
      body: RefreshIndicator(
          onRefresh: refresh,
          child: FutureBuilder<List<Map<String, dynamic>>>(
              future: future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                if (snap.hasError)
                  return ErrorPanel(
                      message: message(snap.error!), retry: refresh);
                final rows = snap.data ?? [];
                if (rows.isEmpty)
                  return ListView(children: const [
                    SizedBox(height: 180),
                    Center(child: Text('暂无演出订单'))
                  ]);
                return ListView(
                    padding: const EdgeInsets.all(16),
                    children: rows.map((o) {
                      final pending = textOf(o['status']) == 'pending_payment';
                      return Card(
                          color: Colors.white,
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () async {
                                await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => OrderDetailPage(
                                            orderId: textOf(o['id']))));
                                if (mounted) await refresh();
                              },
                              child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(textOf(o['event_title'], '演出'),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: navy,
                                                fontSize: 16)),
                                        const SizedBox(height: 6),
                                        Text('订单号：' + textOf(o['order_no']),
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.black54)),
                                        Text(
                                            '状态：' +
                                                orderStatusLabel(
                                                    textOf(o['status'])) +
                                                '   金额：¥' +
                                                textOf(o['total_amount']),
                                            style:
                                                const TextStyle(fontSize: 12)),
                                        if (pending)
                                          Wrap(
                                              alignment: WrapAlignment.end,
                                              children: [
                                                TextButton(
                                                    onPressed: busy
                                                        ? null
                                                        : () => cancel(o),
                                                    child: const Text('取消订单',
                                                        style: TextStyle(
                                                            color:
                                                                Colors.red))),
                                                FilledButton(
                                                    onPressed: () async {
                                                      await Navigator.push(
                                                          context,
                                                          MaterialPageRoute(
                                                              builder: (_) => PaymentPage(
                                                                  orderId:
                                                                      textOf(o[
                                                                          'id']),
                                                                  amount: textOf(
                                                                      o['total_amount']))));
                                                      if (mounted)
                                                        await refresh();
                                                    },
                                                    child: Text(Api.testMode
                                                        ? '查看出票'
                                                        : '继续支付'))
                                              ])
                                      ]))));
                    }).toList());
              })));
}

class OrderDetailPage extends StatefulWidget {
  final String orderId;
  const OrderDetailPage({super.key, required this.orderId});
  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  late Future<Map<String, dynamic>> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<Map<String, dynamic>> load() async {
    final raw = await Api.get('/api/ticketing/orders/${widget.orderId}');
    if (raw is Map<String, dynamic> && raw['data'] is Map)
      return Map<String, dynamic>.from(raw['data'] as Map);
    if (raw is Map) return Map<String, dynamic>.from(raw);
    throw Exception('订单数据格式不正确');
  }

  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('订单详情')),
        body: FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator());
              if (snap.hasError)
                return Center(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(snap.error.toString(),
                              textAlign: TextAlign.center),
                          TextButton(
                              onPressed: refresh, child: const Text('重新加载'))
                        ])));
              final o = snap.data ?? {};
              final items = (o['items'] as List? ?? const [])
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x))
                  .toList();
              final status = textOf(o['status']);
              final pending = status == 'pending_payment';
              return RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView(padding: const EdgeInsets.all(18), children: [
                    Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                            color: navy,
                            borderRadius: BorderRadius.circular(18)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('订单状态',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 8),
                              Text(orderStatusLabel(status),
                                  style: const TextStyle(
                                      color: gold,
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              Text('¥${textOf(o['total_amount'])}',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold)),
                            ])),
                    const SizedBox(height: 18),
                    const Text('演出信息',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: navy)),
                    const SizedBox(height: 8),
                    Text(textOf(o['event_title'], '莱茵艺术厅演出'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16)),
                    Text('时间：${dateOf(o['starts_at'])}',
                        style: const TextStyle(color: Colors.black54)),
                    Text('场馆：${textOf(o['venue'], '莱茵艺术厅')}',
                        style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 18),
                    const Text('票品明细',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: navy)),
                    ...items.map((it) => Card(
                        color: Colors.white,
                        elevation: 0,
                        child: ListTile(
                            title: Text(textOf(it['item_name'], '演出票')),
                            subtitle: Text('数量：${textOf(it['quantity'])}'),
                            trailing: Text('¥${textOf(it['unit_price'])}')))),
                    const SizedBox(height: 14),
                    const Text('订单信息',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: navy)),
                    SelectableText('订单号：${textOf(o['order_no'])}'),
                    Text('创建时间：${dateOf(o['created_at'])}'),
                    if (status == 'paid')
                      FilledButton(
                          onPressed: () => openPage(context,
                              MyTicketsPage(orderNo: textOf(o['order_no']))),
                          child: const Text('查看本单电子票')),
                    if (pending)
                      Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: FilledButton(
                              onPressed: () async {
                                await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => PaymentPage(
                                            orderId: widget.orderId,
                                            amount:
                                                textOf(o['total_amount']))));
                                if (mounted) await refresh();
                              },
                              child: Text(Api.testMode ? '查看出票' : '继续支付'))),
                  ]));
            }),
      );
}
