# 莱茵艺术厅票务系统

面向莱茵艺术厅的单剧院演出、课程、会员与票务管理平台。

## 0.3.0 安卓体验版

首次打开默认使用本机体验。选择首页演出、座位或票档，确认购票后使用体验会员，点“生成体验票”，再从票夹模拟入场。示例演出和座位仅供测试，无法收款、预约真实课程或用于入场。可在“我的 → 服务器连接设置”清空本机体验记录。

连接剧院需先更新 API，运行迁移至 006，并发布配套网页后台。APP 在“我的 → 服务器连接设置”测试通过后才切换。切换后需登录，正式订单与本机体验数据隔离。按票档与选座使用独立库存，同场配置两种方式时需分配不同座区。

**零元票**在数据库锁定库存并确认价格后直接出票。请在发布前核对所有价格。付费票仍需支付平台验签，未配置渠道时仅能保留或取消订单。现场核销从管理后台“订单管理”选择场次，支持手工录入、扫码枪或提供 BarcodeDetector 的安全浏览器相机扫码。

### 构建与回归验证

使用 Flutter 3.50.3、JDK 21 和 Android SDK。安卓体验包使用独立包名及开发签名，能与原版并存。应用商店发布前需更换正式包名、签名并关闭明文网络。

```sh
flutter create --no-pub --platforms=android --org com.rhineartshall --project-name rhine_arts_hall .
python3 scripts/prepare_android.py
flutter pub get
flutter analyze --no-fatal-infos lib test
flutter test --no-pub
flutter build apk --release
```

后台测试在独立测试库运行，设置 `TEST_DATABASE_URL` 后进入 backend 执行 `npm ci` 和 `node --test test/integration.test.js`。测试自动创建并清理独立 schema，短信和签名通知均为本地测试数据。

## 项目组成
- `lib/`：Flutter Android 观众端 APP。
- `admin-web/`：剧院管理后台网页。
- `backend/`：Node.js + Express + PostgreSQL API。
- `backend/migrations/`：按编号顺序执行的数据库迁移。

## 已实现
- 演出列表、详情、分类搜索与后台演出管理。
- 票档库存管理、座位批量导入、座位状态管理。
- 会员资料读取与编辑、课程预约、个人预约记录及取消。
- 待支付订单创建、票档/座位临时锁定、订单详情与取消、超时释放库存。
- 微信支付 API v3 Native 二维码下单、微信支付公钥验签与 AES-256-GCM 通知解密。
- 支付宝 RSA2 预创建二维码下单、支付宝异步通知验签。
- 双渠道统一订单结算、金额核对、交易流水幂等、库存结算及自动出票。
- Android APP 双渠道二维码收银台与支付状态刷新。
- 观众端电子票列表、后台订单查询、电子票核销。
- 后台课程预约处理状态更新。
- CI 自动检查后端 JS、后台内嵌 JS、全量数据库迁移与 Android APK 构建。

## 本地启动
1. 安装 Node.js 20+、Flutter stable 和 Docker Desktop。
2. 进入 `backend`，复制 `.env.example` 为 `.env`，配置至少32位随机 `JWT_SECRET`、管理员 bcrypt 密码哈希和数据库连接。
3. 在 `backend` 目录启动数据库：`docker compose up -d db`。
4. 安装后端依赖：`npm install`。
5. 执行数据库迁移：`npm run migrate`。已有数据时先备份。
6. 启动 API：`npm run dev`，健康检查：`http://localhost:4000/api/health`。
7. 用静态网页服务器打开 `admin-web/index.html`，在后台填写 API 地址并登录。
8. Flutter APP 在“我的 - 服务器连接设置”中配置电脑或服务器可访问的 API 地址；Android 模拟器和真机不能把 `localhost` 当作开发电脑地址。

## 仍需外部配置/正式接入
- **短信登录**：短信服务商账号、签名、模板及服务端凭证；已提供通用 HTTPS 网关接口，详见 backend/README.md。
- **微信支付/支付宝**：服务端适配器和 APP 二维码收银台已加入代码。真实收款仍需将商户号、APPID、商户私钥/证书、微信 APIv3 密钥、微信支付平台公钥及序列号、支付宝应用私钥和支付宝公钥配置到服务器密钥目录，并配置两个公网 HTTPS 回调地址。必须分别完成商户沙箱/小额验收后才可开放售票。
- **真实座位图**：需要剧院确认的区域、排、座、价格表后导入。
- **生产部署**：HTTPS、正式 CORS 域名、密钥管理、数据库备份、日志监控和支付退款流程。

## 安全提示
不要把真实 JWT 密钥、管理员密码、短信/支付凭证提交到 GitHub。生产环境请使用独立密钥和最小权限数据库账户。真实售票上线前必须完成支付服务商适配、退款对账、压力测试和现场核销演练。
