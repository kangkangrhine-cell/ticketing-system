const express = require('express');
const rateLimit = require('express-rate-limit');
const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const db = require('./db');
const { requireAdmin } = require('./auth');

const router = express.Router();
const otpStore = new Map();
const asyncRoute = fn => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
const text = (v, max = 180) => typeof v === 'string' && v.trim().length > 0 && v.trim().length <= max;
const makeNo = prefix => prefix + Date.now().toString(36).toUpperCase() + crypto.randomBytes(3).toString('hex').toUpperCase();
const makeToken = () => crypto.randomBytes(32).toString('base64url');

function requireUser(req, res, next) {
  const raw = (req.headers.authorization || '').replace(/^Bearer\s+/i, '');
  try {
    const payload = jwt.verify(raw, process.env.JWT_SECRET, { issuer: 'rhine-api' });
    if (payload.role !== 'customer') throw new Error('role');
    req.customer = payload;
    next();
  } catch (_) { res.status(401).json({ error: '请先登录' }); }
}

async function releaseExpiredOrders(client) {
  const expired = await client.query(
    "SELECT id FROM orders WHERE status='pending' AND expires_at < NOW() FOR UPDATE"
  );
  for (const row of expired.rows) {
    const items = await client.query('SELECT tier_id,seat_id,quantity FROM order_items WHERE order_id=$1', [row.id]);
    for (const item of items.rows) {
      if (item.tier_id) await client.query('UPDATE ticket_tiers SET reserved_quantity=GREATEST(0,reserved_quantity-$1) WHERE id=$2', [item.quantity,item.tier_id]);
      if (item.seat_id) await client.query("UPDATE seats SET status='available',hold_expires_at=NULL WHERE id=$1 AND status='held'", [item.seat_id]);
    }
    await client.query("UPDATE orders SET status='expired',updated_at=NOW() WHERE id=$1", [row.id]);
  }
}

