# 莱茵艺术厅智慧票务系统

面向莱茵艺术厅单一剧院的演出、课程与票务平台，不提供多场馆入驻或第三方商户市场。

## 项目组成
- `lib/`：Flutter 观众端 APP（当前仍需完成 API 联调）
- `admin-web/`：剧院管理后台网页
- `backend/`：Node.js + Express + PostgreSQL API
- `docs/`：产品范围与接口规划

## 当前开发版已具备
- 管理员登录、演出管理、课程管理、课程预约管理。
- 演出场次管理，按场次设置自主选座/票档购票模式。
- 票档价格与库存管理；按区域/排/座生成座位图。
- 订单创建、15 分钟库存预留、待支付订单取消与过期释放。
- 开发环境模拟支付、电子票唯一核销码、管理员核销。
- 订单查询与退款登记（退款登记不等于真实资金退回）。

## 本地运行
1. 在 `backend` 目录配置 `.env`（参照 `.env.example`）。
2. 启动数据库：`docker compose up -d db`。
3. 如数据库已有旧数据，执行升级：`docker compose exec -T db psql -U rhine -d rhine_ticketing < migrations/002_ticketing.sql`。
4. 在 `backend` 目录执行 `npm install` 和 `npm run dev`。
5. 在 `admin-web` 目录用静态 HTTP 服务运行 `index.html`，默认访问 `http://localhost:8080`。
6. 健康检查：`http://localhost:4000/api/health`。

详细步骤见 [backend/README.md](backend/README.md)。

## 尚需正式接入后才能上线的项目
- Flutter APP 与 API 的完整联调。
- 短信服务商验证码发送；当前开发环境验证码仅用于联调。
- 微信开放平台 OAuth 登录。
- 微信支付/退款商户接口、签名验签、异步回调与对账。
- 生产 HTTPS、密钥轮换、数据库备份、隐私合规、压力与安全测试。

开发环境模拟支付不会产生真实扣款，不能用于真实售票。正式营业前必须完成以上接入与测试。
