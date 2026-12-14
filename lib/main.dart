import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() => runApp(const RhineApp());

const navy = Color(0xFF14263D);
const gold = Color(0xFFC6A46A);
const paper = Color(0xFFF7F5F1);
const defaultApi = 'http://192.168.31.20:4000';

class Api {
  static String baseUrl = defaultApi;
  static String? customerToken;
  static String? customerPhone;
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    baseUrl = _clean(p.getString('api_base_url') ?? defaultApi);
    customerToken = p.getString('customer_token');
    customerPhone = p.getString('customer_phone');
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
  static Future<void> saveCustomerSession(String token, String phone) async {
    final p = await SharedPreferences.getInstance();
    customerToken = token; customerPhone = phone;
    await p.setString('customer_token', token); await p.setString('customer_phone', phone);
  }
  static Future<void> clearCustomerSession() async {
    final p = await SharedPreferences.getInstance();
    customerToken = null; customerPhone = null;
    await p.remove('customer_token'); await p.remove('customer_phone');
  }
  static Map<String, String> get authHeaders => customerToken == null ? {} : {'Authorization': 'Bearer $customerToken'};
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
      final r = await http.get(_uri(path), headers: {'Accept': 'application/json', ...authHeaders}).timeout(const Duration(seconds: 15));
      return _decode(r);
    } catch (e) {
      throw Exception('连接 ' + _uri(path).toString() + ' 失败：' + e.toString());
    }
  }
  static Future<dynamic> post(String path, Map<String, dynamic> body) async {
    try {
      final r = await http.post(_uri(path), headers: {'Content-Type': 'application/json', 'Accept': 'application/json', ...authHeaders},
        body: jsonEncode(body)).timeout(const Duration(seconds: 15));
      return _decode(r);
    } catch (e) {
      throw Exception('提交失败：' + e.toString());
    }
  }
  static Future<dynamic> patch(String path, Map<String, dynamic> body) async {
    final r = await http.patch(_uri(path), headers: {'Content-Type':'application/json','Accept':'application/json',...authHeaders}, body: jsonEncode(body)).timeout(const Duration(seconds:15));
    return _decode(r);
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
    body: IndexedStack(index: index, children: const [HomePage(), ShowsPage(), CoursesPage(), ProfilePage()]),
    bottomNavigationBar: NavigationBar(selectedIndex: index,
      onDestinationSelected: (v) => setState(() => index = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '首页'),
        NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number), label: '演出购票'),
        NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: '艺术课程'),
        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '我的'),
      ]),
  );
}

