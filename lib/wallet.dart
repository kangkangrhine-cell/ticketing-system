part of 'main.dart';

class PaymentPage extends StatefulWidget {
  final String orderId, amount;
  const PaymentPage({super.key, required this.orderId, required this.amount});
  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  Timer? timer;
  RowData? order;
  String? error, qr;
  String provider = 'wechat';
  bool busy = false, checking = false;
  String get path => '/api/ticketing/orders/${widget.orderId}';
  String get status => textOf(order?['status']);
  int get remaining =>
      math.max(
          0,
          (DateTime.tryParse(textOf(order?['expires_at']))
                      ?.difference(DateTime.now())
                      .inMilliseconds ??
                  0) +
              999) ~/
      1000;
  bool get pending => status == 'pending_payment' && remaining > 0;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || status != 'pending_payment') return;
      setState(() {});
      if (!busy &&
          (remaining == 0 && t.tick % 3 == 0 || qr != null && t.tick % 5 == 0))
        refresh();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (checking) return;
    checking = true;
    try {
      final result = await Api.get(path);
      if (mounted)
        setState(() {
          order = RowData.from(result['data']);
          error = null;
          if (!pending) qr = null;
        });
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      checking = false;
    }
  }

  Future<void> act(String action) async {
    if (busy || !pending || checking) return;
    if (action == 'cancel' &&
        await confirm(context, '取消订单？', '所选座位或票档将立即释放。', '确认取消') != true)
      return;
    if (!mounted || !pending) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final d = (await Api.post('$path/$action',
          action == 'payments' ? {'provider': provider} : {}))['data'];
      if (!mounted) return;
      if (action == 'payments') {
        final url = textOf(d['qrCodeUrl']);
        if (url.isEmpty) throw Exception('支付渠道未返回付款码');
        if (pending) setState(() => qr = url);
      } else {
        await refresh();
      }
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seconds = remaining;
    final channels = order?['channels'] as List?;
    final enabled = channels == null || channels.contains(provider);
    return Scaffold(
        appBar: AppBar(title: Text(Api.testMode ? Api.badge : '订单结算')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: navy, borderRadius: BorderRadius.circular(18)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(textOf(order?['event_title'], '莱茵艺术厅'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Text('¥${textOf(order?['total_amount'], widget.amount)}',
                        style: const TextStyle(
                            color: Color(0xffffdda3),
                            fontSize: 32,
                            fontWeight: FontWeight.bold)),
                    if (order != null)
                      SelectableText(textOf(order?['order_no']),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 10),
                    Text(
                        pending
                            ? '剩余保留时间   ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'
                            : status == 'pending_payment'
                                ? '已到截止时间，请刷新状态'
                                : orderStatusLabel(status),
                        style: const TextStyle(color: Colors.white))
                  ])),
          const SizedBox(height: 14),
          if (order == null && error == null)
            const Center(child: CircularProgressIndicator()),
          for (final line in order?['items'] ?? [])
            Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                    "${line['item_name']} × ${line['quantity']}    ¥${line['unit_price']} / 张",
                    style: muted)),
          if (Api.practice)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('电脑联调 · 不收款，测试票仅供本次联调核销',
                    style: TextStyle(
                        color: Color(0xff895326),
                        fontWeight: FontWeight.w600))),
          if (Api.demo)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('本机体验 · 不会扣款，体验票不能入场',
                    style: TextStyle(
                        color: Color(0xff895326),
                        fontWeight: FontWeight.w600))),
          if (status == 'paid') ...[
            const SizedBox(height: 20),
            const Icon(Icons.check_circle_outline_rounded,
                color: Color(0xff287357), size: 55),
            const SizedBox(height: 15),
            FilledButton(
                onPressed: () => openPage(context,
                    MyTicketsPage(orderNo: textOf(order?['order_no']))),
                child: const Text('查看本单电子票'))
          ],
          if (pending) ...[
            if (!Api.testMode) ...[
              const SizedBox(height: 16),
              SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'wechat', label: Text('微信支付')),
                    ButtonSegment(value: 'alipay', label: Text('支付宝'))
                  ],
                  selected: {provider},
                  onSelectionChanged: busy
                      ? null
                      : (v) => setState(() {
                            provider = v.first;
                            qr = null;
                            error = null;
                          })),
              const SizedBox(height: 12),
              if (!enabled)
                const Text('场馆暂未开通此支付方式。订单到期后自动释放，也可现在取消。', style: muted),
            ],
            if (Api.testMode || enabled)
              FilledButton(
                  onPressed: busy
                      ? null
                      : () => act(Api.demo
                          ? 'rehearse'
                          : Api.practice
                              ? 'practice-issue'
                              : 'payments'),
                  child: Text(busy
                      ? '处理中…'
                      : Api.demo
                          ? '生成体验票'
                          : Api.practice
                              ? '生成联调票'
                              : '生成付款码')),
            if (qr != null && !Api.testMode)
              Card(
                  color: Colors.white,
                  child: Column(children: [
                    QrImageView(
                        data: qr!, size: 230, backgroundColor: Colors.white),
                    Text(provider == 'wechat' ? '请使用微信扫码支付' : '请使用支付宝扫码支付')
                  ])),
            TextButton(
                onPressed: busy ? null : () => act('cancel'),
                child: const Text('取消订单'))
          ],
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
          if (status != 'paid')
            OutlinedButton.icon(
                onPressed: busy ? null : refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('刷新订单状态')),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(pending ? '稍后处理' : '返回'))
        ]));
  }
}

