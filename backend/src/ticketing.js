const express = require('express');
const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const db = require('./db');
const paymentProviders = require('./payment-providers');

const router = express.Router();
const asyncRoute = fn => (req,res,next) => Promise.resolve(fn(req,res,next)).catch(next);
const sms = require('./sms');
const { requireAdmin: adminAuth } = require('./auth');
const idOk = id => ['string','number'].includes(typeof id) && /^[1-9]\d*$/.test(id) && Number.isSafeInteger(Number(id));
const priceOk = price=>['string','number'].includes(typeof price) && /^\d{1,8}(\.\d{1,2})?$/.test(price);
router.param('id',(req,res,next,id)=>idOk(id)?next():res.status(400).json({error:'编号格式有误'}));
const userAuth = (req,res,next) => {
  const h = req.get('authorization') || '';
  try {
    const p = jwt.verify(h.startsWith('Bearer ') ? h.slice(7) : '', process.env.JWT_SECRET);
    if (p.role !== 'customer' || !p.userId) return res.status(401).json({error:'请先登录'});
    req.user = p;
    db.query('SELECT id FROM app_users WHERE id=$1 AND active', [p.userId])
      .then(r=>r.rowCount ? next() : res.status(401).json({error:'账户不可用'})).catch(next);
  } catch { return res.status(401).json({error:'请先登录'}); }
};

router.post('/auth/sms/send',asyncRoute(sms.send));
router.post('/auth/sms/verify',asyncRoute(sms.verify));

router.get('/ticketing/events/:id/ticket-types', asyncRoute(async(req,res)=>{
  const r=await db.query(
    `SELECT t.id,t.name,t.price,t.capacity-t.sold_count-t.held_count AS available
     FROM event_ticket_types t JOIN events e ON e.id=t.event_id
     WHERE t.event_id=$1 AND e.status='on_sale' AND e.starts_at>NOW() AND t.sale_enabled=TRUE ORDER BY t.price,t.id`,[req.params.id]);
  res.json({data:r.rows});
}));

router.get('/ticketing/events/:id/seats', asyncRoute(async(req,res)=>{
  const r=await db.query(
    `SELECT id,section_name,row_label,seat_label,seat_code,price,
      CASE WHEN status='held' AND hold_expires_at<NOW() THEN 'available' ELSE status END AS status
     FROM event_seats WHERE event_id=$1 AND EXISTS(SELECT 1 FROM events WHERE id=$1 AND status='on_sale' AND starts_at>NOW()) ORDER BY section_name,row_label,seat_label`,[req.params.id]);
  res.json({data:r.rows});
}));

