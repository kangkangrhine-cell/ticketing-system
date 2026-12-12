# 管理后台网页

## 启动
1. 先按 `../backend/README.md` 启动 PostgreSQL 和 Node.js API。
2. 在项目根目录执行：`cd admin-web`
3. 启动静态网页服务：`python -m http.server 8080`
4. 浏览器打开 `http://localhost:8080`。
5. 登录页填写 API 地址（本机默认 `http://localhost:4000`）、管理员账号和密码。

> 不建议直接双击 HTML 使用 file://。使用本地 HTTP 服务可避免浏览器对跨域请求的限制。后端 `.env` 的 CORS_ORIGINS 需要包含网页来源，例如 `http://localhost:8080`。

## 已连接的数据库功能
- 管理员登录：`POST /api/admin/login`
- 演出列表、新增、编辑、删除：`/api/admin/events`
- 课程列表、新增、编辑、删除：`/api/admin/courses`
- 课程预约列表：`GET /api/admin/course-bookings`
- 数据总览从 PostgreSQL 读取演出和课程数量

## 数据流
管理后台通过 REST API 读写 PostgreSQL，不再使用 localStorage 保存演出/课程数据。登录 token 暂存在当前浏览器 sessionStorage，关闭浏览器会话后需要重新登录。

## 尚未完成
演出海报文件上传/对象存储、订单查询、支付、座位库存与锁座、核销和用户管理尚未实现。不要把此版本作为正式售票运营系统。
