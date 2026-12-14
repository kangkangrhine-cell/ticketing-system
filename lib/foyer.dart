part of 'main.dart';

const heading =
    TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: navy);
const muted = TextStyle(fontSize: 13, height: 1.55, color: Color(0xff606974));
String message(Object e) => e.toString().replaceFirst('Exception: ', '');
void notice(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool?> confirm(
        BuildContext ctx, String title, String body, String action) =>
    showDialog<bool>(
        context: ctx,
        builder: (c) => AlertDialog(
                title: Text(title),
                content: SingleChildScrollView(
                    child: Text(body, style: const TextStyle(height: 1.65))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('返回')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(action))
                ]));
Future<bool> loginIfNeeded(BuildContext c) async {
  if (Api.customerToken == null)
    await Navigator.push(
        c, MaterialPageRoute(builder: (_) => const PhoneLoginPage()));
  return c.mounted && Api.customerToken != null;
}

void openPage(BuildContext c, Widget page) async {
  if (await loginIfNeeded(c) && c.mounted)
    Navigator.push(c, MaterialPageRoute(builder: (_) => page));
}

String money(num v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String textOf(dynamic v, [String fallback = '']) =>
    v == null || v.toString().trim().isEmpty ? fallback : v.toString();
String orderStatusLabel(String status) => ({
      'pending_payment': Api.testMode ? '待测试出票' : '待支付',
      'paid': Api.testMode ? '已出测试票' : '已出票',
      'cancelled': '已取消',
      'expired': '已过期',
      'refunding': '退款处理中',
      'refunded': '已退款'
    }[status] ??
    status);
String dateOf(dynamic v) {
  final d = DateTime.tryParse('$v')?.toUtc().add(const Duration(hours: 8));
  if (d == null) return '时间待定';
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${d.year}.${pad(d.month)}.${pad(d.day)}  周${"一二三四五六日"[d.weekday - 1]}  ${pad(d.hour)}:${pad(d.minute)}';
}

class Score extends CustomPainter {
  final int style;
  const Score(this.style);
  @override
  bool shouldRepaint(Score old) => style != old.style;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final colors = [
      [
        const Color(0xff081930),
        const Color(0xff214675),
        const Color(0xffedce91)
      ],
      [
        const Color(0xff221638),
        const Color(0xff884059),
        const Color(0xffffbd8c)
      ],
      [
        const Color(0xff102f35),
        const Color(0xff16706c),
        const Color(0xfff2d79f)
      ],
      [
        const Color(0xff401b22),
        const Color(0xff934c41),
        const Color(0xffffdca0)
      ],
    ][style % 4];
    final r = Offset.zero & s;
    c.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
              center: const Alignment(.6, -.1),
              radius: .87,
              colors: [colors[1], colors[0]]).createShader(r));
    c.save();
    c.clipRect(r);
    final ink = colors[2], rng = math.Random(39 + style);
    final center = Offset(w * .80, h * .39);
    c.drawCircle(
        center,
        h * .40,
        Paint()
          ..shader = RadialGradient(colors: [
            ink.withValues(alpha: .17),
            ink.withValues(alpha: 0)
          ]).createShader(Rect.fromCircle(center: center, radius: h * .4)));
    for (int i = 0; i < 175; i++) {
      final point = Offset(rng.nextDouble() * w, rng.nextDouble() * h);
      c.drawCircle(point, .15 + rng.nextDouble() * .86,
          Paint()..color = ink.withValues(alpha: .1 + rng.nextDouble() * .62));
    }
    final m = math.min(w, h);
    for (int i = 0; i < 15; i++) {
      final radius = m * (.14 + .009 * i);
      c.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          -3.05 + i * .07,
          4.6 - i * .21,
          false,
          Paint()
            ..color = ink.withValues(alpha: .6 - i * .024)
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 0 ? 1.25 : .55);
    }
    for (int i = 0; i < 26; i++) {
      final f = i / 26;
      c.drawPath(
          Path()
            ..moveTo(-.05 * w, h * (.73 + f * .30))
            ..cubicTo(w * .26, h * (.45 + f * .47), w * .53,
                h * (1.52 - f * .57), w * 1.06, h * (.18 + f * .65)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = i % 6 == 0 ? 1.25 : .48
            ..color = ink.withValues(alpha: i % 6 == 0 ? 0.9 : .52));
    }
    for (final k in [
      center,
      Offset(w * .67, h * .76),
      Offset(w * .92, h * .16)
    ]) {
      final d = k == center ? m * .086 : m * .028;
      c.drawPath(
          Path()
            ..moveTo(k.dx - d, k.dy)
            ..quadraticBezierTo(k.dx, k.dy, k.dx, k.dy - d * 1.45)
            ..quadraticBezierTo(k.dx, k.dy, k.dx + d, k.dy)
            ..quadraticBezierTo(k.dx, k.dy, k.dx, k.dy + d * 1.45)
            ..quadraticBezierTo(k.dx, k.dy, k.dx - d, k.dy),
          Paint()..color = ink);
    }
    c.restore();
  }
}