router.post('/ticketing/orders', userAuth, asyncRoute(async(req,res)=>{
  const {eventId,ticketTypeId,quantity=1,seatIds=[],requestId=null,expectedCents}=req.body||{};
  if(!idOk(eventId)||(ticketTypeId!=null&&!idOk(ticketTypeId))||(requestId!==null&&(typeof requestId!=='string'||!/^[a-f0-9]{32}$/.test(requestId))) ||
    (expectedCents!==undefined&&(!Number.isSafeInteger(expectedCents)||expectedCents<0)))return res.status(400).json({error:'提交数据无效'});
  if (!eventId || !Number.isInteger(quantity) || quantity<1 || quantity>8 || !Array.isArray(seatIds) || seatIds.length>8 || !seatIds.every(idOk))
    return res.status(400).json({error:'订单参数不正确'});
  if ((ticketTypeId && seatIds.length) || (!ticketTypeId && seatIds.length!==quantity))
    return res.status(400).json({error:'请选择票档或对应数量的座位'});
  const client=await db.pool.connect();
  try {
    await client.query('BEGIN');
    const digest=crypto.createHash('sha256').update(JSON.stringify([eventId,ticketTypeId,quantity,seatIds,expectedCents])).digest('hex');
    if(requestId){
      await client.query('SELECT pg_advisory_xact_lock(hashtext($1))',[req.user.userId+':'+requestId]);
      const existing=await client.query('SELECT id,order_no,total_amount,status,expires_at,request_hash FROM ticket_orders WHERE user_id=$1 AND request_id=$2',[req.user.userId,requestId]);
      if(existing.rowCount){
        await client.query('ROLLBACK');
        const {request_hash,...data}=existing.rows[0];
        if(request_hash!==digest)return res.status(409).json({error:'购票选择已变更，请重新提交'});
        return res.json({data});
      }
    }
    const ev=await client.query(`SELECT id,ticket_mode FROM events WHERE id=$1 AND status='on_sale' AND starts_at>NOW() FOR SHARE`,[eventId]);
    if(!ev.rowCount) { await client.query('ROLLBACK'); return res.status(404).json({error:'演出不存在或已停止售票'}); }
    if(ticketTypeId && ev.rows[0].ticket_mode==='assigned_seat') { await client.query('ROLLBACK'); return res.status(400).json({error:'该演出仅支持指定座位购票'}); }
    if(seatIds.length && ev.rows[0].ticket_mode==='tiered') { await client.query('ROLLBACK'); return res.status(400).json({error:'该演出仅支持按票档购票'}); }
    let items=[],total=0;
    if(ticketTypeId){
      const t=await client.query(`SELECT * FROM event_ticket_types WHERE id=$1 AND event_id=$2 AND sale_enabled=TRUE FOR UPDATE`,[ticketTypeId,eventId]);
      if(!t.rowCount) { await client.query('ROLLBACK'); return res.status(404).json({error:'票档不存在'}); }
      const x=t.rows[0], available=Number(x.capacity)-Number(x.sold_count)-Number(x.held_count);
      if(available<quantity) { await client.query('ROLLBACK'); return res.status(409).json({error:'余票不足，请重新选择'}); }
      await client.query('UPDATE event_ticket_types SET held_count=held_count+$1 WHERE id=$2',[quantity,ticketTypeId]);
      total=Number(x.price)*quantity; items=[{ticketTypeId,name:x.name,price:x.price,quantity}];
    } else {
      const ids=[...new Set(seatIds.map(Number))];
      if(ids.length!==quantity || ids.some(x=>!Number.isInteger(x))) { await client.query('ROLLBACK'); return res.status(400).json({error:'座位选择重复或无效'}); }
      const s=await client.query(`SELECT * FROM event_seats WHERE event_id=$1 AND id=ANY($2::bigint[]) ORDER BY id FOR UPDATE`,[eventId,ids]);
      if(s.rowCount!==quantity || s.rows.some(x=>!(x.status==='available'||(x.status==='held'&&x.hold_expires_at&&new Date(x.hold_expires_at)<new Date())))) {
        await client.query('ROLLBACK'); return res.status(409).json({error:'所选座位已被占用，请重新选座'});
      }
      total=s.rows.reduce((n,x)=>n+Number(x.price),0);
      items=s.rows.map(x=>({seatId:x.id,name:x.seat_code,price:x.price,quantity:1}));
    }
    const cents=Math.round(total*100);
    if(expectedCents!==undefined && cents!==expectedCents){
      await client.query('ROLLBACK');return res.status(409).json({error:'票价已变动，请重新选择'});
    }
    if(cents>9999999999){await client.query('ROLLBACK');return res.status(400).json({error:'订单金额超限'});}
    const orderNo=(db.isPractice?'LAB':'RH')+Date.now().toString()+crypto.randomBytes(3).toString('hex').toUpperCase();
    const order=await client.query(
      `INSERT INTO ticket_orders(order_no,user_id,event_id,total_amount,request_id,request_hash,expires_at)
       VALUES($1,$2,$3,$4,$5,$6,NOW()+INTERVAL '15 minutes') RETURNING id,order_no,status,total_amount,expires_at`,
      [orderNo,req.user.userId,eventId,cents/100,requestId,digest]);
    for(const it of items){
      await client.query(
        `INSERT INTO ticket_order_items(order_id,ticket_type_id,seat_id,item_name,unit_price,quantity)
         VALUES($1,$2,$3,$4,$5,$6) RETURNING id`,
        [order.rows[0].id,it.ticketTypeId||null,it.seatId||null,it.name,it.price,it.quantity]);
      if(it.seatId) await client.query(`UPDATE event_seats SET status='held',hold_order_id=$1,hold_expires_at=NOW()+INTERVAL '15 minutes' WHERE id=$2`,[order.rows[0].id,it.seatId]);
    }
    // Only prices read under inventory locks may authorize a zero-cost issue.
    if(cents===0){
      await issueTickets(client,order.rows[0]);
      order.rows[0].status='paid';
    }
    await client.query('COMMIT');
    res.status(201).json({data:order.rows[0]});
  } catch(e) { await client.query('ROLLBACK'); throw e; } finally { client.release(); }
}));


