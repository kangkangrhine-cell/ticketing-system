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
      FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
        OrderConfirmPage(event: widget.event, purchaseMode: mode, ticketTier: ticket))),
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
    _menu(context, Icons.confirmation_number_outlined, '我的演出订单', '查看购票记录', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersPage()))),
    _menu(context, Icons.qr_code_2, '我的电子票', '入场时出示电子票', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TicketPage()))),
    _menu(context, Icons.school_outlined, '我的课程预约', '查看预约进度', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CourseBookingsPage()))),
    _menu(context, Icons.support_agent, '联系客服', '咨询演出与课程', () => showDialog(context: context, builder: (_) => const AlertDialog(title: Text('联系莱茵艺术厅'), content: Text('客服联系方式将在正式上线前配置。')))),
    _menu(context, Icons.settings_outlined, '设置与隐私', '账号及隐私管理', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage()))),
  ]));
  Widget _menu(BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) => Card(margin: const EdgeInsets.fromLTRB(20, 6, 20, 6), elevation: 0, color: Colors.white,
    child: ListTile(onTap: onTap, leading: Icon(icon, color: gold), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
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


class OrderConfirmPage extends StatefulWidget {
  final ShowEvent event;
  final String purchaseMode, ticketTier;
  const OrderConfirmPage({super.key, required this.event, required this.purchaseMode, required this.ticketTier});
  @override
  State<OrderConfirmPage> createState() => _OrderConfirmPageState();
}
class _OrderConfirmPageState extends State<OrderConfirmPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  bool agreed = false;
  @override
  void dispose() { name.dispose(); phone.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('确认订单')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.event.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 8), Text(widget.event.date + ' · ' + widget.event.time),
          const SizedBox(height: 5), const Text('莱茵艺术厅'),
          const SizedBox(height: 12), Text('购票方式：' + widget.purchaseMode),
          if (widget.purchaseMode == '按票档购买') Text('票档：' + widget.ticketTier),
        ])),
      const SizedBox(height: 20), const Text('购票人信息', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 12), TextField(controller: name, decoration: const InputDecoration(labelText: '姓名')),
      const SizedBox(height: 12), TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '手机号')),
      const SizedBox(height: 16),
      CheckboxListTile(value: agreed, onChanged: (v) => setState(() => agreed = v ?? false), contentPadding: EdgeInsets.zero,
        title: const Text('我已阅读并同意购票须知', style: TextStyle(fontSize: 13))),
      const SizedBox(height: 18),
      const Text('金额以正式场次票价和库存为准。当前为 UI 流程演示，不会产生真实扣款。', style: TextStyle(color: Colors.black54, fontSize: 12)),
      const SizedBox(height: 12),
      FilledButton(onPressed: () {
        if (name.text.trim().isEmpty || phone.text.trim().isEmpty || !agreed) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写购票人信息并同意购票须知'))); return;
        }
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PaymentResultPage(event: widget.event, buyer: name.text.trim())));
      }, child: const Padding(padding: EdgeInsets.all(14), child: Text('提交订单（演示）'))),
    ]));
}

class PaymentResultPage extends StatelessWidget {
  final ShowEvent event;
  final String buyer;
  const PaymentResultPage({super.key, required this.event, required this.buyer});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('订单结果'), automaticallyImplyLeading: false),
    body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const CircleAvatar(radius: 38, backgroundColor: Color(0xFFE8F3E9), child: Icon(Icons.check, color: Colors.green, size: 42)),
      const SizedBox(height: 18), const Text('订单流程演示完成', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 10), Text(event.title, textAlign: TextAlign.center),
      const SizedBox(height: 8), Text('购票人：' + buyer),
      const SizedBox(height: 14), const Text('注意：此处未接入支付渠道，不代表真实支付成功，也未生成有效入场凭证。', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
      const SizedBox(height: 24), SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const TicketPage()), (r) => r.isFirst), child: const Text('查看电子票页面原型'))),
      TextButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: const Text('返回首页')),
    ]))));
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('我的演出订单')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('订单列表', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
          SizedBox(height: 8), Text('登录并接入正式订单服务后，这里将显示你的购票记录。', style: TextStyle(color: Colors.black54)),
          SizedBox(height: 12), Text('当前暂无真实订单数据。', style: TextStyle(color: Colors.black45, fontSize: 12)),
        ])),
    ]));
  }
}

class TicketPage extends StatelessWidget {
  const TicketPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('我的门票')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          const Row(children: [Icon(Icons.music_note, color: gold), SizedBox(width: 8), Text('莱茵艺术厅 · 电子票原型', style: TextStyle(fontWeight: FontWeight.bold, color: navy))]),
          const Divider(height: 28),
          const Text('暂无已支付的有效门票', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 12),
          Container(width: 190, height: 190, decoration: BoxDecoration(border: Border.all(color: Colors.black12), borderRadius: BorderRadius.circular(12)),
            child: const Center(child: Icon(Icons.qr_code_2, size: 150, color: Colors.black26))),
          const SizedBox(height: 10),
          const Text('二维码示意图 · 不可用于入场核销', style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 8), const Text('真实电子票将在支付成功后由服务器生成唯一核销码。', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
        ])),
    ]));
  }
}

class CourseBookingsPage extends StatelessWidget {
  const CourseBookingsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('我的课程预约')),
    body: const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('登录并连接课程预约后台后，这里将展示预约记录与处理进度。', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)))));
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('设置与隐私')),
    body: ListView(children: const [
      ListTile(leading: Icon(Icons.privacy_tip_outlined), title: Text('隐私政策')),
      ListTile(leading: Icon(Icons.description_outlined), title: Text('用户协议')),
      ListTile(leading: Icon(Icons.delete_outline), title: Text('账号注销'), subtitle: Text('正式上线后提供账号注销申请入口')),
      ListTile(leading: Icon(Icons.info_outline), title: Text('关于莱茵艺术厅'), subtitle: Text('官方演出与艺术课程服务')),
    ]));
}
