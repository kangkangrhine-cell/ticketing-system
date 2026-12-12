# 莱茵艺术厅 API 服务

Node.js + Express + PostgreSQL。面向莱茵艺术厅单一场馆，提供演出、场次、课程、库存、订单、电子票和核销 API。

## 本地启动与数据库升级

1. 安装 Docker Desktop 和 Node.js 20+。
2. 在 `backend` 目录复制 `.env.example` 为 `.env`，配置至少 32 位随机 `JWT_SECRET`、数据库连接和管理员 bcrypt 密码哈希。
3. 启动 PostgreSQL：`docker compose up -d db`
4. 首次初始化旧库：`docker compose exec -T db psql -U rhine -d rhine_ticketing < migrations/001_init.sql`
5. 升级票务表结构：`docker compose exec -T db psql -U rhine -d rhine_ticketing < migrations/002_ticketing.sql`
6. 安装依赖：`npm install`
7. 启动 API：`npm run dev`
8. 健康检查：`http://localhost:4000/api/health`

如果数据库是全新创建的，PostgreSQL 容器会自动执行挂载的 `001_init.sql`；仍需手动执行 `002_ticketing.sql`。迁移文件可重复执行。

## 已实现 API

### 公共与用户接口
- `GET /api/health`
- `GET /api/events`、`GET /api/events/:id`
- `GET /api/events/:eventId/sessions`
- `GET /api/sessions/:id`、`GET /api/sessions/:id/seats`
- `GET /api/courses`
- `POST /api/courses/:id/bookings`
- `POST /api/auth/phone/send-code`、`POST /api/auth/phone/login`
- `POST /api/auth/wechat`（未配置微信开放平台时明确返回 503）
- `GET /api/me`、`GET /api/me/orders`、`GET /api/me/tickets`
- `POST /api/orders`：需要手机号登录；支持按票档购买或自主选座，服务端锁库存并创建 15 分钟待支付订单
- `POST /api/orders/:orderNo/pay/dev`：仅开发环境模拟支付，禁止用于生产

### 管理员接口（Authorization: Bearer <token>）
- `POST /api/admin/login`
- `GET/POST /api/admin/events`、`PUT/DELETE /api/admin/events/:id`
- `GET/POST /api/admin/courses`、`PUT/DELETE /api/admin/courses/:id`
- `GET /api/admin/course-bookings`、`PATCH /api/admin/course-bookings/:id`
- `GET/POST /api/admin/sessions`、`PUT/DELETE /api/admin/sessions/:id`
- `GET /api/admin/sessions/:id/inventory`
- `POST /api/admin/sessions/:id/tiers`、`PUT /api/admin/tiers/:id`
- `POST /api/admin/sessions/:id/seats/generate`、`PUT /api/admin/seats/:id`
- `GET /api/admin/orders`、`GET /api/admin/orders/:id`、`POST /api/admin/orders/:id/refund`
- `POST /api/admin/checkins/verify`

## 重要运行边界

- 开发环境手机号验证码仅返回调试验证码；生产环境必须接入短信服务商。
- 微信登录需要配置微信开放平台 AppID、AppSecret 和合法回调，当前接口会明确提示尚未配置。
- `pay/dev` 是本地联调模拟支付，不会产生真实扣款。正式微信支付/退款必须接入商户 API、验签、回调幂等和对账。
- 座位锁定与票档预留在服务端事务内完成；待支付订单 15 分钟后在下一次下单时释放过期库存。
- 正式上线前还需 HTTPS、生产密钥、短信/微信/支付商户凭证、数据库备份、监控、隐私合规和完整压力测试。