// Only the standalone, embedded rehearsal database provides this adapter.
// The regular PostgreSQL service never registers this route.
if(db.isPractice===true)router.post('/ticketing/orders/:id/practice-issue',userAuth,asyncRoute(async(req,res)=>{
 const c=await db.pool.connect();
 try{
   await c.query('BEGIN');
   const r=await c.query("SELECT id,status,expires_at,order_no FROM ticket_orders WHERE id=$1 AND user_id=$2 FOR UPDATE",[req.params.id,req.user.userId]);
   const order=r.rows[0];
   if(!order||!order.order_no.startsWith('LAB')){await c.query('ROLLBACK');return res.status(404).json({error:'联调订单不存在'})}
   if(order.status!=='paid'){
     if(order.status!=='pending_payment'||new Date(order.expires_at)<=new Date()){
       await c.query('ROLLBACK');return res.status(409).json({error:'该联调订单已取消或过期'});
     }
     await issueTickets(c,order);
   }
   await c.query('COMMIT');res.json({data:{status:'paid',simulation:true}});
 }catch(e){await c.query('ROLLBACK');throw e}finally{c.release()}
}));

router.post('/ticketing/orders/:id/payments',userAuth,asyncRoute(async(req,res)=>{
  const provider=req.body?.provider;
  if(!['wechat','alipay'].includes(provider))return res.status(400).json({error:'请选择微信支付或支付宝'});
  const found=await db.query(
    "SELECT o.id,o.order_no,o.status,o.total_amount,o.expires_at,e.title AS event_title FROM ticket_orders o JOIN events e ON e.id=o.event_id WHERE o.id=$1 AND o.user_id=$2",
    [req.params.id,req.user.userId]);
  if(!found.rowCount)return res.status(404).json({error:'订单不存在'});
  const order=found.rows[0];
  if(order.status!=='pending_payment'||new Date(order.expires_at)<=new Date())return res.status(409).json({error:'订单已过期或不可支付'});
  if(!paymentProviders.channels().includes(provider))return res.status(503).json({error:'场馆暂未开通此支付方式'});
  const existing=await db.query("SELECT qr_code_url,status,expires_at FROM payment_attempts WHERE order_id=$1 AND provider=$2",[order.id,provider]);
  if(existing.rowCount&&existing.rows[0].status==='created'&&new Date(existing.rows[0].expires_at)>new Date()){
    return res.json({data:{provider,qrCodeUrl:existing.rows[0].qr_code_url,expiresAt:existing.rows[0].expires_at}});
  }
  const created=provider==='wechat'
    ? await paymentProviders.createWechatNative(order,order.event_title)
    : await paymentProviders.createAlipayPrecreate(order,order.event_title);
  const saved=await db.query(
    `INSERT INTO payment_attempts(order_id,provider,provider_trade_no,qr_code_url,status,expires_at,raw_response)
     VALUES($1,$2,$3,$4,'created',$5,$6::jsonb)
     ON CONFLICT(order_id,provider) DO UPDATE SET provider_trade_no=EXCLUDED.provider_trade_no,
       qr_code_url=EXCLUDED.qr_code_url,status='created',expires_at=EXCLUDED.expires_at,
       raw_response=EXCLUDED.raw_response,updated_at=NOW()
     WHERE payment_attempts.status<>'paid'
     RETURNING qr_code_url,status,expires_at`,
    [order.id,provider,created.providerTradeNo,created.qrCodeUrl,order.expires_at,JSON.stringify(created.raw)]);
  if(!saved.rowCount)return res.status(409).json({error:'该渠道订单已支付，请刷新订单状态'});
  res.status(201).json({data:{provider,qrCodeUrl:saved.rows[0].qr_code_url,expiresAt:saved.rows[0].expires_at}});
}));