class ShowsPage extends StatefulWidget {
  const ShowsPage({super.key});
  @override State<ShowsPage> createState()=>_ShowsPageState();
}
class _ShowsPageState extends State<ShowsPage>{
  late Future<List<Map<String,dynamic>>> future;
  final search=TextEditingController();
  String category='全部';
  @override void initState(){super.initState();future=load();}
  @override void dispose(){search.dispose();super.dispose();}
  Future<List<Map<String,dynamic>>> load()async=>Api.rows(await Api.get('/api/events'));
  Future<void> refresh()async{setState(()=>future=load());await future;}
  @override Widget build(BuildContext context)=>SafeArea(child:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snap){
    if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(snap.hasError)return ErrorPanel(message:snap.error.toString(),retry:refresh);
    final all=snap.data??[];
    final categories=['全部',...all.map((e)=>textOf(e['category'],'音乐会')).where((e)=>e.isNotEmpty).toSet().toList()..sort()];
    final q=search.text.trim().toLowerCase();
    final filtered=all.where((e){
      final title=textOf(e['title']).toLowerCase(),cat=textOf(e['category'],'音乐会');
      final matchesCategory=category=='全部'||category==cat;
      return matchesCategory&&(q.isEmpty||title.contains(q)||cat.toLowerCase().contains(q)||textOf(e['venue']).toLowerCase().contains(q));
    }).toList();
    return ListView(padding:EdgeInsets.zero,children:[
      const BrandHeader(title:'演出购票',subtitle:'发现精彩现场，选择心仪演出'),
      Padding(padding:const EdgeInsets.fromLTRB(20,0,20,14),child:TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(hintText:'搜索演出名称、类型或场馆',prefixIcon:const Icon(Icons.search,color:gold),suffixIcon:search.text.isEmpty?null:IconButton(onPressed:()=>setState(()=>search.clear()),icon:const Icon(Icons.close)),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
      SizedBox(height:44,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:20),children:categories.map((c)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(c),selected:category==c,onSelected:(_)=>setState(()=>category=c),selectedColor:navy,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==c?gold:navy,fontWeight:FontWeight.w600),side:BorderSide(color:category==c?navy:Colors.black12)))).toList())),
      const Padding(padding:EdgeInsets.fromLTRB(20,20,20,8),child:Text('全部演出',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold,color:navy))),
      if(filtered.isEmpty)const Padding(padding:EdgeInsets.all(36),child:Column(children:[Icon(Icons.event_busy_outlined,size:48,color:Colors.black26),SizedBox(height:12),Text('没有找到符合条件的演出',style:TextStyle(color:Colors.black54)),Text('试试更换关键词或分类',style:TextStyle(color:Colors.black38,fontSize:12))]))
      else ...filtered.map((e)=>EventCard(event:ShowEvent(e))),
      const SizedBox(height:24),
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
        Container(width: 42, height: 42, decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(13)),
          child: const Icon(Icons.music_note, color: gold, size: 26)),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('莱茵艺术厅', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy)),
          Text('RHINE ARTS HALL', style: TextStyle(fontSize: 9, letterSpacing: 2, color: Colors.black54)),
        ])),
        IconButton(tooltip:'我的订单',onPressed:()async{if(Api.customerToken==null){await Navigator.push(context,MaterialPageRoute(builder:(_)=>const PhoneLoginPage()));if(Api.customerToken==null)return;}if(context.mounted)Navigator.push(context,MaterialPageRoute(builder:(_)=>const MyOrdersPage()));},icon:const Icon(Icons.receipt_long_outlined,color:navy)),
      ]),
      const SizedBox(height: 22),
      Text(title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: navy)),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: Colors.black54, fontSize: 13)),
    ]),
  );
}
Widget _seatLegend(Color color,String label)=>Row(mainAxisSize:MainAxisSize.min,children:[Container(width:12,height:12,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(3))),const SizedBox(width:5),Text(label,style:const TextStyle(fontSize:11,color:Colors.black54))]);
String textOf(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();
String orderStatusLabel(String status)=>({'pending_payment':'待支付','paid':'已支付','cancelled':'已取消','expired':'已过期','refunded':'已退款'}[status]??status);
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
  String get posterUrl => textOf(data['poster_url'] ?? data['posterUrl']);
  String get date => dateOf(data['starts_at'] ?? data['startsAt']);
  String get price => '¥' + textOf(data['base_price'], '待定') + ' 起';
  String get ticketMode => textOf(data['ticket_mode'] ?? data['ticketMode'], 'both');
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
  const EventCard({super.key,required this.event});
  @override Widget build(BuildContext context)=>Card(
    margin:const EdgeInsets.fromLTRB(20,7,20,7),elevation:0,color:Colors.white,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18)),
    child:InkWell(borderRadius:BorderRadius.circular(18),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>EventDetailPage(event:event))),
      child:Padding(padding:const EdgeInsets.all(11),child:Row(children:[
        ClipRRect(borderRadius:BorderRadius.circular(13),child:SizedBox(width:104,height:116,child:event.posterUrl.isEmpty
          ?Container(decoration:const BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[navy,Color(0xFF405A76)])),child:const Center(child:Icon(Icons.music_note,color:gold,size:42)))
          :Image.network(event.posterUrl,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Container(color:navy,child:const Center(child:Icon(Icons.graphic_eq,color:gold,size:38)))))),
        const SizedBox(width:14),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(event.category,style:const TextStyle(color:Color(0xFF9B7B48),fontSize:11)),
          const SizedBox(height:5),Text(event.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15,color:navy)),
          const SizedBox(height:7),Row(children:[const Icon(Icons.calendar_today_outlined,size:12,color:Colors.black45),const SizedBox(width:5),Expanded(child:Text(event.date,style:const TextStyle(color:Colors.black54,fontSize:11)))]),
          const SizedBox(height:5),Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),const SizedBox(width:5),Expanded(child:Text(event.venue,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.black54,fontSize:11)))]),
          const SizedBox(height:8),Row(children:[Text(event.price,style:const TextStyle(color:Color(0xFFB45C48),fontWeight:FontWeight.bold)),const Spacer(),const Text('查看详情',style:TextStyle(color:navy,fontSize:11)),const Icon(Icons.chevron_right,size:16,color:navy)])
        ]))
      ]))),
  );
}
class EventDetailPage extends StatefulWidget {
  final ShowEvent event;
  const EventDetailPage({super.key, required this.event});
  @override State<EventDetailPage> createState() => _EventDetailPageState();
}
class _EventDetailPageState extends State<EventDetailPage> {
  late Future<List<Map<String,dynamic>>> tickets;
  late Future<List<Map<String,dynamic>>> seats;
  int? ticketTypeId; int quantity=1; final Set<int> selectedSeats={}; bool sending=false;
  @override void initState(){super.initState(); tickets=loadTickets(); seats=loadSeats();}
  Future<List<Map<String,dynamic>>> loadTickets() async => Api.rows(await Api.get('/api/ticketing/events/${widget.event.id}/ticket-types'));
  Future<List<Map<String,dynamic>>> loadSeats() async => Api.rows(await Api.get('/api/ticketing/events/${widget.event.id}/seats'));
  Future<void> order({bool bySeat=false}) async {
    if(Api.customerToken==null){await Navigator.push(context,MaterialPageRoute(builder:(_)=>const PhoneLoginPage())); if(!mounted||Api.customerToken==null)return;}
    final selectedTicket=(await tickets).where((t)=>textOf(t['id'])==textOf(ticketTypeId)).toList();
    final selected=selectedTicket.isEmpty?null:selectedTicket.first;
    final itemCount=bySeat?selectedSeats.length:quantity;
    final seatRows=bySeat?await seats:<Map<String,dynamic>>[];
    final unitPrice=bySeat?selectedSeats.fold<double>(0.0,(sum,id){
      final seat=seatRows.where((x)=>textOf(x['id'])==textOf(id)).toList();
      return sum+(seat.isEmpty?0.0:(double.tryParse(textOf(seat.first['price']))??0.0));
    }):(double.tryParse(textOf(selected?['price']))??0.0)*quantity;
    final confirmed=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
      title:const Text('确认购票信息'),
      content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.event.title,style:const TextStyle(fontWeight:FontWeight.bold)),
        const SizedBox(height:8),
        Text(bySeat?'选座数量：$itemCount':'票档：${textOf(selected?['name'],'未选择')}'),
        if(!bySeat)Text('购买数量：$itemCount'),
        Text('应付金额：¥${unitPrice.toStringAsFixed(2)}'),
        const SizedBox(height:8),
        const Text('确认后将锁定所选票档或座位，并进入微信支付/支付宝收银台。支付渠道需由场馆完成商户配置后才能正式收款。',style:TextStyle(fontSize:12,color:Colors.black54)),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('返回修改')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:const Text('确认创建订单'))],
    ));
    if(confirmed!=true||!mounted)return;
    setState(()=>sending=true);
    try {
      final body=<String,dynamic>{'eventId':int.tryParse(widget.event.id)??widget.event.id,'quantity':bySeat?selectedSeats.length:quantity};
      if(bySeat){body['seatIds']=selectedSeats.toList();}else{body['ticketTypeId']=ticketTypeId;}
      final result=await Api.post('/api/ticketing/orders',body); final data=result is Map?result['data']:null;
      if(!mounted)return;
      final orderId=textOf(data is Map?data['id']:null);
      if(orderId.isEmpty)throw Exception('订单创建成功，但未返回订单编号');
      if(mounted)await Navigator.push(context,MaterialPageRoute(builder:(_)=>PaymentPage(orderId:orderId,amount:textOf(data is Map?data['total_amount']:null))));
      if(mounted){setState(()=>tickets=loadTickets());}
    } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));} finally{if(mounted)setState(()=>sending=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('演出详情')),body:ListView(padding:const EdgeInsets.all(20),children:[
    ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 190,
        width: double.infinity,
        child: widget.event.posterUrl.isEmpty
            ? Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [navy, Color(0xFF65768A)]),
                ),
                child: const Center(child: Icon(Icons.graphic_eq, color: gold, size: 70)),
              )
            : Image.network(
                widget.event.posterUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: navy,
                  child: const Center(child: Icon(Icons.graphic_eq, color: gold, size: 70)),
                ),
              ),
      ),
    ),
    const SizedBox(height:16),Text(widget.event.title,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold,color:navy)),
    const SizedBox(height:8),Text(widget.event.date),Text(widget.event.venue),Text('票价 ${widget.event.price}'),
    const SizedBox(height:16),Text(widget.event.description),
    if(widget.event.ticketMode=='tiered'||widget.event.ticketMode=='both')...[
      const SizedBox(height:24),const Text('选择票档',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold,color:navy)),
      FutureBuilder<List<Map<String,dynamic>>>(future:tickets,builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Text('票档加载失败：${snap.error}');
        final list=snap.data??[]; if(list.isEmpty)return const Text('暂未配置可售票档，请联系工作人员。');
        return Column(children:list.map((t){final id=int.tryParse(textOf(t['id']))??0;final available=int.tryParse(textOf(t['available']))??0;final chosen=ticketTypeId==id;return Card(color:chosen?const Color(0xFFF2EBDD):Colors.white,elevation:0,child:ListTile(onTap:available>0?()=>setState(()=>ticketTypeId=id):null,leading:Icon(chosen?Icons.radio_button_checked:Icons.radio_button_unchecked,color:gold),title:Text(textOf(t['name'],'普通票')),subtitle:Text(available>0?'剩余 $available 张':'暂时售罄'),trailing:Text('¥${textOf(t['price'])}')));}).toList());
      }),
      Row(children:[const Expanded(child:Text('购买数量')),IconButton(onPressed:quantity>1?()=>setState(()=>quantity--):null,icon:const Icon(Icons.remove_circle_outline)),Text('$quantity'),IconButton(onPressed:quantity<8?()=>setState(()=>quantity++):null,icon:const Icon(Icons.add_circle_outline))]),
      FilledButton(onPressed:sending||ticketTypeId==null?null:()=>order(),style:FilledButton.styleFrom(backgroundColor:navy,foregroundColor:gold),child:Text(sending?'提交中…':'创建票档订单')),
    ],
    if(widget.event.ticketMode=='assigned_seat'||widget.event.ticketMode=='both')...[
      const SizedBox(height:24),const Text('选择座位',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold,color:navy)),
      const Text('绿色为可选座位，金色为已选座位，灰色为不可选座位。'),
      FutureBuilder<List<Map<String,dynamic>>>(future:seats,builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Text('座位读取失败：${snap.error}');
        final list=snap.data??[];
        if(list.isEmpty)return const Text('当前演出尚未配置座位，请联系工作人员。');
        final sections=<String,Map<String,List<Map<String,dynamic>>>>{};
        for(final seat in list){
          final section=textOf(seat['section_name'],'默认区域');
          final row=textOf(seat['row_label'],'');
          sections.putIfAbsent(section,()=>{});
          sections[section]!.putIfAbsent(row,()=>[]).add(seat);
        }
        final sectionNames=sections.keys.toList()..sort();
        final legend=Wrap(spacing:14,runSpacing:8,children:[
          _seatLegend(const Color(0xFFE8EFE9),'可选'),
          _seatLegend(gold,'已选'),
          _seatLegend(Colors.grey.shade300,'不可选'),
        ]);
        return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:navy,borderRadius:BorderRadius.circular(9)),child:const Text('舞 台',textAlign:TextAlign.center,style:TextStyle(color:gold,fontWeight:FontWeight.bold,letterSpacing:4))),
          const SizedBox(height:12),legend,const SizedBox(height:14),
          ...sectionNames.map((section)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(section,style:const TextStyle(color:navy,fontWeight:FontWeight.bold))),
            ...((sections[section]!.keys.toList()..sort()).map((row)=>Padding(padding:const EdgeInsets.only(bottom:7),child:Row(children:[
              SizedBox(width:28,child:Text(row,style:const TextStyle(fontSize:10,color:Colors.black54))),
              Expanded(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:sections[section]![row]!..sort((a,b)=>textOf(a['seat_label']).compareTo(textOf(b['seat_label']))),children:sections[section]![row]!.map((seat){
                final id=int.tryParse(textOf(seat['id']))??0;
                final status=textOf(seat['status']);
                final available=status=='available';
                final chosen=selectedSeats.contains(id);
                return Padding(padding:const EdgeInsets.only(right:5),child:InkWell(onTap:available?()=>setState(()=>chosen?selectedSeats.remove(id):selectedSeats.add(id)):null,child:Container(width:34,height:34,alignment:Alignment.center,decoration:BoxDecoration(color:chosen?gold:available?const Color(0xFFE8EFE9):Colors.grey.shade300,borderRadius:BorderRadius.circular(7),border:Border.all(color:chosen?navy:Colors.transparent)),child:Text(textOf(seat['seat_label'],textOf(seat['seat_code'])),style:const TextStyle(fontSize:9,color:navy,fontWeight:FontWeight.w600)))));
              }).toList()))),
            ]))))
          ])),
          const SizedBox(height:12),
          Text('已选 ${selectedSeats.length} 个座位（最多8个）',style:const TextStyle(color:navy,fontWeight:FontWeight.w600)),
          OutlinedButton(onPressed:sending||selectedSeats.isEmpty||selectedSeats.length>8?null:()=>order(bySeat:true),child:const Text('按所选座位创建订单')),
        ]);
      })
    ],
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
  final Map<String,dynamic> course;
  const CourseBookingPage({super.key,required this.course});
  @override State<CourseBookingPage> createState()=>_CourseBookingPageState();
}
class _CourseBookingPageState extends State<CourseBookingPage>{
  final name=TextEditingController(),phone=TextEditingController(),note=TextEditingController();
  bool sending=false;
  @override void initState(){super.initState();phone.text=Api.customerPhone??'';prefill();}
  Future<void> prefill()async{if(Api.customerToken==null)return;try{final r=await Api.get('/api/me');final d=r['data'];if(d is Map&&mounted){name.text=textOf(d['display_name']);if(phone.text.isEmpty)phone.text=textOf(d['phone']);}}catch(_){}}
  @override void dispose(){name.dispose();phone.dispose();note.dispose();super.dispose();}
  Future<void> submit()async{
    if(Api.customerToken==null){await Navigator.push(context,MaterialPageRoute(builder:(_)=>const PhoneLoginPage()));if(!mounted||Api.customerToken==null)return;phone.text=Api.customerPhone??'';return;}
    if(name.text.trim().isEmpty||!RegExp(r'^1[3-9]\d{9}$').hasMatch(phone.text.trim())){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('请填写学员姓名和正确的中国大陆手机号')));return;}
    setState(()=>sending=true);
    try{await Api.post('/api/courses/'+textOf(widget.course['id'])+'/bookings',{'contactName':name.text.trim(),'phone':phone.text.trim(),'note':note.text.trim()});if(!mounted)return;await showDialog(context:context,builder:(_)=>const AlertDialog(title:Text('预约已提交'),content:Text('预约已关联会员账户，可在「我的课程预约」中查看进度。')));if(mounted)Navigator.pop(context);}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('课程预约')),body:ListView(padding:const EdgeInsets.all(20),children:[
    Text(textOf(widget.course['title'],'艺术课程'),style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold,color:navy)),
    const SizedBox(height:8),Text(textOf(widget.course['description'],'欢迎预约课程体验。'),style:const TextStyle(color:Colors.black54,height:1.6)),
    const SizedBox(height:22),TextField(controller:name,decoration:const InputDecoration(labelText:'学员姓名')),
    const SizedBox(height:12),TextField(controller:phone,keyboardType:TextInputType.phone,maxLength:11,decoration:const InputDecoration(labelText:'联系电话')),
    const SizedBox(height:12),TextField(controller:note,maxLines:3,decoration:const InputDecoration(labelText:'备注（选填）')),
    const SizedBox(height:22),FilledButton(onPressed:sending?null:submit,child:Padding(padding:const EdgeInsets.all(14),child:Text(sending?'提交中…':'提交预约'))),
    if(Api.customerToken==null)const Padding(padding:EdgeInsets.only(top:10),child:Text('提交预约前需要先使用手机号登录。',style:TextStyle(color:Colors.black54,fontSize:12))),
  ]));
}
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override State<ProfilePage> createState()=>_ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage>{
  Future<Map<String,dynamic>>? profile;
  @override void initState(){super.initState();reload();}
  void reload(){profile=Api.customerToken==null?null:loadProfile();}
  Future<Map<String,dynamic>> loadProfile()async{final r=await Api.get('/api/me');return Map<String,dynamic>.from(r['data'] as Map);}
  Future<void> login()async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>const PhoneLoginPage()));if(mounted)setState(reload);}
  Future<void> signOut()async{
    final yes=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('退出登录'),content:const Text('退出后仍可浏览演出和课程，购票及查看电子票需要重新登录。'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('暂不退出')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('确认退出'))]));
    if(yes!=true)return;
    await Api.clearCustomerSession();if(mounted)setState(reload);
  }
  Future<void> edit()async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>const ProfileEditPage()));if(mounted)setState(reload);}
  Future<void> openLoginPage(Widget page)async{if(Api.customerToken==null)await login();if(mounted&&Api.customerToken!=null)Navigator.push(context,MaterialPageRoute(builder:(_)=>page));}
  @override Widget build(BuildContext context)=>SafeArea(child:ListView(padding:EdgeInsets.zero,children:[
    const BrandHeader(title:'我的',subtitle:'管理您的演出订单、电子票与课程预约'),
    Container(margin:const EdgeInsets.symmetric(horizontal:20),padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[navy,Color(0xFF304B68)]),borderRadius:BorderRadius.circular(20)),child:Row(children:[
      const CircleAvatar(radius:27,backgroundColor:Color(0xFF40546C),child:Icon(Icons.person,color:gold,size:30)),const SizedBox(width:13),
      Expanded(child:Api.customerToken==null?const Text('欢迎来到莱茵艺术厅',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)):FutureBuilder<Map<String,dynamic>>(future:profile,builder:(c,s)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(textOf(s.data?['display_name'],Api.customerPhone??'莱茵会员'),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),Text(Api.customerPhone??'',style:const TextStyle(color:Colors.white70,fontSize:11))]))),
      if(Api.customerToken==null)TextButton(onPressed:login,child:const Text('登录',style:TextStyle(color:gold)))else IconButton(onPressed:signOut,icon:const Icon(Icons.logout,color:Colors.white)),
    ])),
    const SizedBox(height:18),
    if(Api.customerToken!=null)menu(context,Icons.badge_outlined,'个人资料','编辑会员姓名',edit),
    menu(context,Icons.confirmation_number_outlined,'我的演出订单','查看购票记录',()=>openLoginPage(const MyOrdersPage())),
    menu(context,Icons.qr_code_2,'我的电子票','查看已出票的二维码',()=>openLoginPage(const MyTicketsPage())),
    menu(context,Icons.school_outlined,'我的课程预约','查看预约记录和处理状态',()=>openLoginPage(const MyCourseBookingsPage())),
    menu(context,Icons.settings_ethernet,'服务器连接设置','配置后台 API 并测试连接',()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const SettingsPage()))),
    menu(context,Icons.support_agent,'联系客服','咨询演出与课程',()=>showDialog(context:context,builder:(_)=>const AlertDialog(title:Text('联系客服'),content:Text('请通过莱茵艺术厅官方公众号或工作人员公布的联系方式咨询。')))),
  ]));
  Widget menu(BuildContext c,IconData i,String t,String sub,VoidCallback tap)=>Card(margin:const EdgeInsets.fromLTRB(20,6,20,6),elevation:0,color:Colors.white,child:ListTile(onTap:tap,leading:Icon(i,color:gold),title:Text(t,style:const TextStyle(fontWeight:FontWeight.w600,color:navy)),subtitle:Text(sub,style:const TextStyle(fontSize:11)),trailing:const Icon(Icons.chevron_right)));
}
class ProfileEditPage extends StatefulWidget{
  const ProfileEditPage({super.key});
  @override State<ProfileEditPage> createState()=>_ProfileEditPageState();
}
class _ProfileEditPageState extends State<ProfileEditPage>{
  final name=TextEditingController();bool loading=true,saving=false;String? error;
  @override void initState(){super.initState();load();}
  Future<void> load()async{try{final r=await Api.get('/api/me');name.text=textOf(r['data']?['display_name']);}catch(e){error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
  @override void dispose(){name.dispose();super.dispose();}
  Future<void> save()async{if(name.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('请填写会员姓名')));return;}setState(()=>saving=true);try{await Api.patch('/api/me',{'displayName':name.text.trim()});if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('个人资料已保存')));Navigator.pop(context);}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>saving=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('个人资料')),body:loading?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(20),children:[
    if(error!=null)Text(error!,style:const TextStyle(color:Colors.red)),
    TextField(controller:name,maxLength:100,decoration:const InputDecoration(labelText:'会员姓名',border:OutlineInputBorder())),
    const SizedBox(height:14),TextFormField(initialValue:Api.customerPhone??'',readOnly:true,decoration:const InputDecoration(labelText:'登录手机号',border:OutlineInputBorder(),helperText:'手机号由验证码登录绑定，暂不支持在此修改。')),
    const SizedBox(height:22),FilledButton(onPressed:saving?null:save,child:Text(saving?'保存中…':'保存资料')),
  ]));
}
class MyCourseBookingsPage extends StatefulWidget{
  const MyCourseBookingsPage({super.key});
  @override State<MyCourseBookingsPage> createState()=>_MyCourseBookingsPageState();
}
class _MyCourseBookingsPageState extends State<MyCourseBookingsPage>{
  late Future<List<Map<String,dynamic>>> future;
  bool cancelling=false;
  @override void initState(){super.initState();future=load();}
  Future<List<Map<String,dynamic>>> load()async=>Api.rows(await Api.get('/api/course-bookings'));
  Future<void> refresh()async{setState(()=>future=load());await future;}
  Future<void> cancel(Map<String,dynamic> b)async{
    final yes=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('取消课程预约'),content:const Text('确定取消这条尚未处理的预约吗？'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('返回')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('确认取消'))]));
    if(yes!=true)return;
    setState(()=>cancelling=true);
    try{await Api.post('/api/course-bookings/'+textOf(b['id'])+'/cancel',{});if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('预约已取消')));await refresh();}}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{if(mounted)setState(()=>cancelling=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('我的课程预约')),body:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snap){
    if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(snap.hasError)return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(snap.error.toString(),textAlign:TextAlign.center),TextButton(onPressed:refresh,child:const Text('重新加载'))])));
    final rows=snap.data??[];
    if(rows.isEmpty)return ListView(children:const [SizedBox(height:130),Center(child:Icon(Icons.school_outlined,size:48,color:Colors.black26)),SizedBox(height:10),Center(child:Text('暂无课程预约记录')),Center(child:Text('预约课程后，记录会显示在这里',style:TextStyle(color:Colors.black45,fontSize:12)))]);
    return ListView(padding:const EdgeInsets.all(16),children:rows.map((b){
      final status=textOf(b['status'],'pending'),label=status=='pending'?'待联系':status=='contacted'?'已联系':status=='cancelled'?'已取消':status;
      return Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(textOf(b['course_title'],'艺术课程'),style:const TextStyle(fontWeight:FontWeight.bold,color:navy,fontSize:16))),Text(label,style:const TextStyle(fontSize:11,color:navy))]),
        const SizedBox(height:8),Text('学员：'+textOf(b['contact_name'])),Text('联系电话：'+textOf(b['phone'])),Text('提交时间：'+dateOf(b['created_at']),style:const TextStyle(color:Colors.black54,fontSize:12)),
        if(textOf(b['note']).isNotEmpty)Text('备注：'+textOf(b['note'])),
        if(status=='pending')Align(alignment:Alignment.centerRight,child:TextButton(onPressed:cancelling?null:()=>cancel(b),child:Text(cancelling?'处理中…':'取消预约'))),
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
  String hint = '短信验证码服务尚未配置，接入短信服务商后即可使用。';
  @override
  void dispose() { resendTimer?.cancel(); phone.dispose(); code.dispose(); super.dispose(); }
  void startResendCountdown(){
    resendTimer?.cancel();
    setState(()=>resendSeconds=60);
    resendTimer=Timer.periodic(const Duration(seconds:1),(timer){
      if(!mounted){timer.cancel();return;}
      if(resendSeconds<=1){timer.cancel();setState(()=>resendSeconds=0);}
      else setState(()=>resendSeconds--);
    });
  }
  Future<void> sendCode() async {
    final p = phone.text.trim();
    if(!RegExp(r'^1[3-9]\d{9}$').hasMatch(p)) { setState(()=>hint='请输入正确的中国大陆手机号'); return; }
    setState(()=>sending=true);
    try { await Api.post('/api/auth/sms/send', {'phone':p}); if(mounted){setState(()=>hint='验证码已发送，请注意查收短信。');startResendCountdown();} }
    catch(e) { if(mounted) setState(()=>hint=e.toString().replaceFirst('Exception: ','')); }
    finally { if(mounted) setState(()=>sending=false); }
  }
  Future<void> verify() async {
    final p=phone.text.trim(), c=code.text.trim();
    if(!RegExp(r'^1[3-9]\d{9}$').hasMatch(p) || !RegExp(r'^\d{6}$').hasMatch(c)) { setState(()=>hint='请填写正确手机号和6位验证码'); return; }
    setState(()=>verifying=true);
    try {
      final result=await Api.post('/api/auth/sms/verify', {'phone':p,'code':c});
      final data=result is Map ? result['user'] : null;
      await Api.saveCustomerSession(textOf(result['token']), textOf(data is Map ? data['phone'] : p));
      if(mounted) Navigator.pop(context,true);
    } catch(e) { if(mounted) setState(()=>hint=e.toString().replaceFirst('Exception: ','')); }
    finally { if(mounted) setState(()=>verifying=false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: paper, appBar: AppBar(title: const Text('手机号登录')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 28),
      Container(width:64,height:64,decoration:BoxDecoration(color:navy,borderRadius:BorderRadius.circular(20)),child:const Icon(Icons.music_note,color:gold,size:38)),
      const SizedBox(height:22),
      const Text('欢迎来到莱茵艺术厅',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold,color:navy)),
      const SizedBox(height:8),
      const Text('使用手机号登录，管理您的演出订单与电子票。',style:TextStyle(color:Colors.black54)),
      const SizedBox(height:28),
      TextField(controller:phone,keyboardType:TextInputType.phone,textInputAction:TextInputAction.next,autofillHints:const [AutofillHints.telephoneNumber],maxLength:11,decoration:const InputDecoration(labelText:'中国大陆手机号',prefixText:'+86  ',border:OutlineInputBorder())),
      const SizedBox(height:12),
      Row(children:[Expanded(child:TextField(controller:code,keyboardType:TextInputType.number,textInputAction:TextInputAction.done,autofillHints:const [AutofillHints.oneTimeCode],maxLength:6,decoration:const InputDecoration(labelText:'短信验证码',border:OutlineInputBorder()))),const SizedBox(width:8),OutlinedButton(onPressed:sending||resendSeconds>0?null:sendCode,child:Text(sending?'发送中…':resendSeconds>0?'${resendSeconds}s 后重试':'获取验证码'))]),
      const SizedBox(height:8),
      Text(hint,style:const TextStyle(color:Colors.black54,fontSize:12)),
      const SizedBox(height:20),
      FilledButton(onPressed:verifying?null:verify,style:FilledButton.styleFrom(backgroundColor:navy,foregroundColor:gold,padding:const EdgeInsets.all(16)),child:Text(verifying?'登录中…':'登录 / 注册')),
      const SizedBox(height:14),
      const Text('登录即表示您同意平台用户协议及隐私政策。',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black45)),
    ]));
}
class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});
  @override State<MyOrdersPage> createState()=>_MyOrdersPageState();
}
class _MyOrdersPageState extends State<MyOrdersPage>{
  late Future<List<Map<String,dynamic>>> future;
  bool busy=false;
  @override void initState(){super.initState();future=load();}
  Future<List<Map<String,dynamic>>> load()async=>Api.rows(await Api.get('/api/ticketing/orders'));
  Future<void> refresh()async{setState(()=>future=load());await future;}
  Future<void> cancel(Map<String,dynamic> order)async{
    final id=textOf(order['id']);
    final yes=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(
      title:const Text('取消订单'),content:const Text('确定取消这笔未支付订单吗？取消后锁定的票档或座位将释放。'),
      actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('暂不取消')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('确认取消'))]));
    if(yes!=true)return;
    setState(()=>busy=true);
    try{await Api.post('/api/ticketing/orders/$id/cancel',{});if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('订单已取消')));await refresh();}}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('我的演出订单')),body:RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snap){
    if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(snap.hasError)return Center(child:Text(snap.error.toString()));
    final rows=snap.data??[];
    if(rows.isEmpty)return ListView(children:const [SizedBox(height:180),Center(child:Text('暂无演出订单'))]);
    return ListView(padding:const EdgeInsets.all(16),children:rows.map((o){
      final pending=textOf(o['status'])=='pending_payment';
      return Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:10),child:InkWell(borderRadius:BorderRadius.circular(12),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OrderDetailPage(orderId:textOf(o['id'])))),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(textOf(o['event_title'],'演出'),style:const TextStyle(fontWeight:FontWeight.bold,color:navy,fontSize:16)),
        const SizedBox(height:6),Text('订单号：'+textOf(o['order_no']),style:const TextStyle(fontSize:11,color:Colors.black54)),
        Text('状态：'+orderStatusLabel(textOf(o['status']))+'   金额：¥'+textOf(o['total_amount']),style:const TextStyle(fontSize:12)),
        if(pending)Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:busy?null:()=>cancel(o),child:const Text('取消订单',style:TextStyle(color:Colors.red))),FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PaymentPage(orderId:textOf(o['id']),amount:textOf(o['total_amount'])))),child:const Text('继续支付'))])
      ]))));
    }).toList());
  })));
}
class PaymentPage extends StatefulWidget {
  final String orderId;
  final String amount;
  const PaymentPage({super.key,required this.orderId,required this.amount});
  @override State<PaymentPage> createState()=>_PaymentPageState();
}
class _PaymentPageState extends State<PaymentPage>{
  String provider='wechat';
  String? qrCodeUrl;
  bool loading=false;
  String? error;
  String orderStatus='pending_payment';
  Timer? statusTimer;
  @override void initState(){super.initState();refreshStatus();}
  @override void dispose(){statusTimer?.cancel();super.dispose();}
  void beginStatusPolling(){statusTimer?.cancel();statusTimer=Timer.periodic(const Duration(seconds:5),(_)=>refreshStatus());}
  Future<void> startPayment()async{
    setState(()=>loading=true);
    try{
      final result=await Api.post('/api/ticketing/orders/${widget.orderId}/payments',{'provider':provider});
      final data=result is Map?result['data']:null;
      if(!mounted)return;
      setState(()=>qrCodeUrl=textOf(data is Map?data['qrCodeUrl']:null));
      if(qrCodeUrl!=null&&qrCodeUrl!.isNotEmpty)beginStatusPolling();
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> refreshStatus()async{
    try{
      final result=await Api.get('/api/ticketing/orders/${widget.orderId}');
      final data=result is Map?result['data']:null;
      if(!mounted)return;
      setState(()=>orderStatus=textOf(data is Map?data['status']:null,'pending_payment'));
      if(orderStatus!='pending_payment')statusTimer?.cancel();
      if(orderStatus=='paid')ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('支付成功，电子票已生成，请前往我的电子票查看。')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('订单支付')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:navy,borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('莱茵艺术厅 · 安全收银台',style:TextStyle(color:Colors.white70)),
        const SizedBox(height:10),Text('¥${widget.amount}',style:const TextStyle(color:gold,fontWeight:FontWeight.bold,fontSize:32)),
        const SizedBox(height:8),Text('订单号：${widget.orderId}',style:const TextStyle(color:Colors.white70,fontSize:11)),
      ])),
      const SizedBox(height:22),
      const Text('选择支付方式',style:TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:17)),
      const SizedBox(height:10),
      SegmentedButton<String>(segments:const [
        ButtonSegment(value:'wechat',label:Text('微信支付'),icon:Icon(Icons.chat_bubble_outline)),
        ButtonSegment(value:'alipay',label:Text('支付宝'),icon:Icon(Icons.account_balance_wallet_outlined)),
      ],selected:{provider},onSelectionChanged:orderStatus=='paid'?null:(v)=>setState((){provider=v.first;qrCodeUrl=null;error=null;})),
      const SizedBox(height:18),
      if(orderStatus=='paid')const Card(child:Padding(padding:EdgeInsets.all(20),child:Column(children:[Icon(Icons.check_circle,color:Colors.green,size:48),SizedBox(height:8),Text('支付成功，电子票已出票')]))),
      if(orderStatus=='expired'||orderStatus=='cancelled')const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('该订单已失效，请返回演出页面重新购票。',style:TextStyle(color:Colors.red))),
      if(orderStatus=='pending_payment')FilledButton(onPressed:loading?null:startPayment,style:FilledButton.styleFrom(backgroundColor:navy,foregroundColor:gold,padding:const EdgeInsets.all(15)),child:loading?const CircularProgressIndicator():Text(qrCodeUrl==null?'生成${provider=='wechat'?'微信':'支付宝'}付款码':'重新生成付款码')),
      if(error!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:const TextStyle(color:Colors.red))),
      if(qrCodeUrl!=null&&orderStatus=='pending_payment')Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(18),child:Column(children:[
        QrImageView(data:qrCodeUrl!,size:220,backgroundColor:Colors.white),
        const SizedBox(height:12),Text('请使用${provider=='wechat'?'微信':'支付宝'}扫描二维码完成付款',textAlign:TextAlign.center,style:const TextStyle(color:navy,fontWeight:FontWeight.w600)),
        const SizedBox(height:6),const Text('请勿向个人账户转账。支付完成后点击下方刷新状态。',style:TextStyle(color:Colors.black54,fontSize:12),textAlign:TextAlign.center),
      ]))),
      const SizedBox(height:18),
      OutlinedButton.icon(onPressed:refreshStatus,icon:const Icon(Icons.refresh),label:const Text('我已支付，刷新订单状态')),
      OutlinedButton(onPressed:()=>Navigator.pop(context),child:const Text('稍后支付')),
    ]),
  );
}

