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
6. 启动 API：`npm run dev`
7. 健康检查：`GET http://localhost:4000/api/health`

## API
### 公共接口（无需登录）
- `GET /api/health`
- `GET /api/events`：仅返回已开售且未过期演出
- `GET /api/events/:id`：演出详情
- `GET /api/courses`：开放预约课程
- `POST /api/courses/:id/bookings`：课程预约，JSON：`{ "contactName":"张三", "phone":"..." , "note":"" }`

### 管理员接口（Authorization: Bearer <token>）
- `POST /api/admin/login`：`{ "username":"...", "password":"..." }`
- `GET/POST /api/admin/events`
- `PUT/DELETE /api/admin/events/:id`
- `GET/POST /api/admin/courses`
- `PUT/DELETE /api/admin/courses/:id`
- `GET /api/admin/course-bookings`

### 演出字段约定
`title, category, description, venue, startsAt, basePrice, ticketMode, status, posterUrl`
- ticketMode: `assigned_seat | tiered | both`
- status: `draft | preparing | on_sale | sold_out | ended`

## 安全与部署说明
- JWT_SECRET、管理员密码哈希和数据库凭证只放在服务器环境变量，不提交真实密钥。
- API 目前提供基础管理员 JWT 鉴权、登录限流、Helmet、安全参数化 SQL 和 CORS 白名单。
- 生产环境必须使用 HTTPS、备份数据库、配置真实 CORS 域名、监控与日志，并建立管理员密码初始化/轮换流程。
- 目前尚未实现订单支付、座位锁定、核销码、退款和微信登录；这些功能不能以本 API 当前版本宣称已上线。