router.get('/ticketing/orders/:id', userAuth, asyncRoute(async(req,res)=>{
  const order=await db.query(
    `SELECT o.id,o.order_no,o.status,o.total_amount,o.expires_at,o.created_at,o.updated_at,
      e.title AS event_title,e.starts_at,e.venue
     FROM ticket_orders o JOIN events e ON e.id=o.event_id
     WHERE o.id=$1 AND o.user_id=$2`,
    [req.params.id,req.user.userId]);
  if(!order.rowCount)return res.status(404).json({error:'订单不存在'});
  const items=await db.query(
    `SELECT id,item_name,unit_price,quantity,ticket_type_id,seat_id
     FROM ticket_order_items WHERE order_id=$1 ORDER BY id`,
    [req.params.id]);
  res.json({data:{...order.rows[0],items:items.rows,channels:paymentProviders.channels()}});
}));
router.get('/ticketing/orders', userAuth, asyncRoute(async(req,res)=>{
  const r=await db.query(
    `SELECT o.id,o.order_no,o.status,o.total_amount,o.expires_at,o.created_at,e.title AS event_title,e.starts_at
     FROM ticket_orders o JOIN events e ON e.id=o.event_id WHERE o.user_id=$1 ORDER BY o.created_at DESC LIMIT 100`,
    [req.user.userId]);
  res.json({data:r.rows});
}));
// Admin inventory views and management.
router.get('/admin/ticketing/events/:id/ticket-types',adminAuth,asyncRoute(async(req,res)=>{
 const r=await db.query("SELECT id,event_id,name,price,capacity,sold_count,held_count,capacity-sold_count-held_count AS available,sale_enabled FROM event_ticket_types WHERE event_id=$1 ORDER BY price,id",[req.params.id]);
 res.json({data:r.rows});
}));
router.get('/admin/ticketing/events/:id/seats',adminAuth,asyncRoute(async(req,res)=>{
 const r=await db.query("SELECT id,section_name,row_label,seat_label,seat_code,price,status,hold_expires_at FROM event_seats WHERE event_id=$1 ORDER BY section_name,row_label,seat_label",[req.params.id]);
 res.json({data:r.rows});
}));

