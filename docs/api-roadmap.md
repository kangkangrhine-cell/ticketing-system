# 后端 API 路线图

## 核心数据模型
- users：用户身份、手机号、微信 openid/unionid（敏感字段需安全存储）。
- venues：莱茵艺术厅场馆资料。
- events：演出内容与宣传资料。
- sessions：演出日期、时间、销售状态、购票模式。
- ticket_tiers：票档、价格、库存。
- seating_sections / seats：区域、排、座位及状态。
- orders / order_items：订单与票务明细。
- payments：支付渠道、交易号、回调状态。
- tickets：电子票唯一标识、入场状态。
- courses / course_bookings：课程与预约报名。
- checkin_logs：核销记录、工作人员和时间。

## 建议 API
- GET /api/events：演出列表
- GET /api/events/:id：演出详情
- GET /api/sessions/:id/seats：座位图与可售状态
- POST /api/orders：创建订单（服务端校验库存并锁座）
- POST /api/payments/wechat/notify：支付异步通知
- POST /api/auth/phone/send-code：发送短信验证码
- POST /api/auth/phone/login：手机号登录
- POST /api/auth/wechat：微信登录 code 换取会话
- GET /api/courses：课程列表
- POST /api/course-bookings：课程预约
- POST /api/checkins/verify：服务端原子核销电子票

## 上线前安全要求
1. 价格、库存、订单状态均以服务端为准，客户端不得决定支付成功。
2. 座位采用带过期时间的服务端锁定，防止并发重复售卖。
3. 支付必须验签并处理幂等回调。
4. 二维码使用不可预测的票券 token；核销必须在线由服务端原子更新。
5. 手机号验证码限流、防刷；微信登录在服务端校验。
6. 完成隐私政策、个人信息处理告知、数据删除/注销流程和应用签名。