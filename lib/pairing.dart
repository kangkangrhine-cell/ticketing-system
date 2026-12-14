part of 'main.dart';

void openPairing(BuildContext c) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => const PairingPage()));

class PairingPage extends StatefulWidget {
  const PairingPage({super.key});
  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {
  final address =
      TextEditingController(text: Api.prefs.getString('practice_recent') ?? '');
  final pin = TextEditingController();
  String? error;
  bool busy = false;
  @override
  void dispose() {
    address.dispose();
    pin.dispose();
    super.dispose();
  }

  Future<void> paste() async {
    final raw = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) return;
    final parts = raw?.split('|') ?? [];
    if (parts.length != 3 ||
        parts[0] != 'RHINE4' ||
        !RegExp(r'^\d{8}$').hasMatch(parts[2])) {
      setState(() => error = '请在电脑联调页点击「复制配对信息」，也可以在下方手动填写。');
      return;
    }
    try {
      address.text = Api.pairingAddress(parts[1]);
      pin.text = parts[2];
      setState(() => error = null);
    } catch (e) {
      setState(() => error = message(e));
    }
  }

  Future<void> submit() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.pair(address.text, pin.text.trim());
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (_) => const MainShell()), (_) => false);
      notice(context, '已登录联调会员，订单和课程预约将同步到电脑');
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('连接电脑')),
      body: SafeArea(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: CustomPaint(
                    painter: const Score(0),
                    child: const Padding(
                        padding: EdgeInsets.fromLTRB(20, 22, 20, 25),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('RHINE   /   TEST',
                                  style: TextStyle(
                                      letterSpacing: 2,
                                      fontSize: 11,
                                      color: Color(0xfff7d59c))),
                              SizedBox(height: 12),
                              Text('电脑联调登录',
                                  style: TextStyle(
                                      fontSize: 23,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold)),
                              SizedBox(height: 7),
                              Text('无需短信 · 不会扣款',
                                  style: TextStyle(color: Colors.white))
                            ])))),
            const SizedBox(height: 22),
            const Text('在电脑打开联调后台，点击「生成配对码」。手机与电脑需连接同一可信局域网。', style: muted),
            const SizedBox(height: 15),
            OutlinedButton.icon(
                onPressed: busy ? null : paste,
                icon: const Icon(Icons.content_paste_rounded),
                label: const Text('粘贴电脑配对信息')),
            const SizedBox(height: 16),
            TextField(
                controller: address,
                enabled: !busy,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    labelText: '电脑地址',
                    hintText: '例如 192.168.1.12',
                    prefixIcon: Icon(Icons.computer),
                    border: OutlineInputBorder(),
                    helperText: '填网页显示的 IP 即可，默认端口 4180')),
            const SizedBox(height: 16),
            TextField(
                controller: pin,
                enabled: !busy,
                keyboardType: TextInputType.number,
                style: const TextStyle(
                    letterSpacing: 4, fontSize: 20, color: navy),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8)
                ],
                onSubmitted: (_) => submit(),
                decoration: const InputDecoration(
                    labelText: '8 位配对码',
                    prefixIcon: Icon(Icons.pin_outlined),
                    border: OutlineInputBorder())),
            if (error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(error!,
                      style: const TextStyle(color: Color(0xff9b3528)))),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: busy ? null : submit,
                child: Text(busy ? '正在连接…' : '配对并登录')),
            const SizedBox(height: 12),
            const Text('仅使用示例资料。配对成功会切换当前账号，联调票不能用于实际入场。电脑服务重启后请重新生成配对码。',
                style: muted)
          ])));
}