router.post('/admin/ticketing/events/:id/seats',adminAuth,asyncRoute(async(req,res)=>{
 const seats=req.body?.seats;
 if(!Array.isArray(seats)||seats.length<1||seats.length>1000)return res.status(400).json({error:'请一次导入1至1000个座位'});
 const seen=new Set();
 for(const x of seats){
   if(!x||typeof x.sectionName!=='string'||!x.sectionName.trim()||typeof x.rowLabel!=='string'||!x.rowLabel.trim()||
      typeof x.seatLabel!=='string'||!x.seatLabel.trim()||typeof x.seatCode!=='string'||!x.seatCode.trim()||
      !priceOk(x.price)||x.sectionName.trim().length>80||x.rowLabel.trim().length>20||x.seatLabel.trim().length>20||x.seatCode.trim().length>50)return res.status(400).json({error:'座位区域、排号、座号、编码或价格不正确'});
   const code=x.seatCode.trim();if(seen.has(code))return res.status(400).json({error:'导入数据中存在重复座位编码：'+code});seen.add(code);
 }
 const client=await db.pool.connect();
 try{
   await client.query('BEGIN');
   const ev=await client.query('SELECT id FROM events WHERE id=$1 FOR UPDATE',[req.params.id]);
   if(!ev.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'演出不存在'});}
   const existing=await client.query('SELECT section_name,row_label,seat_label FROM event_seats WHERE event_id=$1',[req.params.id]);
   const seatKey=(z,r,n)=>JSON.stringify([z,r,n].map(v=>v.trim().normalize('NFKC').replace(/^0+(?=[0-9])/,'').toLowerCase()));
   const assigned=new Set(existing.rows.map(x=>seatKey(x.section_name,x.row_label,x.seat_label)));
   for(const x of seats){
     const identity=seatKey(x.sectionName,x.rowLabel,x.seatLabel);
     if(assigned.has(identity)){await client.query('ROLLBACK');return res.status(409).json({error:'区域、排号和座号重复，请检查 '+x.seatCode})}
     assigned.add(identity);
   }
   for(const x of seats)await client.query(
     'INSERT INTO event_seats(event_id,section_name,row_label,seat_label,seat_code,price) VALUES($1,$2,$3,$4,$5,$6)',
     [req.params.id,x.sectionName.trim(),x.rowLabel.trim(),x.seatLabel.trim(),x.seatCode.trim(),Number(x.price)]);
   await client.query('COMMIT');
   res.status(201).json({created:seats.length});
 }catch(e){await client.query('ROLLBACK');if(e.code==='23505')return res.status(409).json({error:'该演出已存在相同座位编码'});throw e;}finally{client.release();}
}));
router.put('/admin/course-bookings/:id/status',adminAuth,asyncRoute(async(req,res)=>{
 const {status}=req.body||{};
 if(!['pending','contacted','cancelled'].includes(status))return res.status(400).json({error:'预约状态不正确'});
 const r=await db.query("UPDATE course_bookings SET status=$1 WHERE id=$2 AND status<>'cancelled' RETURNING id,status",[status,req.params.id]);
 if(!r.rowCount)return res.status(409).json({error:'预约已取消或不存在，请刷新列表'});
 res.json({data:r.rows[0]});
}));
router.put('/admin/ticketing/seats/:id/status',adminAuth,asyncRoute(async(req,res)=>{
 const {status}=req.body||{}; if(!['available','blocked'].includes(status))return res.status(400).json({error:'仅可将座位设为可售或停用'});
 const r=await db.query("UPDATE event_seats SET status=$1,hold_order_id=NULL,hold_expires_at=NULL WHERE id=$2 AND status IN ('available','blocked') RETURNING *",[status,req.params.id]);
 if(!r.rowCount)return res.status(409).json({error:'座位不存在或已被锁定/售出'}); res.json({data:r.rows[0]});
}));
router.get('/admin/ticketing/orders',adminAuth,asyncRoute(async(req,res)=>{
 const r=await db.query("SELECT o.id,o.order_no,o.status,o.total_amount,o.created_at,o.expires_at,o.event_id,u.phone,u.display_name,e.title AS event_title,e.starts_at,(SELECT string_agg(i.item_name||' × '||i.quantity, '、' ORDER BY i.id) FROM ticket_order_items i WHERE i.order_id=o.id) AS items FROM ticket_orders o JOIN app_users u ON u.id=o.user_id JOIN events e ON e.id=o.event_id ORDER BY o.created_at DESC LIMIT 500");
 res.json({data:r.rows});
}));
router.post('/admin/ticketing/events/:id/ticket-types',adminAuth,asyncRoute(async(req,res)=>{
 const {name,price,capacity}=req.body||{};
 if(typeof name!=='string'||!name.trim()||!priceOk(price)||!Number.isInteger(capacity)||capacity<0)return res.status(400).json({error:'票档名称、价格或库存不正确'});
 const ev=await db.query('SELECT id FROM events WHERE id=$1',[req.params.id]); if(!ev.rowCount)return res.status(404).json({error:'演出不存在'});
 const r=await db.query('INSERT INTO event_ticket_types(event_id,name,price,capacity) VALUES($1,$2,$3,$4) RETURNING *',[req.params.id,name.trim(),price,capacity]); res.status(201).json({data:r.rows[0]});
}));
router.put('/admin/ticketing/ticket-types/:id',adminAuth,asyncRoute(async(req,res)=>{
 const {name,price,capacity,saleEnabled}=req.body||{};
 if(typeof name!=='string'||!name.trim()||!priceOk(price)||!Number.isInteger(capacity)||capacity<0)return res.status(400).json({error:'票档字段不正确'});
 const r=await db.query('UPDATE event_ticket_types SET name=$1,price=$2,capacity=$3,sale_enabled=$4 WHERE id=$5 AND $3>=sold_count+held_count RETURNING *',[name.trim(),price,capacity,saleEnabled!==false,req.params.id]);
 if(!r.rowCount)return res.status(409).json({error:'票档不存在或库存低于已售及锁定数量'}); res.json({data:r.rows[0]});
}));


