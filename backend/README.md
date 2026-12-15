# 莱茵艺术厅 API 服务（第一阶段）

Node.js + Express + PostgreSQL。用于连接管理后台与 Flutter Android 客户端。

## 本地启动
1. 安装 Docker Desktop 和 Node.js 20+。
2. 在 `backend` 目录复制 `.env.example` 为 `.env`，设置至少 32 位随机 `JWT_SECRET`。
3. 设置管理员密码哈希（bcrypt），例如在本目录执行：
   `node -e "require('bcryptjs').hash('替换为强密码',12).then(console.log)"`
   将输出填入 `ADMIN_PASSWORD_HASH`。正式部署请更换默认用户名和强密码。
4. 启动 PostgreSQL：`docker compose up -d db`
5. 安装依赖：`npm install`
6. 执行数据库升级：`npm run migrate`（按编号执行尚未应用的 SQL 迁移；升级前先备份已有数据库）
7. 启动 API：`npm run dev`
8. 健康检查：`GET http://localhost:4000/api/health`

## API
### 公共接口（无需登录）
- `GET /api/health`
- `GET /api/events`：仅返回已开售且未过期演出
- `GET /api/events/:id`：演出详情
- `GET /api/courses`：开放预约课程

### 会员接口（Authorization: Bearer <token>）
- `POST /api/auth/sms/send`、`POST /api/auth/sms/verify`：手机号验证码登录（短信服务商需另行配置）
- `GET /api/me`、`PATCH /api/me`：读取/更新会员资料
- `POST /api/courses/:id/bookings`：提交关联当前会员的课程预约
- `GET /api/course-bookings`：查看本人课程预约记录
- `POST /api/course-bookings/:id/cancel`：取消尚未处理的本人预约

### 管理员接口（Authorization: Bearer <token>）
- `POST /api/admin/login`：`{ "username":"...", "password":"..." }`
- `GET/POST /api/admin/events`
- `PUT/DELETE /api/admin/events/:id`
- `GET/POST /api/admin/courses`
- `PUT/DELETE /api/admin/courses/:id`
- `GET /api/admin/course-bookings`
- `PUT /api/admin/course-bookings/:id/status`：更新预约处理状态
- `GET /api/admin/ticketing/orders`：查询演出订单
- `GET /api/admin/ticketing/tickets`：查询已出票记录
- `POST /api/admin/ticketing/tickets/:code/checkin`：核销有效电子票
- `GET /api/admin/ticketing/events/:id/ticket-types`、`POST /api/admin/ticketing/events/:id/ticket-types`：查询/新增票档
- `PUT /api/admin/ticketing/ticket-types/:id`：调整票档价格、库存与销售状态
- `GET /api/admin/ticketing/events/:id/seats`、`POST /api/admin/ticketing/events/:id/seats`：查询/批量导入座位
- `PUT /api/admin/ticketing/seats/:id/status`：停用或恢复未售座位

### 订单与支付边界
- `POST /api/ticketing/orders` 创建15分钟待支付订单并锁定票档库存/指定座位；`POST /api/ticketing/orders/:id/cancel` 取消待支付订单并释放锁定库存。
- `GET /api/ticketing/orders`、`GET /api/ticketing/orders/:id` 查询本人订单；`GET /api/ticketing/tickets` 查询本人电子票。
- `POST /api/ticketing/orders/:id/payments`：会员选择 `wechat` 或 `alipay`，服务端创建对应渠道二维码订单。
- 微信支付：API v3 Native 下单，商户 API 私钥请求签名，回调使用微信支付平台公钥验签并用 APIv3 密钥 AES-256-GCM 解密。
- 支付宝：`alipay.trade.precreate` RSA2 预创建二维码，支付宝异步通知使用支付宝公钥验签。
- 回调验签、金额校验、订单行锁、交易流水幂等、库存结算和电子票生成由统一结算事务完成。
- 数据库迁移 `005_payment_attempts.sql` 记录每笔订单的微信/支付宝支付尝试。
- 当前代码已实现支付适配逻辑，但尚未填入商户真实密钥、未配置公网 HTTPS 回调域名，也未完成真实商户沙箱/小额验收，因此不可视为已开通真实收款。

### 演出字段约定
`title, category, description, venue, startsAt, basePrice, ticketMode, status, posterUrl`
- ticketMode: `assigned_seat | tiered | both`
- status: `draft | preparing | on_sale | sold_out | ended`

## 安全与部署说明
- JWT_SECRET、管理员密码哈希和数据库凭证只放在服务器环境变量，不提交真实密钥。
- API 目前提供管理员/会员 JWT 鉴权、登录与短信入口限流、Helmet、安全参数化 SQL 和 CORS 白名单。
- 当前已实现微信 Native 与支付宝预创建二维码的服务端适配及异步回调验签结算流程。正式启用前必须按 `.env.example` 配置商户参数、密钥/证书、微信支付平台公钥序列号和公网 HTTPS 通知地址，并分别完成微信支付与支付宝真实联调。
- 当前客户端展示的是扫码支付二维码。Android APP 内直接唤起微信/支付宝 SDK、微信小程序/公众号 JSAPI 支付、H5 支付、主动查单补偿、退款与对账仍需后续开发/验收。
- 生产环境必须使用 HTTPS、备份数据库、配置真实 CORS 域名、监控与日志，并建立管理员密码初始化/轮换流程。

### 0.3.0 迁移与接入

- 先备份数据库，执行 `npm run migrate` 到 006。新版下单会传入 `requestId`（32 位十六进制）及 `expectedCents`（整数分）。同一会员同一请求重试复用原订单，价格变化时回滚。旧客户端可省略这两个字段。
- 库存实际总价为 0 元的订单在同一事务内出票并标记 paid，金额为零，无支付流水。原有零元票档和座位也会生效，上线前请复核。
- 短信网关需配置 `SMS_PROVIDER_URL` 和 `SMS_PROVIDER_TOKEN`。接口通过 HTTPS POST 发送 JSON `{"phone":"手机号","code":"六位验证码","expiresIn":300}`，请求头为 `Authorization: Bearer <token>`。网关负责对接已审核的签名、模板和服务商，接受后返回 2xx 和 `{"ok":true}`。请勿在日志中记录验证码。未配置时返回 503，无固定验证码。
- 核销请求传入所选演出 `eventId`，后台仅对对应场次、已结算订单的有效票执行一次核销。旧客户端不传场次时保留兼容行为，请同步更新核销页面。
- 模拟入场仅操作手机本机体验票。服务器不提供模拟支付或体验出票接口。微信登录、实际短信发送、商户支付和正式退款尚未完成外部联调。
