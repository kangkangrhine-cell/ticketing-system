import 'package:flutter/material.dart';

void main() => runApp(const RhineApp());

const navy = Color(0xFF14263D);
const gold = Color(0xFFC6A46A);
const paper = Color(0xFFF7F5F1);

class RhineApp extends StatelessWidget {
  const RhineApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '莱茵艺术厅', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, secondary: gold)),
    home: const MainShell(),
  );
}

class ShowEvent {
  final String title, date, time, category, description, price;
  const ShowEvent(this.title, this.date, this.time, this.category, this.description, this.price);
}
const events = [
  ShowEvent('冬日弦音 · 室内乐音乐会', '12月20日 周日', '19:30', '室内乐', '在温暖而细腻的室内乐声中，感受冬日音乐的层次与诗意。', '¥128 起'),
  ShowEvent('青少年新年音乐会', '12月25日 周五', '19:00', '新年音乐会', '由青年演奏者带来多元曲目，分享一场充满活力的新年音乐盛会。', '¥88 起'),
  ShowEvent('古典吉他专场音乐会', '1月30日 周六', '19:30', '大师音乐会', '以古典吉他演绎丰富的世界音乐语言，近距离感受艺术家的现场魅力。', '¥180 起'),
];

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}
class _MainShellState extends State<MainShell> {
  int index = 0;
  final pages = const [HomePage(), CoursesPage(), ProfilePage()];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: index, children: pages),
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

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    const BrandHeader(title: '让每一次相遇，都有音乐', subtitle: '精选演出 · 艺术现场 · 即刻购票'),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Container(height: 158, padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [navy, Color(0xFF304B68)]), borderRadius: BorderRadius.circular(22)),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('RHINE ARTS HALL', style: TextStyle(color: gold, letterSpacing: 2, fontSize: 11)),
        SizedBox(height: 10), Text('在现场，遇见音乐的温度', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
        SizedBox(height: 8), Text('发现近期演出，预订属于你的座位', style: TextStyle(color: Colors.white70, fontSize: 12)),
      ]))),
    const Padding(padding: EdgeInsets.fromLTRB(20, 25, 20, 12), child: Text('近期演出', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: navy))),
    ...events.map((e) => EventCard(event: e)),
    const SizedBox(height: 18),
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
        Container(width: 94, height: 112, decoration: BoxDecoration(borderRadius: BorderRadius.circular(13),
          gradient: const LinearGradient(colors: [navy, Color(0xFF65768A)])),
          child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.music_note, color: gold, size: 32), SizedBox(height: 5),
            Text('LIVE MUSIC', style: TextStyle(color: Colors.white70, fontSize: 8, letterSpacing: 1)),
          ])),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(event.category, style: const TextStyle(color: Color(0xFF9B7B48), fontSize: 11)),
          const SizedBox(height: 5),
          Text(event.title, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy)),
          const SizedBox(height: 8),
          Text(event.date + '  ' + event.time, style: const TextStyle(color: Colors.black54, fontSize: 11)),
          const SizedBox(height: 8),
          Row(children: [Text(event.price, style: const TextStyle(color: Color(0xFFB45C48), fontWeight: FontWeight.bold)),
            const Spacer(), const Text('查看详情', style: TextStyle(color: navy, fontSize: 11)), const Icon(Icons.chevron_right, size: 16, color: navy)])
        ]))
      ])),
    ),
  );
}

class EventDetailPage extends StatefulWidget {
  final ShowEvent event;
  const EventDetailPage({super.key, required this.event});
  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}