/* Customer profile and course booking history. */
router.get('/me', userAuth, asyncRoute(async(req,res)=>{
  const r=await db.query('SELECT id,phone,display_name,created_at FROM app_users WHERE id=$1 AND active=TRUE',[req.user.userId]);
  if(!r.rowCount)return res.status(404).json({error:'会员账户不存在'});
  res.json({data:r.rows[0]});
}));
router.patch('/me', userAuth, asyncRoute(async(req,res)=>{
  const name=req.body?.displayName;
  if(typeof name!=='string'||name.trim().length<1||name.trim().length>100)return res.status(400).json({error:'姓名需为1至100个字符'});
  const r=await db.query('UPDATE app_users SET display_name=$1 WHERE id=$2 AND active=TRUE RETURNING id,phone,display_name,created_at',[name.trim(),req.user.userId]);
  if(!r.rowCount)return res.status(404).json({error:'会员账户不存在'});
  res.json({data:r.rows[0]});
}));
router.post('/courses/:id/bookings', userAuth, asyncRoute(async(req,res)=>{
  const {contactName,phone,note=''}=req.body||{};
  if(typeof contactName!=='string'||!contactName.trim()||contactName.trim().length>100||
     typeof phone!=='string'||!/^1[3-9]\d{9}$/.test(phone)||
     typeof note!=='string'||note.length>1000)return res.status(400).json({error:'请填写有效的学员姓名、手机号和备注'});
  const course=await db.query("SELECT id FROM courses WHERE id=$1 AND status='enrolling'",[req.params.id]);
  if(!course.rowCount)return res.status(404).json({error:'课程不存在或暂未开放预约'});
  const r=await db.query(
    "INSERT INTO course_bookings(course_id,user_id,contact_name,phone,note) VALUES($1,$2,$3,$4,$5) RETURNING id,status,created_at",
    [req.params.id,req.user.userId,contactName.trim(),phone.trim(),note.trim()]);
  res.status(201).json({data:r.rows[0]});
}));
router.get('/course-bookings', userAuth, asyncRoute(async(req,res)=>{
  const r=await db.query(
    `SELECT b.id,b.contact_name,b.phone,b.note,b.status,b.created_at,c.id AS course_id,c.title AS course_title
     FROM course_bookings b JOIN courses c ON c.id=b.course_id
     WHERE b.user_id=$1 ORDER BY b.created_at DESC LIMIT 100`,[req.user.userId]);
  res.json({data:r.rows});
}));
router.post('/course-bookings/:id/cancel', userAuth, asyncRoute(async(req,res)=>{
  const r=await db.query(
    "UPDATE course_bookings SET status='cancelled' WHERE id=$1 AND user_id=$2 AND status='pending' RETURNING id,status",
    [req.params.id,req.user.userId]);
  if(!r.rowCount)return res.status(409).json({error:'预约不存在、已处理或无法取消，请联系客服'});
  res.json({data:r.rows[0]});
}));


/* Order lifecycle, ticket issuance and payment-provider callback. */
router.post('/ticketing/orders/:id/cancel', userAuth, asyncRoute(async(req,res)=>{
  const client=await db.pool.connect();
  try{
    await client.query('BEGIN');
    const order=await client.query("SELECT id,status,expires_at FROM ticket_orders WHERE id=$1 AND user_id=$2 FOR UPDATE",[req.params.id,req.user.userId]);
    if(!order.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'订单不存在'});}
    if(order.rows[0].status!=='pending_payment'){await client.query('ROLLBACK');return res.status(409).json({error:'只有待支付订单可以取消'});}
    const items=await client.query('SELECT ticket_type_id,seat_id,quantity FROM ticket_order_items WHERE order_id=$1',[req.params.id]);
    for(const item of items.rows){
      if(item.ticket_type_id)await client.query('UPDATE event_ticket_types SET held_count=GREATEST(0,held_count-$1) WHERE id=$2',[item.quantity,item.ticket_type_id]);
      if(item.seat_id)await client.query("UPDATE event_seats SET status='available',hold_order_id=NULL,hold_expires_at=NULL WHERE id=$1 AND hold_order_id=$2 AND status='held'",[item.seat_id,req.params.id]);
    }
    const updated=await client.query("UPDATE ticket_orders SET status='cancelled',updated_at=NOW() WHERE id=$1 RETURNING id,order_no,status",[req.params.id]);
    await client.query('COMMIT');
    res.json({data:updated.rows[0]});
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}));

