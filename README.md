# 莱茵艺术厅票务系统

面向单一剧院的演出、课程与票务平台，不是多商户票务商城。

## 项目组成
- `lib/`：Flutter Android 观众端 APP 原型
- `admin-web/`：剧院管理后台网页原型
- `backend/`：Node.js + Express + PostgreSQL API 服务基础版
- `docs/`：产品范围与接口规划

## 后端 API 本地启动
详见 [backend/README.md](backend/README.md)。快速步骤：
1. 在 `backend` 目录复制 `.env.example` 为 `.env`，配置随机 JWT 密钥和管理员 bcrypt 密码哈希。
2. 启动数据库：`docker compose up -d db`
3. 安装并启动 API：`npm install && npm run dev`
4. 健康检查：`http://localhost:4000/api/health`

## 当前阶段状态
- Flutter：可交互 UI 原型，尚未连接 API。
- 管理后台：可交互网页原型，当前数据保存在浏览器 localStorage，尚未连接 API。
- 后端：已建立 PostgreSQL 表结构、健康检查、管理员 JWT 登录、演出/课程管理接口及课程预约接口。
- 订单、真实支付、并发锁座、电子票核销、微信登录：尚未实现。

## 重要
当前为开发基础版，不可直接用于真实售票运营。上线前必须将管理后台和 Flutter 客户端接入 API，配置 HTTPS、正式密钥、生产数据库、备份、支付回调验签、库存锁定和完整测试。