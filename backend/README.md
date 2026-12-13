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
- `GET /api/me`：读取当前会员资料（需会员登录）
- `PATCH /api/me`：更新会员姓名（需会员登录）
- `POST /api/courses/:id/bookings`：提交关联当前会员的课程预约（需会员登录）
- `GET /api/course-bookings`：查看本人课程预约记录（需会员登录）
- `POST /api/course-bookings/:id/cancel`：取消尚未处理的本人预约（需会员登录）

### 会员接口（Authorization: Bearer <token>）
- `POST /api/auth/sms/send`、`POST /api/auth/sms/verify`：手机号验证码登录（短信服务商需另行配置）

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
- `POST /api/webhooks/payment` 仅接受 HMAC-SHA256 验签通过的支付回调，按交易流水幂等处理；验签成功且订单未过期后才确认支付、扣减锁定库存并出票。
- 目前没有接入微信支付/支付宝的下单 SDK、商户证书和支付参数生成，因此不会产生真实支付二维码或扣款。正式支付前必须完成对应支付服务商适配，并使用真实商户回调签名密钥配置 `PAYMENT_WEBHOOK_SECRET`。

### 演出字段约定
`title, category, description, venue, startsAt, basePrice, ticketMode, status, posterUrl`
- ticketMode: `assigned_seat | tiered | both`
- status: `draft | preparing | on_sale | sold_out | ended`

## 安全与部署说明
- JWT_SECRET、管理员密码哈希和数据库凭证只放在服务器环境变量，不提交真实密钥。
- API 目前提供基础管理员 JWT 鉴权、登录限流、Helmet、安全参数化 SQL 和 CORS 白名单。
- 生产环境必须使用 HTTPS、备份数据库、配置真实 CORS 域名、监控与日志，并建立管理员密码初始化/轮换流程。
- 目前尚未实现订单支付、座位锁定、核销码、退款和微信登录；这些功能不能以本 API 当前版本宣称已上线。
