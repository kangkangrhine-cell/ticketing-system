-- Rehearsal data is loaded once, only into the independent desktop database.
INSERT INTO app_users(phone,display_name) VALUES
 ('13800000001','联调会员一'),('13800000002','联调会员二'),('13800000003','联调会员三');
INSERT INTO courses(title,category,description,price_label) VALUES
 ('古典吉他大师班','大师班','准备一首正在练习的作品，和老师一起打磨音色与分句。请使用示例资料预约。','一对一指导 · 45 分钟'),
 ('儿童钢琴启蒙','钢琴','通过节拍游戏、听音和四手联弹，开始第一次钢琴体验。','小组体验 · 30 分钟');
INSERT INTO events(title,category,description,venue,starts_at,base_price,ticket_mode,status)
VALUES
 ('星河金韵 · 交响音乐会','交响乐','从轻盈的圆舞曲到灿烂的交响终章，听见乐团各个声部的对话。此场供两台设备练习选座和验票。','无锡 · 莱茵艺术厅',
 ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Shanghai')::date+14+TIME '19:30') AT TIME ZONE 'Asia/Shanghai',80,'both','on_sale'),
 ('千禧音浪 · 你是主角','融合音乐','管乐、电声与民乐同台，熟悉的旋律等你合唱。此场为指定座位测试。','无锡 · 莱茵艺术厅',
 ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Shanghai')::date+21+TIME '19:30') AT TIME ZONE 'Asia/Shanghai',120,'assigned_seat','on_sale'),
 ('以琴为语，以乐暖心','师生音乐会','免费体验，确认后直接生成联调票。','无锡 · 莱茵艺术厅',
 ((CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Shanghai')::date+28+TIME '15:00') AT TIME ZONE 'Asia/Shanghai',0,'tiered','on_sale');
INSERT INTO event_ticket_types(event_id,name,price,capacity) VALUES
 (1,'楼座 · 自由入座',80,48),(1,'侧厅 · 自由入座',100,20),(3,'观摩席',0,80);
INSERT INTO event_seats(event_id,section_name,row_label,seat_label,seat_code,price)
SELECT e,zone,r||'排',n::text,zone||' '||r||'排'||n||'座',CASE WHEN r<=3 THEN 160 ELSE 120 END
FROM generate_series(1,2) AS e, generate_series(1,6) AS r, generate_series(1,10) AS n,
LATERAL (SELECT CASE WHEN r<=3 THEN 'A区' ELSE 'B区' END AS zone) AS regions;