const otpLimiter = rateLimit({windowMs:10*60*1000,limit:3,standardHeaders:true,legacyHeaders:false,message:{error:'验证码请求过于频繁，请稍后再试'}});
async function cleanupExpiredOrders() {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    await releaseExpiredOrders(client);
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

router.post('/auth/phone/send-code', otpLimiter, asyncRoute(async (req,res) => {
  const phone = String(req.body?.phone || '').trim();
  if (!/^1\d{10}$/.test(phone)) return res.status(400).json({error:'请输入有效的中国大陆手机号'});
  const code = String(crypto.randomInt(100000, 1000000));
  otpStore.set(phone, {code, expires:Date.now()+5*60*1000});
  if (process.env.NODE_ENV === 'production') {
    return res.status(503).json({error:'短信服务尚未配置，请先接入短信服务商'});
  }
  res.json({ok:true, message:'开发环境验证码已生成', ...(process.env.NODE_ENV === 'development' ? {debugCode:code} : {})});
}));

router.post('/auth/phone/login', asyncRoute(async (req,res) => {
  const phone = String(req.body?.phone || '').trim();
  const code = String(req.body?.code || '').trim();
  const saved = otpStore.get(phone);
  if (!saved || saved.expires < Date.now() || saved.code !== code) return res.status(401).json({error:'验证码错误或已过期'});
  otpStore.delete(phone);
  const result = await db.query(
    "INSERT INTO customers(phone) VALUES($1) ON CONFLICT(phone) DO UPDATE SET updated_at=NOW() RETURNING id,phone,display_name",
    [phone]
  );
  const customer = result.rows[0];
  const token = jwt.sign({role:'customer',customerId:customer.id,phone},process.env.JWT_SECRET,{expiresIn:'30d',issuer:'rhine-api'});
  res.json({token,customer});
}));

router.post('/auth/wechat', asyncRoute(async (_req,res) => {
  res.status(503).json({error:'微信登录尚未配置开放平台 AppID、AppSecret 和合法回调地址'});
}));

router.get('/events/:eventId/sessions', asyncRoute(async (req,res) => {
  const result=await db.query("SELECT id,event_id,title,starts_at,ends_at,ticket_mode,status FROM event_sessions WHERE event_id=$1 AND status='on_sale' AND starts_at>NOW() ORDER BY starts_at",[req.params.eventId]);
  res.json({data:result.rows});
}));

router.get('/me', requireUser, asyncRoute(async (req,res) => {
  const result=await db.query('SELECT id,phone,display_name,created_at FROM customers WHERE id=$1',[req.customer.customerId]);
  if(!result.rowCount)return res.status(404).json({error:'用户不存在'});
  res.json({data:result.rows[0]});
}));
router.get('/me/orders', requireUser, asyncRoute(async (req,res) => {
  await cleanupExpiredOrders();
  const result=await db.query("SELECT o.*,s.starts_at,e.title AS event_title FROM orders o LEFT JOIN event_sessions s ON s.id=o.session_id LEFT JOIN events e ON e.id=s.event_id WHERE o.customer_id=$1 ORDER BY o.created_at DESC",[req.customer.customerId]);
  res.json({data:result.rows});
}));
router.get('/me/course-bookings', requireUser, asyncRoute(async (req,res) => {
  const result=await db.query("SELECT b.id,b.contact_name,b.phone,b.note,b.status,b.created_at,c.title AS course_title FROM course_bookings b JOIN courses c ON c.id=b.course_id WHERE b.phone=$1 ORDER BY b.created_at DESC",[req.customer.phone]);
  res.json({data:result.rows});
}));

router.get('/me/tickets', requireUser, asyncRoute(async (req,res) => {
  const result=await db.query("SELECT t.ticket_no,t.qr_token,t.status,t.checked_in_at,o.order_no,e.title AS event_title,s.starts_at,i.item_name FROM tickets t JOIN order_items i ON i.id=t.order_item_id JOIN orders o ON o.id=i.order_id LEFT JOIN event_sessions s ON s.id=o.session_id LEFT JOIN events e ON e.id=s.event_id WHERE o.customer_id=$1 ORDER BY t.created_at DESC",[req.customer.customerId]);
  res.json({data:result.rows});
}));

router.get('/sessions/:id/seats', asyncRoute(async (req,res) => {
  await cleanupExpiredOrders();
  const session = await db.query(
    "SELECT s.id,s.event_id,s.title,s.starts_at,s.ticket_mode,s.status,e.title AS event_title,e.venue FROM event_sessions s JOIN events e ON e.id=s.event_id WHERE s.id=$1 AND s.status='on_sale'",
    [req.params.id]
  );
  if (!session.rowCount) return res.status(404).json({error:'场次不存在或未开售'});
  const seats = await db.query(
    "SELECT id,section_name,row_label,seat_number,seat_code,price,CASE WHEN status='held' AND hold_expires_at<NOW() THEN 'available' ELSE status END AS status FROM seats WHERE session_id=$1 ORDER BY section_name,row_label,seat_number",
    [req.params.id]
  );
  const tiers = await db.query(
    "SELECT id,name,description,price,total_quantity,sold_quantity,reserved_quantity,GREATEST(0,total_quantity-sold_quantity-reserved_quantity) AS available_quantity,per_order_limit FROM ticket_tiers WHERE session_id=$1 AND active=TRUE ORDER BY sort_order,id",
    [req.params.id]
  );
  res.json({session:session.rows[0],seats:seats.rows,tiers:tiers.rows});
}));

router.get('/sessions/:id', asyncRoute(async (req,res) => {
  const result = await db.query(
    "SELECT s.*,e.title AS event_title,e.category,e.description,e.venue,e.poster_url FROM event_sessions s JOIN events e ON e.id=s.event_id WHERE s.id=$1 AND s.status='on_sale'",
    [req.params.id]
  );
  if (!result.rowCount) return res.status(404).json({error:'场次不存在或未开售'});
  res.json({data:result.rows[0]});
}));

router.post('/orders', requireUser, asyncRoute(async (req,res) => {
  const {sessionId,purchaseMode,contactName,phone,tierId,quantity=1,seatIds=[]} = req.body || {};
  if (!text(contactName,100) || !text(phone,30) || phone !== req.customer.phone) return res.status(400).json({error:'请填写有效购票人信息，并使用登录手机号'});
  if (!['assigned_seat','tiered'].includes(purchaseMode)) return res.status(400).json({error:'购票方式不正确'});
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    await releaseExpiredOrders(client);
    const s = await client.query("SELECT * FROM event_sessions WHERE id=$1 AND status='on_sale' AND starts_at>NOW() FOR UPDATE",[sessionId]);
    if (!s.rowCount) { await client.query('ROLLBACK'); return res.status(404).json({error:'场次不存在或已停止售票'}); }
    if (s.rows[0].ticket_mode !== 'both' && s.rows[0].ticket_mode !== purchaseMode) { await client.query('ROLLBACK'); return res.status(400).json({error:'该场次不支持此购票方式'}); }
    const orderNo = makeNo('RH');
    const expiresAt = new Date(Date.now()+15*60*1000);
    const order = await client.query(
      "INSERT INTO orders(order_no,customer_id,session_id,contact_name,phone,purchase_mode,status,total_amount,expires_at) VALUES($1,$2,$3,$4,$5,$6,'pending',0,$7) RETURNING id,order_no,expires_at",
      [orderNo,req.customer.customerId,sessionId,contactName.trim(),phone.trim(),purchaseMode,expiresAt]
    );
    let total = 0;
    if (purchaseMode === 'tiered') {
      const qty = Number(quantity);
      if (!Number.isInteger(qty) || qty < 1 || qty > 6 || !tierId) { await client.query('ROLLBACK'); return res.status(400).json({error:'票档或购买数量不正确'}); }
      const t = await client.query('SELECT * FROM ticket_tiers WHERE id=$1 AND session_id=$2 AND active=TRUE FOR UPDATE',[tierId,sessionId]);
      if (!t.rowCount || t.rows[0].total_quantity-t.rows[0].sold_quantity-t.rows[0].reserved_quantity < qty || qty > t.rows[0].per_order_limit) { await client.query('ROLLBACK'); return res.status(409).json({error:'该票档库存不足或超过每单限购数量'}); }
      const tier=t.rows[0]; total=Number(tier.price)*qty;
      await client.query('UPDATE ticket_tiers SET reserved_quantity=reserved_quantity+$1 WHERE id=$2',[qty,tier.id]);
      await client.query('INSERT INTO order_items(order_id,tier_id,item_name,quantity,unit_price) VALUES($1,$2,$3,$4,$5)',[order.rows[0].id,tier.id,tier.name,qty,tier.price]);
    } else {
      if (!Array.isArray(seatIds) || seatIds.length<1 || seatIds.length>6) { await client.query('ROLLBACK'); return res.status(400).json({error:'请选择1至6个座位'}); }
      const ids=[...new Set(seatIds.map(Number))];
      if (ids.length!==seatIds.length) { await client.query('ROLLBACK'); return res.status(400).json({error:'座位不能重复选择'}); }
      const chosen=await client.query("SELECT * FROM seats WHERE session_id=$1 AND id=ANY($2::bigint[]) ORDER BY id FOR UPDATE",[sessionId,ids]);
      if (chosen.rowCount!==ids.length || chosen.rows.some(x=>x.status!=='available' && !(x.status==='held' && x.hold_expires_at && new Date(x.hold_expires_at)<new Date()))) { await client.query('ROLLBACK'); return res.status(409).json({error:'部分座位已售出或被其他用户锁定，请重新选择'}); }
      for (const seat of chosen.rows) {
        total+=Number(seat.price);
        await client.query("UPDATE seats SET status='held',hold_expires_at=$1 WHERE id=$2",[expiresAt,seat.id]);
        await client.query('INSERT INTO order_items(order_id,seat_id,item_name,quantity,unit_price) VALUES($1,$2,$3,1,$4)',[order.rows[0].id,seat.id,seat.seat_code,seat.price]);
      }
    }
    await client.query('UPDATE orders SET total_amount=$1 WHERE id=$2',[total,order.rows[0].id]);
    await client.query('COMMIT');
    res.status(201).json({data:{...order.rows[0],totalAmount:total,status:'pending',paymentExpiresAt:expiresAt}});
  } catch(e) { await client.query('ROLLBACK'); throw e; } finally { client.release(); }
}));