class _EventDetailPageState extends State<EventDetailPage> {
  String mode = '指定座位', ticket = '普通票';
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('演出详情')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(height: 175, decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [navy, Color(0xFF65768A)])),
        child: const Center(child: Icon(Icons.graphic_eq, color: gold, size: 76))),
      const SizedBox(height: 18),
      Text(widget.event.title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 12),
      Text(widget.event.date + ' · ' + widget.event.time),
      const SizedBox(height: 6), const Text('莱茵艺术厅'),
      const SizedBox(height: 6), Text('票价 ' + widget.event.price),
      const SizedBox(height: 18), const Text('演出介绍', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), Text(widget.event.description, style: const TextStyle(height: 1.7, color: Colors.black54)),
      const SizedBox(height: 22), const Text('选择购票方式', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 10),
      SegmentedButton<String>(segments: const [
        ButtonSegment(value: '指定座位', label: Text('座位图选座'), icon: Icon(Icons.event_seat)),
        ButtonSegment(value: '按票档购买', label: Text('按票档购买'), icon: Icon(Icons.confirmation_number_outlined)),
      ], selected: {mode}, onSelectionChanged: (v) => setState(() => mode = v.first)),
      const SizedBox(height: 15),
      if (mode == '指定座位') const SeatPicker()
      else Wrap(spacing: 8, children: ['普通票', '优惠票', 'VIP票'].map((t) =>
        ChoiceChip(label: Text(t), selected: ticket == t, onSelected: (_) => setState(() => ticket = t))).toList()),
      const SizedBox(height: 20),
      FilledButton(onPressed: () => showDialog(context: context, builder: (_) => AlertDialog(
        title: const Text('购票流程原型'), content: Text(mode == '指定座位' ? '已进入座位图选座模式。正式版将校验实时库存。' : '已选择票档：' + ticket + '。正式版将创建订单并进入支付。'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('知道了'))])),
        child: const Padding(padding: EdgeInsets.all(14), child: Text('确认购票'))),
    ]));
}

class SeatPicker extends StatefulWidget {
  const SeatPicker({super.key});
  @override
  State<SeatPicker> createState() => _SeatPickerState();
}
class _SeatPickerState extends State<SeatPicker> {
  final selected = <int>{};
  @override
  Widget build(BuildContext context) => Column(children: [
    Container(width: double.infinity, padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(8)),
      child: const Text('舞 台', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, letterSpacing: 8))),
    const SizedBox(height: 15),
    for (int row = 0; row < 5; row++) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text((row + 1).toString() + '排', style: const TextStyle(fontSize: 10, color: Colors.black45)),
      const SizedBox(width: 6),
      for (int col = 0; col < 8; col++) ...[
        if (col == 4) const SizedBox(width: 9),
        Padding(padding: const EdgeInsets.all(3), child: InkWell(
          onTap: () => setState(() { final id = row * 8 + col; if (selected.contains(id)) { selected.remove(id); } else { selected.add(id); } }),
          child: Container(width: 22, height: 22, decoration: BoxDecoration(color: selected.contains(row * 8 + col) ? gold : const Color(0xFFE2E5E8), borderRadius: BorderRadius.circular(5)),
            child: Center(child: Text((col + 1).toString(), style: const TextStyle(fontSize: 8, color: navy)))))),
      ],
    ]),
    const SizedBox(height: 8), Text('已选 ' + selected.length.toString() + ' 个座位 · 原型示意座位图', style: const TextStyle(fontSize: 11, color: Colors.black54)),
  ]);
}

class CoursesPage extends StatelessWidget {
  const CoursesPage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    const BrandHeader(title: '艺术课程', subtitle: '在专业指导中，探索音乐的更多可能'),
    ...[
      ('钢琴课程', '系统学习演奏技巧与音乐表达', Icons.piano),
      ('古典吉他课程', '从基础训练到舞台演奏', Icons.music_note),
      ('单簧管课程', '气息、音色与演奏能力培养', Icons.graphic_eq),
      ('音乐素养课程', '聆听、节奏与综合音乐能力', Icons.auto_awesome),
      ('名家大师班', '与专业艺术家面对面交流学习', Icons.school),
    ].map((c) => Card(margin: const EdgeInsets.fromLTRB(20, 7, 20, 7), elevation: 0, color: Colors.white,
      child: ListTile(contentPadding: const EdgeInsets.all(14),
        leading: Container(width: 52, height: 52, decoration: BoxDecoration(color: const Color(0xFFF0E9DD), borderRadius: BorderRadius.circular(14)), child: Icon(c.$3, color: navy, size: 27)),
        title: Text(c.$1, style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text(c.$2)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CourseBookingPage(course: c.$1)))))),
  ]));
}

