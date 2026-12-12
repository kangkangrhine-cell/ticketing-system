# 莱茵艺术厅 App

面向单一剧院的 Android 演出与艺术课程服务 App。不是多商户票务商城。

## 当前原型范围
- 首页：展示本剧院不同日期的演出。
- 演出详情：介绍、场次、票档。
- 选座：支持「指定座位」与「按票档购票」两种模式（当前为交互原型，座位和库存是演示数据）。
- 课程：课程介绍与在线预约报名（当前本地演示提交）。
- 我的：手机号登录入口、微信登录入口、订单/门票/报名记录入口（登录暂为演示流程）。
- 底部导航：首页 / 课程 / 我的。

## 技术方案
- Flutter / Dart：Android 客户端
- 后续服务端：Node.js API + PostgreSQL
- 后续能力：微信开放平台登录、短信验证码、微信支付/支付宝、真实座位库存锁定、服务端二维码核销

## 运行
需要安装 Flutter SDK 和 Android Studio。

```bash
flutter create --platforms=android .
flutter pub get
flutter run
```

首次运行时使用 `flutter create --platforms=android .` 生成 Android 平台工程文件。

## 重要说明
此提交是可交互 UI 原型，不包含真实短信、微信 OAuth、支付、真实库存或服务端核销。正式上线前必须接入服务端并完成支付回调、订单状态机、座位并发锁定、隐私政策和应用签名配置。

## 项目结构
```
lib/main.dart
docs/product-scope.md
docs/api-roadmap.md
```