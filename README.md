# 莱茵艺术厅智慧票务系统

面向莱茵艺术厅单一剧院的演出、课程与票务平台，不提供多场馆入驻或第三方商户市场。

## 项目组成
- `lib/`：Flutter 观众端 APP，已连接后端 API。
- `admin-web/`：剧院管理后台网页。
- `backend/`：Node.js + Express + PostgreSQL API。
- `docs/`：产品范围与接口规划。

## 当前开发版功能
- 演出、课程、场次管理。
- 按场次设置票档价格与库存；座位支持多区域生成。
- 订单创建、15分钟库存预留、取消与过期释放。
- 开发环境模拟支付、唯一电子票二维码、后台核销。
- 观众端手机号验证码登录、演出浏览、场次/票档/座位选择、课程预约、订单与电子票查询。
- 管理后台订单、退款登记、座位库存、课程预约和人工核销。
- GitHub Actions 后端语法检查、Flutter 静态分析和 Android Debug APK 构建。

## 本地运行

### 1. 启动后端
按 [backend/README.md](backend/README.md) 配置 `backend/.env`，启动 PostgreSQL 并执行 `002_ticketing.sql` 迁移，再运行：
```bash
cd backend
npm install
npm run dev
```

### 2. 启动管理后台
```bash
cd admin-web
python -m http.server 8080
```
浏览器访问 `http://localhost:8080`，登录页 API 地址填写 `http://localhost:4000`。

### 3. 启动 Flutter 观众端
仓库保留 Flutter 源码；首次使用先生成 Android/iOS/Web 平台工程：
Windows PowerShell：
```powershell
.\\scripts\\bootstrap_flutter.ps1
flutter pub get
```

macOS/Linux/Git Bash：
```bash
bash scripts/bootstrap_flutter.sh
flutter pub get
```
Android 模拟器连接本机后端：
```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000/api
```
iOS 模拟器或电脑本机运行可将 API 地址改为 `http://localhost:4000/api`。真实手机请将地址改为电脑在同一局域网中的 IP；生产环境必须使用 HTTPS：
```bash
flutter build apk --release --dart-define=API_BASE_URL=https://你的正式域名/api
```

## 网页版 / PWA 测试
项目现已加入 Flutter Web 构建与 PWA 元数据配置。PWA 可在支持的手机浏览器中添加到主屏幕，体验接近独立 APP。

首次生成平台工程时，bootstrap 脚本会自动配置网页名称、图标主题色和独立窗口显示：
```powershell
.\\scripts\\bootstrap_flutter.ps1
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:4000/api
```
构建正式 Web 文件：
```bash
flutter build web --release --base-href /ticketing-system/ --dart-define=API_BASE_URL=https://你的后端域名/api
```
生成目录为 `build/web`。必须部署到 HTTPS，并将 API 地址指向可从公网访问的后端；不能把 Android 模拟器地址 `10.0.2.2` 用作公网网址。当前 CI 会生成可下载的 Web 构建产物，但尚未配置公网托管和生产 API 域名。

## 生产上线前必须完成
- 配置真实短信服务商，替换开发环境调试验证码。
- 配置微信开放平台 OAuth。
- 接入微信支付/退款商户 API、签名验签、异步回调幂等和对账。
- 部署 HTTPS API、正式数据库、备份、监控、隐私政策与用户协议。
- 完成真实 Android/iOS 设备测试、并发压测、支付沙箱及现场核销测试。

开发环境模拟支付不会产生真实扣款；在生产环境 API 中会被拒绝，不能用于真实售票。