router.get('/orders/:orderNo', requireUser, asyncRoute(async (req,res) => {
  await cleanupExpiredOrders();
  const result=await db.query("SELECT id,order_no,status,total_amount,expires_at,paid_at,created_at FROM orders WHERE order_no=$1 AND customer_id=$2",[req.params.orderNo,req.customer.customerId]);
  if(!result.rowCount)return res.status(404).json({error:'订单不存在'});
  const items=await db.query('SELECT item_name,quantity,unit_price FROM order_items WHERE order_id=$1',[result.rows[0].id]);
  const tickets=await db.query('SELECT ticket_no,status,created_at FROM tickets t JOIN order_items i ON i.id=t.order_item_id WHERE i.order_id=$1',[result.rows[0].id]);
  res.json({order:result.rows[0],items:items.rows,tickets:tickets.rows});
}));

router.post('/orders/:orderNo/cancel', requireUser, asyncRoute(async (req,res) => {
  const client=await db.pool.connect();
  try{
    await client.query('BEGIN');
    const o=await client.query("SELECT * FROM orders WHERE order_no=$1 AND customer_id=$2 FOR UPDATE",[req.params.orderNo,req.customer.customerId]);
    if(!o.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'订单不存在'});}
    if(o.rows[0].status!=='pending'){await client.query('ROLLBACK');return res.status(409).json({error:'只有待支付订单可以取消'});}
    const items=await client.query('SELECT * FROM order_items WHERE order_id=$1 FOR UPDATE',[o.rows[0].id]);
    for(const it of items.rows){
      if(it.tier_id) await client.query('UPDATE ticket_tiers SET reserved_quantity=GREATEST(0,reserved_quantity-$1) WHERE id=$2',[it.quantity,it.tier_id]);
      if(it.seat_id) await client.query("UPDATE seats SET status='available',hold_expires_at=NULL WHERE id=$1 AND status='held'",[it.seat_id]);
    }
    await client.query("UPDATE orders SET status='cancelled',updated_at=NOW() WHERE id=$1",[o.rows[0].id]);
    await client.query('COMMIT');res.json({cancelled:true});
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}));

