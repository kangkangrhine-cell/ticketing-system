part of 'main.dart';

class Api {
  static String baseUrl = '', lastServer = '';
  static bool get demo => baseUrl.isEmpty;
  static bool practice = false;
  static bool get testMode => demo || practice;
  static String get badge => demo
      ? '本机体验'
      : practice
          ? '电脑联调'
          : '剧院后台';

  static String? customerToken, customerPhone;
  static final changes = ValueNotifier<int>(0);
  static const vault = FlutterSecureStorage();
  static late SharedPreferences prefs;
  static Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    Rehearsal.open(prefs);
    lastServer = prefs.getString('last_server') ?? '';
    baseUrl = prefs.getString('api_base_url') ??
        const String.fromEnvironment('API_BASE_URL');
    practice = !demo && prefs.getString('lab_server') == baseUrl;
    customerPhone = customerToken = null;
    // Do not carry legacy plaintext credentials into this build.
    await prefs.remove('customer_token');
    await prefs.remove('customer_phone');
    if (demo) {
      if (prefs.getBool('preview_signed_in') == true) {
        customerToken = Rehearsal.session;
        customerPhone = Rehearsal.phone;
      }
    } else {
      try {
        baseUrl = normalize(baseUrl);
        final session = jsonDecode(await vault.read(key: 'audience') ?? '{}');
        if (session['host'] == baseUrl) {
          customerToken = session['token'];
          customerPhone = session['phone'];
        }
      } catch (_) {
        customerPhone = customerToken = null;
      }
    }
  }

  static String normalize(String v) {
    final u = Uri.tryParse(v
        .trim()
        .replaceFirst(RegExp(r'/+$'), '')
        .replaceFirst(RegExp(r'/api$', caseSensitive: false), ''));
    if (u == null ||
        !u.hasAuthority ||
        u.host.isEmpty ||
        u.userInfo != '' ||
        u.hasQuery ||
        u.hasFragment ||
        u.path.isNotEmpty ||
        !['http', 'https'].contains(u.scheme) ||
        u.port < 1 ||
        u.port > 65535) {
      throw Exception('请填写完整的服务器地址，例如 https://example.com');
    }
    if (u.scheme == 'http' &&
        !RegExp(r'^(localhost|127\.0\.0\.1|10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+)$')
            .hasMatch(u.host)) {
      throw Exception('公网服务器请使用 HTTPS 地址');
    }
    return u.origin;
  }

  static Future<void> switchTo(String address) async {
    final target = address.isEmpty ? '' : normalize(address);
    bool lab = false;
    if (target.isNotEmpty) {
      final r = await _remote('GET', target, '/api/health', null, null);
      if (r['ok'] != true ||
          r['database'] != 'connected' ||
          r['service'] != 'rhine-arts-hall-api')
        throw Exception('未连接到莱茵艺术厅数据库，已保留原设置');
      lab = r['mode'] == 'practice';
      lastServer = target;
      await prefs.setString('last_server', target);
    }
    if (target == baseUrl && lab == practice) return;
    await clearCustomerSession();
    await prefs.setString('api_base_url', target);
    await prefs.setString('lab_server', lab ? target : '');
    practice = lab;
    baseUrl = target;
    changes.value++;
  }

  static String pairingAddress(String raw) {
    var address = raw.trim();
    if (address.isEmpty) throw Exception('请输入电脑网页显示的地址');
    if (!address.contains('://')) {
      if (!address.contains(':')) address += ':4180';
      address = 'http://$address';
    }
    final host = normalize(address);
    final u = Uri.parse(host);
    if (u.scheme != 'http' ||
        u.port != 4180 ||
        u.host.split('.').any((part) => (int.tryParse(part) ?? 256) > 255)) {
      throw Exception('请使用电脑联调页显示的局域网地址和端口 4180');
    }
    return host;
  }

  static Future<void> pair(String address, String code) async {
    final host = pairingAddress(address);
    if (!RegExp(r'^\d{8}$').hasMatch(code)) throw Exception('请输入网页生成的 8 位配对码');
    final health = await _remote('GET', host, '/api/health', null, null);
    if (health['service'] != 'rhine-arts-hall-api' ||
        health['mode'] != 'practice' ||
        health['database'] != 'connected') throw Exception('请确认电脑已启动新版联调包');
    final r =
        await _remote('POST', host, '/api/auth/pair', {'code': code}, null);
    if (r['mode'] != 'practice' ||
        r['token'] is! String ||
        r['user']?['phone'] is! String) throw Exception('电脑未返回有效的联调身份');
    // Only retire an existing session after a successful pairing.
    final token = r['token'] as String, phone = r['user']['phone'] as String;
    await vault.write(
        key: 'audience',
        value: jsonEncode({'host': host, 'token': token, 'phone': phone}));
    await prefs.remove('preview_signed_in');
    await prefs.setString('practice_recent', host);
    await prefs.setString('lab_server', host);
    await prefs.setString('api_base_url', host);
    baseUrl = host;
    practice = true;
    customerToken = token;
    customerPhone = phone;
    changes.value++;
  }

  static Future<void> saveCustomerSession(String token, String phone) async {
    if (token.isEmpty || phone.isEmpty) throw Exception('登录凭证不完整，请重试');
    if (demo) {
      await prefs.setBool('preview_signed_in', true);
    } else {
      await vault.write(
          key: 'audience',
          value: jsonEncode({'host': baseUrl, 'token': token, 'phone': phone}));
    }
    customerToken = token;
    customerPhone = phone;
    changes.value++;
  }

  static Future<void> clearCustomerSession() async {
    customerToken = customerPhone = null;
    if (!demo) {
      await vault.delete(key: 'audience');
    }
    await prefs.remove('preview_signed_in');
    changes.value++;
  }

  static Future<dynamic> _remote(String method, String host, String path,
      RowData? body, String? token) async {
    final client = http.Client();
    try {
      final req = http.Request(method, Uri.parse(normalize(host) + path))
        ..followRedirects = false;
      req.headers['Accept'] = 'application/json';
      if (body != null) {
        req.headers['Content-Type'] = 'application/json; charset=utf-8';
        req.body = jsonEncode(body);
      }
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      final response = await client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 401 &&
          token != null &&
          token == customerToken &&
          host == baseUrl) {
        await clearCustomerSession();
        throw Exception('登录已过期，请重新登录');
      }
      if (response.statusCode == 429) throw Exception('操作过于频繁，请稍后再试');
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) throw const FormatException();
      if (response.statusCode < 200 || response.statusCode >= 300)
        throw Exception(data['error'] ?? '服务暂时不可用，请稍后重试');
      return data;
    } on TimeoutException {
      throw Exception(
          method == 'GET' ? '服务器响应超时，请检查网络后重试' : '请求超时，请先查看记录再决定是否重试');
    } on http.ClientException {
      throw Exception('无法连接剧院，请检查网络或服务器地址');
    } on FormatException {
      throw Exception('服务器返回了无法识别的数据，请核对地址');
    } finally {
      client.close();
    }
  }

  static Future<dynamic> _request(String method, String path, [RowData? body]) {
    final public = path == '/api/events' ||
        path == '/api/courses' ||
        path.startsWith('/api/ticketing/events/') ||
        path.startsWith('/api/auth/');
    if (!public && customerToken == null) throw Exception('请重新登录');
    if (demo) return Rehearsal.request(path, body);
    if (!practice && path.endsWith('/practice-issue'))
      throw Exception('正式后台不能使用联调出票');
    if (practice && path.endsWith('/payments')) throw Exception('联调不能支付');
    if (path.startsWith('/local/') || path.endsWith('/rehearse'))
      throw Exception('仅限本机体验');
    return _remote(method, baseUrl, path, body, public ? null : customerToken);
  }

  static Future<dynamic> get(String path) async => _request('GET', path);
  static Future<dynamic> post(String path, RowData body) async =>
      _request('POST', path, body);
  static Future<dynamic> patch(String path, RowData body) async =>
      _request('PATCH', path, body);
  static List<RowData> rows(dynamic response) {
    if (response is! Map || response['data'] is! List)
      throw Exception('列表格式异常，请重试');
    return (response['data'] as List)
        .map((e) => RowData.from(e as Map))
        .toList();
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final controller =
      TextEditingController(text: Api.testMode ? Api.lastServer : Api.baseUrl);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> connect(bool local) async {
    if (!local && controller.text.trim().isEmpty) {
      setState(() => error = '请填写剧院后台地址');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.switchTo(local ? '' : controller.text);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainShell()), (_) => false);
      notice(
          context,
          local
              ? '已切换到本机体验'
              : Api.practice
                  ? '已连接电脑，请生成配对码登录'
                  : '剧院服务器连接成功');
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (await confirm(context, '清空本机体验记录？', '将清除这台设备上的体验订单、票夹和课程预约。剧院后台数据不受影响。',
            '清空记录') !=
        true) return;
    await Rehearsal.reset();
    await Api.clearCustomerSession();
    if (mounted) await connect(true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('服务器连接设置')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('当前 · ${Api.badge}', style: heading),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            onPressed: busy ? null : () => openPairing(context),
            icon: const Icon(Icons.devices),
            label: const Text('连接电脑联调')),
        const SizedBox(height: 12),
        const Text('切换数据来源后需重新登录。体验订单只保存在本机，无法在场馆核销。'),
        const SizedBox(height: 26),
        TextField(
            controller: controller,
            enabled: !busy,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
                labelText: '剧院 API 地址',
                hintText: 'https://example.com',
                border: OutlineInputBorder())),
        const SizedBox(height: 10),
        const Text('公网请使用 HTTPS。局域网联调可填写电脑地址和端口，HTTP 仅用于测试数据。', style: muted),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        const SizedBox(height: 20),
        FilledButton(
            onPressed: busy ? null : () => connect(false),
            child: Text(busy ? '正在检查连接…' : '测试并连接剧院后台')),
        if (!Api.demo)
          OutlinedButton(
              onPressed: busy ? null : () => connect(true),
              child: const Text('切换到本机体验'))
        else
          TextButton(
              onPressed: busy ? null : reset, child: const Text('清空本机体验记录')),
      ]));
}