router.get('/ticketing/tickets',userAuth,asyncRoute(async(req,res)=>{
  const r=await db.query(
    `SELECT t.id,t.ticket_code,t.status,t.used_at,t.created_at,
      o.order_no,e.title AS event_title,e.starts_at,e.venue,i.item_name
     FROM issued_tickets t JOIN ticket_order_items i ON i.id=t.order_item_id
     JOIN ticket_orders o ON o.id=i.order_id JOIN events e ON e.id=o.event_id
     WHERE o.user_id=$1 ORDER BY t.created_at DESC LIMIT 200`,[req.user.userId]);
  res.json({data:r.rows});
}));


async function issueTickets(client,o){
    const items=await client.query('SELECT id,ticket_type_id,seat_id,quantity FROM ticket_order_items WHERE order_id=$1 ORDER BY id',[o.id]);
    for(const item of items.rows){
      if(item.ticket_type_id){
        const inv=await client.query('UPDATE event_ticket_types SET held_count=held_count-$1,sold_count=sold_count+$1 WHERE id=$2 AND held_count >= $1 RETURNING id',[item.quantity,item.ticket_type_id]);
        if(!inv.rowCount)throw new Error('票档锁定库存异常，需人工核查');
      }
      if(item.seat_id){
        const seat=await client.query("UPDATE event_seats SET status='sold',hold_order_id=NULL,hold_expires_at=NULL WHERE id=$1 AND hold_order_id=$2 AND status='held' RETURNING id",[item.seat_id,o.id]);
        if(!seat.rowCount)throw new Error('座位锁定状态异常，需人工核查');
      }
      for(let n=0;n<item.quantity;n++)await client.query('INSERT INTO issued_tickets(order_item_id,ticket_code) VALUES($1,$2)',[item.id,(db.isPractice?'LAB-':'')+crypto.randomBytes(18).toString('hex').toUpperCase()]);
    }
    await client.query("UPDATE ticket_orders SET status='paid',paid_at=NOW(),updated_at=NOW() WHERE id=$1",[o.id]);
}