class Artwork extends StatelessWidget {
  final ShowEvent event;
  final bool hero;
  const Artwork(this.event, {super.key, this.hero = false});
  @override
  Widget build(BuildContext context) {
    final style = (int.tryParse(event.id) ?? 1) - 1;
    final design = CustomPaint(
        painter: Score(style),
        child: hero
            ? null
            : Padding(
                padding: const EdgeInsets.all(9),
                child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                        event.title
                            .split(' · ')
                            .first
                            .characters
                            .take(5)
                            .join('\n'),
                        style: const TextStyle(
                            color: Color(0xffffe6bb),
                            height: 1.18,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)))));
    if (event.posterUrl.isEmpty) return design;
    return Image.network(event.posterUrl,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, __, ___) => design);
  }
}

class HomePage extends StatefulWidget {
  final VoidCallback shows, courses;
  const HomePage({super.key, required this.shows, required this.courses});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<RowData>> future = load();
  Future<List<RowData>> load() async => Api.rows(await Api.get('/api/events'));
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
          child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                const BrandHeader(title: '', subtitle: ''),
                FutureBuilder<List<RowData>>(
                    future: future,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting)
                        return const Padding(
                            padding: EdgeInsets.all(50),
                            child: Center(child: CircularProgressIndicator()));
                      if (snap.hasError)
                        return ErrorPanel(
                            message: message(snap.error!), retry: refresh);
                      final list = snap.data ?? [];
                      final first = list.isEmpty ? null : ShowEvent(list.first);
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (first != null)
                              Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18),
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(19),
                                      child: GestureDetector(
                                          onTap: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      EventDetailPage(
                                                          event: first))),
                                          child: Stack(children: [
                                            Positioned.fill(
                                                child:
                                                    Artwork(first, hero: true)),
                                            const Positioned.fill(
                                                child: DecoratedBox(
                                                    decoration: BoxDecoration(
                                                        gradient: LinearGradient(
                                                            begin: Alignment
                                                                .centerLeft,
                                                            end: Alignment
                                                                .centerRight,
                                                            colors: [
                                                  Color(0xe309182c),
                                                  Color(0x9909182c),
                                                  Colors.transparent
                                                ],
                                                            stops: [
                                                  0,
                                                  .51,
                                                  1
                                                ])))),
                                            Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        21, 24, 21, 25),
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      const Text(
                                                          '本期精选    /    ON STAGE',
                                                          style: TextStyle(
                                                              fontSize: 10,
                                                              color: Color(
                                                                  0xfff5d39b),
                                                              letterSpacing:
                                                                  1.7,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700)),
                                                      const SizedBox(
                                                          height: 21),
                                                      FractionallySizedBox(
                                                          widthFactor: .78,
                                                          child: Text(
                                                              first.title
                                                                  .replaceFirst(
                                                                      ' · ',
                                                                      '\n'),
                                                              maxLines: 3,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: const TextStyle(
                                                                  fontSize: 25,
                                                                  height: 1.26,
                                                                  color: Colors
                                                                      .white,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  letterSpacing:
                                                                      1))),
                                                      const SizedBox(height: 8),
                                                      Text(first.date,
                                                          style:
                                                              const TextStyle(
                                                                  fontSize: 13,
                                                                  color: Colors
                                                                      .white)),
                                                      const SizedBox(
                                                          height: 22),
                                                      Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      15,
                                                                  vertical: 9),
                                                          decoration: BoxDecoration(
                                                              color: const Color(
                                                                  0xfff1d5a2),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          32)),
                                                          child: const Text(
                                                              '查看演出   →',
                                                              style: TextStyle(
                                                                  color: navy,
                                                                  fontSize: 13,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700)))
                                                    ]))
                                          ])))),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 18, 10, 8),
                                child: Row(children: [
                                  shortcut(Icons.chair_outlined, '选座购票',
                                      widget.shows),
                                  shortcut(
                                      Icons.qr_code_2,
                                      '电子票夹',
                                      () => openPage(
                                          context, const MyTicketsPage())),
                                  shortcut(Icons.piano_outlined, '课程预约',
                                      widget.courses),
                                  shortcut(
                                      Icons.receipt_long_outlined,
                                      '我的订单',
                                      () => openPage(
                                          context, const MyOrdersPage()))
                                ])),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 14, 10, 0),
                                child: Row(children: [
                                  const Text('近期演出', style: heading),
                                  const Spacer(),
                                  TextButton(
                                      onPressed: widget.shows,
                                      child: const Text('全部演出  ›'))
                                ])),
                            if (first == null)
                              const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: Center(
                                      child: Text('暂无正在售票的演出', style: muted))),
                            for (final row in list.take(5))
                              EventCard(event: ShowEvent(row)),
                            const SizedBox(height: 28)
                          ]);
                    })
              ])));
  Widget shortcut(IconData icon, String label, VoidCallback tap) => Expanded(
      child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Icon(icon, color: navy, size: 26),
                const SizedBox(height: 7),
                Text(label,
                    style: const TextStyle(
                        color: navy, fontSize: 13, fontWeight: FontWeight.w500))
              ]))));
}