class CourseBookingPage extends StatefulWidget {
  final String course;
  const CourseBookingPage({super.key, required this.course});
  @override
  State<CourseBookingPage> createState() => _CourseBookingPageState();
}
class _CourseBookingPageState extends State<CourseBookingPage> {
  final name = TextEditingController(), phone = TextEditingController();
  String preference = '工作日';
  @override
  void dispose() { name.dispose(); phone.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('课程预约')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.course, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), const Text('欢迎预约课程体验。提交后，工作人员将与您联系确认时间及课程安排。', style: TextStyle(color: Colors.black54, height: 1.6)),
      const SizedBox(height: 22), TextField(controller: name, decoration: const InputDecoration(labelText: '学员姓名')),
      const SizedBox(height: 12), TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '联系电话')),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: preference, decoration: const InputDecoration(labelText: '方便上课时间'),
        items: ['工作日', '周末', '时间灵活'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
        onChanged: (v) => setState(() => preference = v ?? preference)),
      const SizedBox(height: 22),
      FilledButton(onPressed: () {
        if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写学员姓名和联系电话'))); return;
        }
        showDialog(context: context, builder: (_) => AlertDialog(title: const Text('预约信息已填写'),
          content: const Text('当前为交互原型，预约信息尚未发送至服务器。正式版接入后台后即可完成预约。'),
          actions: [TextButton(onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: const Text('完成'))]));
      }, child: const Padding(padding: EdgeInsets.all(14), child: Text('提交预约'))),
    ]));
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    const BrandHeader(title: '我的', subtitle: '登录后管理您的演出与课程'),
    Container(margin: const EdgeInsets.symmetric(horizontal: 20), padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        const CircleAvatar(radius: 27, backgroundColor: Color(0xFF40546C), child: Icon(Icons.person, color: Colors.white, size: 30)),
        const SizedBox(width: 13),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('欢迎来到莱茵艺术厅', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text('登录后查看订单、电子票与课程预约', style: TextStyle(color: Colors.white70, fontSize: 11)),
        ])),
        FilledButton.tonal(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage())), child: const Text('登录')),
      ])),
    const SizedBox(height: 18),
    _menu(Icons.confirmation_number_outlined, '我的演出订单', '查看购票记录'),
    _menu(Icons.qr_code_2, '我的电子票', '入场时出示二维码'),
    _menu(Icons.school_outlined, '我的课程预约', '查看预约进度'),
    _menu(Icons.support_agent, '联系客服', '咨询演出与课程'),
    _menu(Icons.settings_outlined, '设置与隐私', '账号及隐私管理'),
  ]));
  Widget _menu(IconData icon, String title, String subtitle) => Card(margin: const EdgeInsets.fromLTRB(20, 6, 20, 6), elevation: 0, color: Colors.white,
    child: ListTile(leading: Icon(icon, color: gold), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)), trailing: const Icon(Icons.chevron_right)));
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final phone = TextEditingController(), code = TextEditingController();
  @override
  void dispose() { phone.dispose(); code.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 35), const Icon(Icons.music_note, size: 58, color: gold), const SizedBox(height: 12),
      const Text('欢迎来到莱茵艺术厅', textAlign: TextAlign.center, style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), const Text('登录后享受便捷购票与课程预约服务', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 32),
      TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_android), hintText: '请输入手机号')),
      const SizedBox(height: 12), TextField(controller: code, keyboardType: TextInputType.number, decoration: const InputDecoration(prefixIcon: Icon(Icons.verified_user_outlined), hintText: '请输入短信验证码')),
      const SizedBox(height: 18),
      FilledButton(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('短信验证码服务尚未接入，当前为 UI 原型'))),
        child: const Padding(padding: EdgeInsets.all(13), child: Text('手机号登录'))),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('微信开放平台授权尚未接入，当前为 UI 原型'))),
        icon: const Icon(Icons.chat_bubble, color: Color(0xFF20A65A)), label: const Padding(padding: EdgeInsets.all(12), child: Text('微信登录'))),
      const SizedBox(height: 22),
      const Text('登录即表示您已阅读并同意《用户协议》和《隐私政策》', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.black45)),
    ]));
}