async function settleVerifiedPayment(provider,orderNo,transactionId,amount,rawBody){
  const client=await db.pool.connect();
  try{
    await client.query('BEGIN');
    const order=await client.query("SELECT id,order_no,status,total_amount,expires_at FROM ticket_orders WHERE order_no=$1 FOR UPDATE",[orderNo]);
    if(!order.rowCount||typeof transactionId!=='string'||!transactionId.trim())throw new Error('订单或流水不存在');
    const o=order.rows[0];
    if(Number(o.total_amount)!==Number(amount)||!(Number(amount)>0))throw new Error('支付金额与订单金额不一致');
    const prior=await client.query('SELECT order_id FROM payment_events WHERE provider=$1 AND provider_transaction_id=$2',[provider,transactionId]);
    if(prior.rowCount){
      if(String(prior.rows[0].order_id)!==String(o.id))throw new Error('支付流水已关联其他订单');
      await client.query('COMMIT');return {idempotent:true};
    }

    if(o.status!=='pending_payment'||new Date(o.expires_at)<=new Date())throw new Error('订单已过期或已取消，需人工核实退款');
    await client.query('INSERT INTO payment_events(provider,provider_transaction_id,order_id,amount,payload_hash) VALUES($1,$2,$3,$4,$5)',
      [provider,transactionId,o.id,amount,crypto.createHash('sha256').update(rawBody).digest('hex')]);
    await issueTickets(client,o);
    await client.query("UPDATE payment_attempts SET status='paid',provider_trade_no=COALESCE(provider_trade_no,$1),updated_at=NOW() WHERE order_id=$2 AND provider=$3",[transactionId,o.id,provider]);
    await client.query('COMMIT');return {issued:true};
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}

router.post('/webhooks/wechat',asyncRoute(async(req,res)=>{
  if(!req.rawBody||!paymentProviders.verifyWechatNotification(req.headers,req.rawBody))return res.status(401).json({code:'FAIL',message:'签名验证失败'});
  try{
    const notification=req.body;
    if(notification.event_type!=='TRANSACTION.SUCCESS')return res.json({code:'SUCCESS',message:'已接收非成功通知'});
    const data=paymentProviders.decryptWechatResource(notification.resource);
    if(data.appid!==process.env.WECHAT_PAY_APP_ID||data.mchid!==process.env.WECHAT_PAY_MCH_ID||data.trade_state!=='SUCCESS'||data.amount?.currency!=='CNY')return res.status(400).json({code:'FAIL',message:'商户或交易信息不匹配'});
    const amount=paymentProviders.amountYuan(data.amount?.total);
    await settleVerifiedPayment('wechat',data.out_trade_no,data.transaction_id,amount,req.rawBody);
    return res.json({code:'SUCCESS',message:'成功'});
  }catch(e){console.error('WeChat payment notification failed:',e.message);return res.status(500).json({code:'FAIL',message:'处理失败'});}
}));

router.post('/webhooks/alipay',asyncRoute(async(req,res)=>{
  try{
    if(!paymentProviders.verifyAlipayNotification(req.body||{}))return res.status(401).send('failure');
    const p=req.body;
    if(p.app_id!==process.env.ALIPAY_APP_ID||p.sign_type!=='RSA2')return res.status(400).send('failure');
    if(!['TRADE_SUCCESS','TRADE_FINISHED'].includes(p.trade_status))return res.send('success');
    await settleVerifiedPayment('alipay',p.out_trade_no,p.trade_no,Number(p.total_amount),req.rawBody||Buffer.from(JSON.stringify(p)));
    return res.send('success');
  }catch(e){console.error('Alipay payment notification failed:',e.message);return res.status(500).send('failure');}
}));

router.get('/admin/ticketing/tickets',adminAuth,asyncRoute(async(req,res)=>{
  const r=await db.query(
    `SELECT t.id,t.ticket_code,t.status,t.used_at,t.created_at,o.order_no,u.phone,e.id AS event_id,e.starts_at,e.title AS event_title,i.item_name
     FROM issued_tickets t JOIN ticket_order_items i ON i.id=t.order_item_id
     JOIN ticket_orders o ON o.id=i.order_id JOIN app_users u ON u.id=o.user_id
     JOIN events e ON e.id=o.event_id ORDER BY t.created_at DESC LIMIT 1000`);
  res.json({data:r.rows});
}));
router.post('/admin/ticketing/tickets/:code/checkin',adminAuth,asyncRoute(async(req,res)=>{
  const code=req.params.code.toUpperCase();
  const eventId=req.body?.eventId??null;
  if(!(db.isPractice?/^LAB-[0-9A-F]{36}$/:/^[0-9A-F]{36}$/).test(code)||(db.isPractice&&eventId===null)||(eventId!==null&&!idOk(eventId)))return res.status(400).json({error:db.isPractice?'请选择场次并使用本台电脑签发的联调票':'请出示正式电子票，体验票不能入场'});
  const r=await db.query(`
    UPDATE issued_tickets t SET status='used', used_at=NOW()
    FROM ticket_order_items i JOIN ticket_orders o ON i.order_id=o.id JOIN events e ON o.event_id=e.id
    WHERE t.order_item_id=i.id AND t.ticket_code=$1 AND t.status='valid' AND o.status='paid'
      AND ($2::bigint IS NULL OR e.id=$2) AND e.status IN ('on_sale','sold_out')
    RETURNING t.id,t.ticket_code,t.status,t.used_at,e.title AS event_title,i.item_name`,[code,eventId]);
  if(!r.rowCount){
    const prior=await db.query('SELECT status FROM issued_tickets WHERE ticket_code=$1',[code]);
    if(!prior.rowCount)return res.status(404).json({error:'未找到此电子票'});
    const status=prior.rows[0].status;
    return res.status(409).json({error:status==='used'?'此票已核销，请勿重复放行':status==='void'?'此票已作废':'场次不符或当前不可入场'});
  }
  res.json({data:r.rows[0]});
}));

module.exports = router;
