part of 'main.dart';

int labelOrder(Object? a, Object? b) {
  final digits = RegExp(r'[0-9]+');
  String padded(Object? v) =>
      '$v'.replaceAllMapped(digits, (m) => m[0]!.padLeft(12, '0'));
  return padded(a).compareTo(padded(b));
}

class EventDetailPage extends StatefulWidget {
  final ShowEvent event;
  const EventDetailPage({super.key, required this.event});
  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  ShowEvent get event => widget.event;
  bool get hasTiers => event.ticketMode != 'assigned_seat';
  bool get hasSeats => event.ticketMode != 'tiered';
  late bool bySeat = hasSeats;
  bool busy = false, loading = true;
  String? error, requestId;
  List<RowData> tiers = [], seats = [];
  RowData? tier;
  int quantity = 1;
  final selected = <RowData>[];
  int get count => bySeat
      ? selected.length
      : tier == null
          ? 0
          : quantity;
  int get available => int.tryParse(textOf(tier?['available'])) ?? 0;
  int price(RowData? r) =>
      ((double.tryParse(textOf(r?['price'])) ?? 0) * 100).round();
  int get cents => bySeat
      ? selected.fold<int>(0, (a, s) => a + price(s))
      : price(tier) * quantity;
  String get total => '¥${money(cents / 100)}';
  @override
  void initState() {
    super.initState();
    load();
  }