class MyTicketsPage extends StatefulWidget {
  final String? orderNo;
  const MyTicketsPage({super.key, this.orderNo});
  @override
  State<MyTicketsPage> createState() => _MyTicketsPageState();
}

class _MyTicketsPageState extends State<MyTicketsPage> {
  late Future<List<RowData>> future = load();
  Timer? watch;
  bool polling = false;
  @override
  void initState() {
    super.initState();
    if (Api.practice)
      watch = Timer.periodic(const Duration(seconds: 5), (_) async {
        if (!mounted ||
            polling ||
            ModalRoute.of(context)?.isCurrent != true ||
            WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
          return;
        polling = true;
        final active = future;
        try {
          final before = await active, after = await load();
          if (mounted &&
              active == future &&
              jsonEncode(before) != jsonEncode(after)) {
            setState(() {
              future = Future.value(after);
            });
          }
        } catch (_) {
          if (mounted && Api.customerToken == null) {
            watch?.cancel();
            await refresh();
          }
        } finally {
          polling = false;
        }
      });
  }

  @override
  void dispose() {
    watch?.cancel();
    super.dispose();
  }

  Future<List<RowData>> load() async {
    final rows = Api.rows(await Api.get('/api/ticketing/tickets'));
    return rows
        .where((e) => widget.orderNo == null || widget.orderNo == e['order_no'])
        .toList();
  }

  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {}
  }

  Future<void> use(String code) async {
    if (!Api.demo ||
        await confirm(context, '模拟入场核销', '将把这张体验票标记为已使用。', '模拟核销') != true)
      return;
    try {
      await Api.post('/local/use', {'code': code});
      if (mounted) await refresh();
    } catch (e) {
      if (mounted) notice(context, message(e));
    }
  }

  void enlarge(RowData item, String code) async {
    await showDialog(
        context: context,
        builder: (ctx) => Dialog(
            backgroundColor: Colors.white,
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(textOf(item['event_title']),
                      style: heading, textAlign: TextAlign.center),
                  Text(textOf(item['item_name'])),
                  QrImageView(
                      data: code, size: 260, backgroundColor: Colors.white),
                  if (Api.practice)
                    const Text('联调票 · 不可入场',
                        style: TextStyle(color: Colors.red)),
                  if (Api.demo)
                    const Text('体验票 · 不可入场',
                        style: TextStyle(color: Colors.red)),
                  SelectableText(code,
                      textAlign: TextAlign.center, style: muted),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('关闭'))
                ]))));
    if (mounted) await refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(Api.demo
              ? '体验票夹'
              : Api.practice
                  ? '联调票夹'
                  : '我的电子票'),
          actions: [
            IconButton(
                onPressed: refresh,
                icon: const Icon(Icons.refresh),
                tooltip: '刷新票夹')
          ]),
      body: RefreshIndicator(
          onRefresh: refresh,
          child: FutureBuilder<List<RowData>>(
              future: future,
              builder: (c, s) {
                if (s.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                if (s.hasError)
                  return ErrorPanel(message: message(s.error!), retry: refresh);
                final list = s.data ?? [];
                return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (list.isEmpty)
                        const Padding(
                            padding: EdgeInsets.only(top: 100),
                            child: Center(
                                child: Text('暂无电子票，出票后可在这里查看', style: muted))),
                      for (final t in list) ticket(t)
                    ]);
              })));
  Widget ticket(RowData t) {
    final code = textOf(t['ticket_code']);
    final valid = t['status'] == 'valid' && code.isNotEmpty;
    return Card(
        color: Colors.white,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 18),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
              color: navy,
              padding: const EdgeInsets.all(19),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(textOf(t['event_title']),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 7),
                    Text(dateOf(t['starts_at']),
                        style: const TextStyle(color: Colors.white)),
                    Text(textOf(t['venue']),
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 12),
                    Text(textOf(t['item_name']),
                        style: const TextStyle(
                            color: Color(0xffffdfa2),
                            fontSize: 17,
                            fontWeight: FontWeight.bold))
                  ])),
          Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                if (Api.practice)
                  const Text('联调票 · 仅限电脑测试',
                      style: TextStyle(
                          color: Color(0xffa44737),
                          fontWeight: FontWeight.w700)),
                if (Api.demo)
                  const Text('体验票 · 不可入场',
                      style: TextStyle(
                          color: Color(0xffa44737),
                          fontWeight: FontWeight.w700)),
                if (valid) ...[
                  if (Api.practice)
                    TextButton.icon(
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('复制联调票码'),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: code));
                          if (mounted) notice(context, '票码已复制，可在电脑订单管理中核销');
                        }),
                  InkWell(
                      onTap: () => enlarge(t, code),
                      child: QrImageView(
                          data: code,
                          size: 186,
                          backgroundColor: Colors.white)),
                  const Text('点击放大二维码', style: muted),
                  SelectableText(code,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: navy, fontSize: 11)),
                  if (Api.demo)
                    TextButton(
                        onPressed: () => use(code), child: const Text('模拟入场'))
                ] else
                  Text(
                      t['status'] == 'used'
                          ? '已核销 · ${dateOf(t['used_at'])}'
                          : '已失效',
                      style: muted),
                const Divider(),
                Text('订单号  ${t['order_no']}', style: muted)
              ]))
        ]));
  }
}