class OrderDetailPage extends StatefulWidget {
  final String orderId;
  const OrderDetailPage({super.key,required this.orderId});
  @override State<OrderDetailPage> createState()=>_OrderDetailPageState();
}
class _OrderDetailPageState extends State<OrderDetailPage>{
  late Future<Map<String,dynamic>> future;
  @override void initState(){super.initState();future=load();}
  Future<Map<String,dynamic>> load()async{
    final raw=await Api.get('/api/ticketing/orders/${widget.orderId}');
    if(raw is Map<String,dynamic> && raw['data'] is Map)return Map<String,dynamic>.from(raw['data'] as Map);
    if(raw is Map)return Map<String,dynamic>.from(raw);
    throw Exception('订单数据格式不正确');
  }
  Future<void> refresh()async{setState(()=>future=load());await future;}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('订单详情')),
    body:FutureBuilder<Map<String,dynamic>>(future:future,builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError)return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(snap.error.toString(),textAlign:TextAlign.center),TextButton(onPressed:refresh,child:const Text('重新加载'))])));
      final o=snap.data??{};
      final items=(o['items'] as List? ??const []).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList();
      final status=textOf(o['status']);
      final pending=status=='pending_payment';
      return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:navy,borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('订单状态',style:TextStyle(color:Colors.white70,fontSize:12)),
          const SizedBox(height:8),Text(orderStatusLabel(status),style:const TextStyle(color:gold,fontSize:22,fontWeight:FontWeight.bold)),
          const SizedBox(height:12),Text('¥${textOf(o['total_amount'])}',style:const TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.bold)),
        ])),
        const SizedBox(height:18),const Text('演出信息',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold,color:navy)),
        const SizedBox(height:8),Text(textOf(o['event_title'],'莱茵艺术厅演出'),style:const TextStyle(fontWeight:FontWeight.w600,fontSize:16)),
        Text('时间：${dateOf(o['starts_at'])}',style:const TextStyle(color:Colors.black54)),
        Text('场馆：${textOf(o['venue'],'莱茵艺术厅')}',style:const TextStyle(color:Colors.black54)),
        const SizedBox(height:18),const Text('票品明细',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold,color:navy)),
        ...items.map((it)=>Card(color:Colors.white,elevation:0,child:ListTile(title:Text(textOf(it['item_name'],'演出票')),subtitle:Text('数量：${textOf(it['quantity'])}'),trailing:Text('¥${textOf(it['unit_price'])}')))),
        const SizedBox(height:14),const Text('订单信息',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold,color:navy)),
        SelectableText('订单号：${textOf(o['order_no'])}'),
        Text('创建时间：${dateOf(o['created_at'])}'),
        if(pending)Padding(padding:const EdgeInsets.only(top:14),child:FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PaymentPage(orderId:widget.orderId,amount:textOf(o['total_amount'])))),child:const Text('继续支付'))),
      ]));
    }),
  );
}
class MyTicketsPage extends StatefulWidget {
  const MyTicketsPage({super.key});
  @override State<MyTicketsPage> createState()=>_MyTicketsPageState();
}
class _MyTicketsPageState extends State<MyTicketsPage>{
  late Future<List<Map<String,dynamic>>> future;
  @override void initState(){super.initState();future=load();}
  Future<List<Map<String,dynamic>>> load()async=>Api.rows(await Api.get('/api/ticketing/tickets'));
  Future<void> refresh()async{setState(()=>future=load());await future;}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('我的电子票')),
    body:Api.customerToken==null
      ? const Center(child:Text('请先登录后查看电子票'))
      : RefreshIndicator(onRefresh:refresh,child:FutureBuilder<List<Map<String,dynamic>>>(
        future:future,builder:(context,snap){
          if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
          if(snap.hasError)return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off_outlined,size:42,color:Colors.grey),const SizedBox(height:10),Text(snap.error.toString(),textAlign:TextAlign.center),TextButton(onPressed:refresh,child:const Text('重新加载'))])));
          final rows=snap.data??[];
          if(rows.isEmpty)return ListView(children:const [SizedBox(height:150),Icon(Icons.confirmation_number_outlined,size:56,color:gold),SizedBox(height:14),Center(child:Text('暂时没有电子票')),SizedBox(height:8),Center(child:Text('完成购票并支付后，电子票将在这里显示。',style:TextStyle(color:Colors.black54,fontSize:12)))]);
          return ListView(padding:const EdgeInsets.all(16),children:rows.map((t){
            final code=textOf(t['ticket_code']);
            final valid=textOf(t['status'])=='valid';
            return Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:14),child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.center,children:[
              Text(textOf(t['event_title'],'莱茵艺术厅演出'),style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:17)),
              const SizedBox(height:6),Text(textOf(t['item_name']),style:const TextStyle(color:Colors.black54)),
              const SizedBox(height:14),
              InkWell(borderRadius:BorderRadius.circular(12),onTap:()=>showDialog(context:context,builder:(_)=>Dialog(child:Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[
                Text(textOf(t['event_title'],'莱茵艺术厅演出'),textAlign:TextAlign.center,style:const TextStyle(color:navy,fontWeight:FontWeight.bold,fontSize:18)),
                const SizedBox(height:8),Text(textOf(t['item_name']),style:const TextStyle(color:Colors.black54)),
                const SizedBox(height:16),QrImageView(data:code,size:250,backgroundColor:Colors.white),
                const SizedBox(height:12),SelectableText(code,textAlign:TextAlign.center,style:const TextStyle(fontSize:11,color:Colors.black54)),
                const SizedBox(height:12),Text(valid?'待入场核验':'已使用 / 已失效',style:TextStyle(color:valid?Colors.green:Colors.grey,fontWeight:FontWeight.bold)),
                const SizedBox(height:14),SizedBox(width:double.infinity,child:OutlinedButton(onPressed:()=>Navigator.pop(context),child:const Text('关闭'))),
              ])))),child:QrImageView(data:code,size:176,backgroundColor:Colors.white)),
              const SizedBox(height:6),const Text('点击二维码可放大展示',style:TextStyle(fontSize:10,color:Colors.black38)),
              const SizedBox(height:8),SelectableText(code,style:const TextStyle(fontSize:11,color:Colors.black54)),
              const SizedBox(height:8),Text(valid?'待入场核验':'已使用 / 已失效',style:TextStyle(color:valid?Colors.green:Colors.grey,fontWeight:FontWeight.bold)),
              const SizedBox(height:5),Text('订单号：${textOf(t['order_no'])}',style:const TextStyle(fontSize:11,color:Colors.black45)),
              Text('演出时间：${dateOf(t['starts_at'])}',style:const TextStyle(fontSize:11,color:Colors.black45)),
              Text('演出地点：${textOf(t['venue'],'莱茵艺术厅')}',style:const TextStyle(fontSize:11,color:Colors.black45)),
            ])));
          }).toList());
        })),
  );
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