router.post('/orders/:orderNo/pay/dev', requireUser, asyncRoute(async (req,res) => {
  if (process.env.NODE_ENV === 'production') return res.status(403).json({error:'生产环境禁止使用模拟支付'});
  const client=await db.pool.connect();
  try {
    await client.query('BEGIN');
    const o=await client.query("SELECT * FROM orders WHERE order_no=$1 AND customer_id=$2 FOR UPDATE",[req.params.orderNo,req.customer.customerId]);
    if (!o.rowCount) { await client.query('ROLLBACK'); return res.status(404).json({error:'订单不存在'}); }
    const order=o.rows[0];
    if (order.status==='paid') { const ts=await client.query('SELECT ticket_no,qr_token,status FROM tickets t JOIN order_items i ON i.id=t.order_item_id WHERE i.order_id=$1',[order.id]); await client.query('COMMIT'); return res.json({data:{order,status:'paid',tickets:ts.rows}}); }
    if (order.status!=='pending' || new Date(order.expires_at)<new Date()) { await client.query('ROLLBACK'); return res.status(409).json({error:'订单已过期或不可支付'}); }
    const items=await client.query('SELECT * FROM order_items WHERE order_id=$1 FOR UPDATE',[order.id]);
    for (const item of items.rows) {
      if (item.tier_id) await client.query('UPDATE ticket_tiers SET reserved_quantity=GREATEST(0,reserved_quantity-$1),sold_quantity=sold_quantity+$1 WHERE id=$2',[item.quantity,item.tier_id]);
      if (item.seat_id) await client.query("UPDATE seats SET status='sold',hold_expires_at=NULL WHERE id=$1 AND status='held'",[item.seat_id]);
      for (let i=0;i<item.quantity;i++) await client.query('INSERT INTO tickets(order_item_id,ticket_no,qr_token) VALUES($1,$2,$3)',[item.id,makeNo('T'),makeToken()]);
    }
    await client.query("UPDATE orders SET status='paid',paid_at=NOW(),updated_at=NOW() WHERE id=$1",[order.id]);
    await client.query("INSERT INTO payment_transactions(order_id,channel,transaction_no,status,amount) VALUES($1,'dev_mock',$2,'success',$3)",[order.id,makeNo('DEV'),order.total_amount]);
    const tickets=await client.query('SELECT ticket_no,qr_token,status FROM tickets t JOIN order_items i ON i.id=t.order_item_id WHERE i.order_id=$1',[order.id]);
    await client.query('COMMIT');
    res.json({data:{orderNo:order.order_no,status:'paid',tickets:tickets.rows},notice:'开发环境模拟支付，不会产生真实扣款'});
  } catch(e) { await client.query('ROLLBACK'); throw e; } finally { client.release(); }
}));