  void reset() {
    tier = null;
    quantity = 1;
    selected.clear();
    requestId = null;
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      reset();
      error = null;
    });
    try {
      Future<List<RowData>> fetch(String path, bool enabled) async => enabled
          ? Api.rows(await Api.get('/api/ticketing/events/${event.id}/$path'))
          : <RowData>[];
      final lists = await Future.wait(
          [fetch('ticket-types', hasTiers), fetch('seats', hasSeats)]);
      tiers = lists[0];
      seats = lists[1];
      if (hasTiers && hasSeats && seats.isEmpty) bySeat = false;
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void change(VoidCallback fn) {
    if (!busy)
      setState(() {
        requestId = null;
        fn();
      });
  }

  void choose(RowData seat) {
    if (selected.length == 8 && !selected.contains(seat)) {
      notice(context, '每笔订单最多选择 8 个座位');
      return;
    }
    change(() {
      if (!selected.remove(seat)) selected.add(seat);
    });
  }

  Future<void> order() async {
    if (busy || count == 0) return;
    setState(() => busy = true);
    try {
      if (!await loginIfNeeded(context) || !mounted) return;
      final choice = bySeat
          ? selected.map((s) => s['seat_code']).join('、')
          : '${tier!['name']} × $quantity';
      final details = [
        event.title,
        event.date,
        event.venue,
        '',
        choice,
        '合计 $count 张    $total',
        '',
        Api.demo
            ? '本机体验，无需付款。体验票不能用于入场。'
            : Api.practice
                ? '订单会同步至电脑，测试不扣款，联调票不能入场。'
                : cents == 0
                    ? '免费票确认后将直接出票。'
                    : '提交后保留 15 分钟，超时将释放库存。'
      ].join('\n');
      if (await confirm(context, '确认购票信息', details, '确认订单') != true || !mounted)
        return;
      requestId ??= List.generate(
          16,
          (_) => math.Random.secure()
              .nextInt(256)
              .toRadixString(16)
              .padLeft(2, '0')).join();
      final r = await Api.post('/api/ticketing/orders', {
        'eventId': event.id,
        'quantity': count,
        'requestId': requestId,
        'expectedCents': cents,
        if (bySeat)
          'seatIds': selected.map((s) => int.parse(textOf(s['id']))).toList()
        else
          'ticketTypeId': tier!['id']
      });
      final o = r['data'] as Map;
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => PaymentPage(
                  orderId: textOf(o['id']),
                  amount: textOf(o['total_amount']))));
      if (mounted) await load();
    } catch (e) {
      if (!mounted) return;
      notice(context, message(e));
      if (['库存', '座位', '余票', '票价', '开售', '停售'].any(message(e).contains))
        await load();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(Api.testMode ? '演出详情 · ${Api.badge}' : '演出详情'),
          actions: [
            IconButton(
                tooltip: '刷新余票',
                onPressed: busy || loading ? null : load,
                icon: const Icon(Icons.refresh))
          ]),
      bottomNavigationBar: Material(
          color: Colors.white,
          child: SafeArea(
              top: false,
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  child: Row(children: [
                    Expanded(
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(
                              count == 0
                                  ? (bySeat ? '请选择座位' : '请选择票档')
                                  : '已选 $count 张',
                              style: muted),
                          Text(count == 0 ? event.price : total, style: heading)
                        ])),
                    FilledButton(
                        onPressed: busy || loading || count == 0 ? null : order,
                        child: Text(busy ? '处理中…' : '确认购票'))
                  ])))),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
          children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child:
                    SizedBox(height: 155, child: Artwork(event, hero: true))),
            const SizedBox(height: 18),
            Text(event.title, style: heading),
            const SizedBox(height: 8),
            Text(event.date,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: navy)),
            Text(event.venue, style: muted),
            const SizedBox(height: 12),
            Text(event.description, style: muted),
            const SizedBox(height: 18),
            if (loading)
              const Center(child: CircularProgressIndicator())
            else if (error != null)
              ErrorPanel(message: error!, retry: load)
            else ...[
              if (hasSeats && hasTiers)
                SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: true, label: Text('自主选座')),
                      ButtonSegment(value: false, label: Text('按票档购票'))
                    ],
                    selected: {bySeat},
                    onSelectionChanged: busy
                        ? null
                        : (v) => change(() {
                              reset();
                              bySeat = v.first;
                            }))
              else
                Text(bySeat ? '自主选座' : '选择票档', style: heading),
              const SizedBox(height: 18),
              if (bySeat) seatMap() else tierList(),
              const SizedBox(height: 16),
              Text(Api.testMode ? '示例场次与座位仅供体验。' : '每单限购 8 张，演出时间为北京时间。',
                  style: muted)
            ]
          ]));
  Widget tierList() => Column(children: [
        if (tiers.isEmpty) const Text('当前没有可售票档，请稍后再试。'),
        for (final t in tiers)
          Card(
              color: tier == t ? const Color(0xfff2e5ce) : Colors.white,
              elevation: 0,
              child: ListTile(
                  onTap: int.parse(textOf(t['available'])) <= 0
                      ? null
                      : () => change(() {
                            tier = t;
                            quantity = 1;
                          }),
                  leading: Icon(
                      tier == t
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: navy),
                  title: Text(textOf(t['name'])),
                  subtitle: Text(int.parse(textOf(t['available'])) <= 0
                      ? '已售罄'
                      : '余 ${t['available']} 张'),
                  trailing: Text('¥${money(price(t) / 100)}'))),
        if (tier != null)
          Row(children: [
            const Expanded(child: Text('购票数量')),
            IconButton(
                tooltip: '减少',
                onPressed: quantity > 1 ? () => change(() => quantity--) : null,
                icon: const Icon(Icons.remove_circle_outline)),
            Text('$quantity'),
            IconButton(
                tooltip: '增加',
                onPressed: quantity < math.min(8, available)
                    ? () => change(() => quantity++)
                    : null,
                icon: const Icon(Icons.add_circle_outline))
          ])
      ]);
  Widget seatMap() {
    if (seats.isEmpty) return const Text('当前没有可选座位。');
    final groups = <String, Map<String, List<RowData>>>{};
    for (final s in seats) {
      groups
          .putIfAbsent(textOf(s['section_name']), () => {})
          .putIfAbsent(textOf(s['row_label']), () => [])
          .add(s);
    }
    const free = Color(0xffd2e8df), unavailable = Color(0xffe0dfde);
    Widget legend(Color color, String label) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.chair_rounded, color: color, size: 19),
          Text(label, style: muted)
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
          padding: const EdgeInsets.all(8),
          margin: const EdgeInsets.symmetric(horizontal: 28),
          decoration: const BoxDecoration(
              color: navy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(30))),
          child: const Text('舞     台',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Color(0xffffdfa4), fontWeight: FontWeight.bold))),
      const SizedBox(height: 12),
      Wrap(alignment: WrapAlignment.center, spacing: 13, children: [
        legend(const Color(0xff83b6a3), '可选'),
        legend(gold, '已选'),
        legend(Colors.grey, '不可选')
      ]),
      const SizedBox(height: 8),
      const Text('左右滑动查看整排座位', textAlign: TextAlign.center, style: muted),
      for (final zone in groups.keys.toList()..sort(labelOrder)) ...[
        Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 7),
            child: Text(
                '$zone    ${groups[zone]!.values.expand((e) => e).map((s) => "¥${money(price(s) / 100)}").toSet().join(" / ")}',
                style:
                    const TextStyle(color: navy, fontWeight: FontWeight.bold))),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final row in groups[zone]!.keys.toList()..sort(labelOrder))
                Row(children: [
                  SizedBox(width: 39, child: Text(row, style: muted)),
                  for (final seat in groups[zone]![row]!
                    ..sort(
                        (a, b) => labelOrder(a['seat_label'], b['seat_label'])))
                    Builder(builder: (_) {
                      final chosen = selected.contains(seat),
                          ok = seat['status'] == 'available';
                      final label =
                          "${seat['seat_code']} ¥${money(price(seat) / 100)}";
                      return Semantics(
                          selected: chosen,
                          button: true,
                          label: label,
                          enabled: ok,
                          child: Tooltip(
                              message: label,
                              child: InkWell(
                                  onTap: ok ? () => choose(seat) : null,
                                  child: Container(
                                      margin: const EdgeInsets.all(2.5),
                                      width: 37,
                                      height: 37,
                                      padding: const EdgeInsets.all(3),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                          color: chosen
                                              ? gold
                                              : ok
                                                  ? free
                                                  : unavailable,
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                              textOf(seat['seat_label']),
                                              style: TextStyle(
                                                  color: ok
                                                      ? navy
                                                      : Colors.black38,
                                                  fontWeight:
                                                      FontWeight.w600)))))));
                    })
                ])
            ]))
      ],
      if (selected.isNotEmpty)
        Wrap(spacing: 6, children: [
          for (final seat in selected)
            InputChip(
                label:
                    Text('${seat['seat_code']}  ¥${money(price(seat) / 100)}'),
                onDeleted: () => choose(seat))
        ])
    ]);
  }
}