router.use('/admin', requireAdmin);
router.get('/admin/dashboard', asyncRoute(async (_req,res) => {
  await cleanupExpiredOrders();
  const result=await db.query(`
    SELECT
      (SELECT COUNT(*)::int FROM events) AS events_total,
      (SELECT COUNT(*)::int FROM event_sessions WHERE status='on_sale' AND starts_at>NOW()) AS sessions_on_sale,
      (SELECT COUNT(*)::int FROM courses) AS courses_total,
      (SELECT COUNT(*)::int FROM orders) AS orders_total,
      (SELECT COUNT(*)::int FROM orders WHERE status='paid') AS orders_paid,
      (SELECT COUNT(*)::int FROM orders WHERE status='pending') AS orders_pending,
      (SELECT COALESCE(SUM(total_amount),0) FROM orders WHERE status='paid') AS revenue_total,
      (SELECT COUNT(*)::int FROM tickets WHERE status='valid') AS tickets_valid,
      (SELECT COUNT(*)::int FROM tickets WHERE status='used') AS tickets_checked_in,
      (SELECT COUNT(*)::int FROM course_bookings WHERE status='pending') AS course_bookings_pending
  `);
  res.json({data:result.rows[0]});
}));
router.get('/admin/sessions', asyncRoute(async (_req,res) => {
  const result=await db.query("SELECT s.*,e.title AS event_title FROM event_sessions s JOIN events e ON e.id=s.event_id ORDER BY s.starts_at DESC");
  res.json({data:result.rows});
}));
router.post('/admin/sessions', asyncRoute(async (req,res) => {
  const {eventId,title='',startsAt,endsAt,ticketMode='both',status='on_sale'}=req.body||{};
  if (!eventId || !text(startsAt,40) || Number.isNaN(Date.parse(startsAt)) || !['assigned_seat','tiered','both'].includes(ticketMode) || !['draft','on_sale','sold_out','cancelled','ended'].includes(status)) return res.status(400).json({error:'场次信息不完整'});
  const result=await db.query('INSERT INTO event_sessions(event_id,title,starts_at,ends_at,ticket_mode,status) VALUES($1,$2,$3,$4,$5,$6) RETURNING *',[eventId,title,startsAt,endsAt||null,ticketMode,status]);
  res.status(201).json({data:result.rows[0]});
}));
router.put('/admin/sessions/:id', asyncRoute(async (req,res) => {
  const {title='',startsAt,endsAt,ticketMode='both',status='on_sale'}=req.body||{};
  if (!text(startsAt,40) || Number.isNaN(Date.parse(startsAt)) || !['assigned_seat','tiered','both'].includes(ticketMode) || !['draft','on_sale','sold_out','cancelled','ended'].includes(status)) return res.status(400).json({error:'场次信息不完整'});
  const result=await db.query('UPDATE event_sessions SET title=$1,starts_at=$2,ends_at=$3,ticket_mode=$4,status=$5,updated_at=NOW() WHERE id=$6 RETURNING *',[title,startsAt,endsAt||null,ticketMode,status,req.params.id]);
  if (!result.rowCount) return res.status(404).json({error:'场次不存在'});
  res.json({data:result.rows[0]});
}));
router.delete('/admin/sessions/:id', asyncRoute(async (req,res) => {
  const result=await db.query('DELETE FROM event_sessions WHERE id=$1 AND NOT EXISTS(SELECT 1 FROM orders WHERE session_id=$1)',[req.params.id]);
  if (!result.rowCount) return res.status(409).json({error:'场次不存在或已有订单，不能删除'});
  res.json({deleted:true});
}));
router.get('/admin/sessions/:id/inventory', asyncRoute(async (req,res) => {
  await cleanupExpiredOrders();
  const [tiers,seats]=await Promise.all([
    db.query('SELECT * FROM ticket_tiers WHERE session_id=$1 ORDER BY sort_order,id',[req.params.id]),
    db.query('SELECT * FROM seats WHERE session_id=$1 ORDER BY section_name,row_label,seat_number',[req.params.id])
  ]);
  res.json({tiers:tiers.rows,seats:seats.rows});
}));
router.post('/admin/sessions/:id/tiers', asyncRoute(async (req,res) => {
  const {name,description='',price,totalQuantity,perOrderLimit=6,sortOrder=0}=req.body||{};
  if (!text(name,80) || !Number.isFinite(Number(price)) || Number(price)<0 || !Number.isInteger(Number(totalQuantity)) || Number(totalQuantity)<0 || !Number.isInteger(Number(perOrderLimit)) || Number(perOrderLimit)<1 || Number(perOrderLimit)>6) return res.status(400).json({error:'票档名称、价格、库存或每单限购数量不正确'});
  const result=await db.query('INSERT INTO ticket_tiers(session_id,name,description,price,total_quantity,per_order_limit,sort_order) VALUES($1,$2,$3,$4,$5,$6,$7) RETURNING *',[req.params.id,name.trim(),description,Number(price),Number(totalQuantity),Number(perOrderLimit),Number(sortOrder)]);
  res.status(201).json({data:result.rows[0]});
}));
router.put('/admin/tiers/:id', asyncRoute(async (req,res) => {
  const {name,description='',price,totalQuantity,perOrderLimit=6,active=true,sortOrder=0}=req.body||{};
  if (!text(name,80) || !Number.isFinite(Number(price)) || Number(price)<0 || !Number.isInteger(Number(totalQuantity)) || Number(totalQuantity)<0 || !Number.isInteger(Number(perOrderLimit)) || Number(perOrderLimit)<1 || Number(perOrderLimit)>6) return res.status(400).json({error:'票档名称、价格、库存或每单限购数量不正确'});
  const result=await db.query('UPDATE ticket_tiers SET name=$1,description=$2,price=$3,total_quantity=$4,per_order_limit=$5,active=$6,sort_order=$7 WHERE id=$8 AND total_quantity >= sold_quantity+reserved_quantity RETURNING *',[name.trim(),description,Number(price),Number(totalQuantity),Number(perOrderLimit),Boolean(active),Number(sortOrder),req.params.id]);
  if (!result.rowCount) return res.status(409).json({error:'票档不存在，或新库存低于已售与预留数量'});
  res.json({data:result.rows[0]});
}));
router.post('/admin/sessions/:id/seats/generate', asyncRoute(async (req,res) => {
  const {sectionName='默认区域',rows=10,seatsPerRow=12,price=128,rowPrefix=''}=req.body||{};
  const rowCount=Number(rows),colCount=Number(seatsPerRow);
  if (!Number.isInteger(rowCount)||rowCount<1||rowCount>40||!Number.isInteger(colCount)||colCount<1||colCount>40||!Number.isFinite(Number(price))||Number(price)<0) return res.status(400).json({error:'座位排数、每排座位数或票价不正确'});
  const client=await db.pool.connect();
  try {
    await client.query('BEGIN');
    const exists=await client.query('SELECT COUNT(*)::int AS n FROM seats WHERE session_id=$1 AND section_name=$2',[req.params.id,sectionName]);
    if (exists.rows[0].n>0) { await client.query('ROLLBACK'); return res.status(409).json({error:'该区域已有座位，请更换区域名称或先调整现有座位'}); }
    for(let r=1;r<=rowCount;r++) for(let c=1;c<=colCount;c++) {
      const row=String(rowPrefix)+r, code=String(sectionName)+'-'+row+'-'+c;
      await client.query('INSERT INTO seats(session_id,section_name,row_label,seat_number,seat_code,price) VALUES($1,$2,$3,$4,$5,$6)',[req.params.id,sectionName,row,String(c),code,Number(price)]);
    }
    await client.query('COMMIT');
    res.status(201).json({created:rowCount*colCount});
  } catch(e) { await client.query('ROLLBACK'); throw e; } finally { client.release(); }
}));
router.put('/admin/seats/:id', asyncRoute(async (req,res) => {
  const {price,status}=req.body||{};
  if (price!==undefined && (!Number.isFinite(Number(price))||Number(price)<0)) return res.status(400).json({error:'座位价格不正确'});
  if (status!==undefined && !['available','blocked'].includes(status)) return res.status(400).json({error:'仅可将未售座位设为可售或停用'});
  const result=await db.query("UPDATE seats SET price=COALESCE($1,price),status=COALESCE($2,status) WHERE id=$3 AND status IN ('available','blocked') RETURNING *",[price===undefined?null:Number(price),status||null,req.params.id]);
  if (!result.rowCount) return res.status(409).json({error:'座位不存在或已锁定/售出'});
  res.json({data:result.rows[0]});
}));
router.get('/admin/orders', asyncRoute(async (req,res) => {
  await cleanupExpiredOrders();
  const status=String(req.query.status||'');
  const params=[]; let where='';
  if(status){params.push(status);where='WHERE o.status=$1';}
  const result=await db.query(`SELECT o.*,s.starts_at,e.title AS event_title FROM orders o LEFT JOIN event_sessions s ON s.id=o.session_id LEFT JOIN events e ON e.id=s.event_id ${where} ORDER BY o.created_at DESC LIMIT 500`,params);
  res.json({data:result.rows});
}));
router.get('/admin/orders/:id', asyncRoute(async (req,res) => {
  const result=await db.query('SELECT o.*,s.starts_at,e.title AS event_title FROM orders o LEFT JOIN event_sessions s ON s.id=o.session_id LEFT JOIN events e ON e.id=s.event_id WHERE o.id::text=$1 OR o.order_no=$1',[req.params.id]);
  if(!result.rowCount)return res.status(404).json({error:'订单不存在'});
  const items=await db.query('SELECT * FROM order_items WHERE order_id=$1',[result.rows[0].id]);
  const tickets=await db.query('SELECT t.* FROM tickets t JOIN order_items i ON i.id=t.order_item_id WHERE i.order_id=$1',[result.rows[0].id]);
  res.json({order:result.rows[0],items:items.rows,tickets:tickets.rows});
}));
router.post('/admin/orders/:id/refund', asyncRoute(async (req,res) => {
  const client=await db.pool.connect();
  try{
    await client.query('BEGIN');
    const o=await client.query("SELECT * FROM orders WHERE id::text=$1 OR order_no=$1 FOR UPDATE",[req.params.id]);
    if(!o.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'订单不存在'});}
    if(o.rows[0].status!=='paid'){await client.query('ROLLBACK');return res.status(409).json({error:'只有已支付订单可以登记退款'});}
    const used=await client.query("SELECT COUNT(*)::int AS n FROM tickets t JOIN order_items i ON i.id=t.order_item_id WHERE i.order_id=$1 AND t.status='used'",[o.rows[0].id]);
    if(used.rows[0].n>0){await client.query('ROLLBACK');return res.status(409).json({error:'订单中已有核销门票，不能登记整单退款'});}
    const items=await client.query('SELECT * FROM order_items WHERE order_id=$1 FOR UPDATE',[o.rows[0].id]);
    for(const it of items.rows){
      if(it.tier_id) await client.query('UPDATE ticket_tiers SET sold_quantity=GREATEST(0,sold_quantity-$1) WHERE id=$2',[it.quantity,it.tier_id]);
      if(it.seat_id) await client.query("UPDATE seats SET status='available',hold_expires_at=NULL WHERE id=$1",[it.seat_id]);
    }
    await client.query("UPDATE tickets t SET status='refunded' FROM order_items i WHERE t.order_item_id=i.id AND i.order_id=$1",[o.rows[0].id]);
    await client.query("UPDATE orders SET status='refunded',updated_at=NOW() WHERE id=$1",[o.rows[0].id]);
    await client.query("UPDATE payment_transactions SET status='refunded',updated_at=NOW() WHERE order_id=$1",[o.rows[0].id]);
    await client.query('COMMIT'); res.json({refunded:true,notice:'已登记退款；实际资金退回仍需支付渠道退款接口'});
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}));
router.post('/admin/checkins/verify', asyncRoute(async (req,res) => {
  const token=String(req.body?.qrToken||'').trim();
  if(!token)return res.status(400).json({error:'请提供电子票核销码'});
  const client=await db.pool.connect();
  try{
    await client.query('BEGIN');
    const t=await client.query("SELECT t.id,t.ticket_no,t.status,o.order_no,o.contact_name,o.phone,e.title AS event_title,s.starts_at FROM tickets t JOIN order_items i ON i.id=t.order_item_id JOIN orders o ON o.id=i.order_id LEFT JOIN event_sessions s ON s.id=o.session_id LEFT JOIN events e ON e.id=s.event_id WHERE t.qr_token=$1 FOR UPDATE OF t",[token]);
    if(!t.rowCount){await client.query('ROLLBACK');return res.status(404).json({valid:false,error:'无效电子票'});}
    if(t.rows[0].status!=='valid'){await client.query('INSERT INTO checkin_logs(ticket_id,operator,result) VALUES($1,$2,$3)',[t.rows[0].id,req.admin?.username||'admin','rejected']);await client.query('COMMIT');return res.status(409).json({valid:false,error:t.rows[0].status==='used'?'该票已核销':'该票已失效',ticket:t.rows[0]});}
    await client.query("UPDATE tickets SET status='used',checked_in_at=NOW() WHERE id=$1",[t.rows[0].id]);
    await client.query("INSERT INTO checkin_logs(ticket_id,operator,result) VALUES($1,$2,'success')",[t.rows[0].id,req.admin?.username||'admin']);
    await client.query('COMMIT');res.json({valid:true,ticket:t.rows[0]});
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}));
router.patch('/admin/course-bookings/:id', asyncRoute(async (req,res) => {
  const status=String(req.body?.status||'');
  if(!['pending','contacted','cancelled'].includes(status))return res.status(400).json({error:'预约状态不正确'});
  const result=await db.query('UPDATE course_bookings SET status=$1,updated_at=NOW() WHERE id=$2 RETURNING *',[status,req.params.id]);
  if(!result.rowCount)return res.status(404).json({error:'预约记录不存在'});
  res.json({data:result.rows[0]});
}));

module.exports = router;
