require('dotenv').config();
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const rateLimit = require('express-rate-limit');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('./db');
const { requireAdmin } = require('./auth');
const ticketingRoutes = require('./ticketing');
const { startOrderExpiryWorker } = require('./order-expiry-worker');

const app = express();
const port = Number(process.env.PORT || 4000);
if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  throw new Error('JWT_SECRET must be set to a random secret of at least 32 characters');
}

const allowedOrigins = (process.env.CORS_ORIGINS || '').split(',').map(x => x.trim()).filter(Boolean);
app.use(helmet());
app.use('/api',(_req,res,next)=>{res.set('Cache-Control','no-store');next()});
app.use(cors({ origin(origin, callback) {
  if (!origin || allowedOrigins.includes(origin)) return callback(null, true);
  return callback(new Error('Origin not allowed by CORS'));
} }));
app.use(express.urlencoded({ extended: false, limit: '1mb', verify: (req, _res, buffer) => { req.rawBody = Buffer.from(buffer); } }));
app.use(express.json({ limit: '1mb', verify: (req, _res, buffer) => { req.rawBody = Buffer.from(buffer); } }));
app.use('/api/admin/login', rateLimit({ windowMs: 15 * 60 * 1000, limit: 10, standardHeaders: true, legacyHeaders: false }));
app.use('/api/auth/sms/verify', rateLimit({windowMs:15*60*1000,limit:20,standardHeaders:true,legacyHeaders:false}));
app.use('/api/auth/sms/send', rateLimit({ windowMs: 15 * 60 * 1000, limit: 5, standardHeaders: true, legacyHeaders: false }));

const asyncRoute = fn => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
const statuses = ['draft', 'preparing', 'on_sale', 'sold_out', 'ended'];
const modes = ['assigned_seat', 'tiered', 'both'];
const courseStatuses = ['enrolling', 'closed', 'ended'];
const text = (v, max = 180) => typeof v === 'string' && v.trim().length > 0 && v.trim().length <= max;
const optionalText = (v, max = 5000) => v == null || (typeof v === 'string' && v.length <= max);

app.get('/api/health', asyncRoute(async (_req, res) => {
  await db.query('SELECT 1');
  res.json({ ok: true, service: 'rhine-arts-hall-api', database: 'connected', mode: db.isPractice?'practice':'venue' });
}));

app.post('/api/admin/login', asyncRoute(async (req, res) => {
  const { username, password } = req.body || {};
  if (!text(username, 80) || typeof password !== 'string' || !password) return res.status(400).json({ error: '请输入用户名和密码' });
  let valid = false;
  const configuredUser = process.env.ADMIN_USERNAME;
  const configuredHash = process.env.ADMIN_PASSWORD_HASH;
  if (configuredUser && configuredHash && username === configuredUser) valid = await bcrypt.compare(password, configuredHash);
  if (!valid) {
    const row = await db.query('SELECT id, username, password_hash FROM admin_users WHERE username = $1 AND active = TRUE', [username]);
    if (row.rowCount) valid = await bcrypt.compare(password, row.rows[0].password_hash);
  }
  if (!valid) return res.status(401).json({ error: '用户名或密码错误' });
  const token = jwt.sign({ role: 'admin', username }, process.env.JWT_SECRET, { expiresIn: '8h', issuer: 'rhine-api' });
  res.json({ token, tokenType: 'Bearer', expiresIn: 28800, admin: { username } });
}));

app.get('/api/events', asyncRoute(async (req, res) => {
  const result = await db.query(
    `SELECT id, title, category, description, venue, starts_at, base_price, ticket_mode, status, poster_url
     FROM events WHERE status = 'on_sale' AND starts_at >= NOW() ORDER BY starts_at ASC LIMIT 100`);
  res.json({ data: result.rows });
}));
app.get('/api/events/:id', asyncRoute(async (req, res) => {
  const result = await db.query(`SELECT id,title,category,description,venue,starts_at,base_price,ticket_mode,status,poster_url FROM events WHERE id=$1 AND status='on_sale'`, [req.params.id]);
  if (!result.rowCount) return res.status(404).json({ error: '演出不存在或尚未开售' });
  res.json({ data: result.rows[0] });
}));
app.get('/api/courses', asyncRoute(async (_req, res) => {
  const result = await db.query(`SELECT id,title,category,description,price_label,status FROM courses WHERE status='enrolling' ORDER BY created_at DESC`);
  res.json({ data: result.rows });
}));
app.use('/api', ticketingRoutes);

app.use('/api/admin', requireAdmin);
app.get('/api/admin/overview',asyncRoute(async(_req,res)=>{
 const totals=await db.query(`SELECT
   (SELECT COUNT(*) FROM events WHERE status='on_sale' AND starts_at>NOW()) as shows,
   (SELECT COUNT(*) FROM ticket_orders WHERE status='pending_payment' AND expires_at>NOW()) AS waiting,
   (SELECT COUNT(*) FROM course_bookings WHERE status='pending') AS bookings,
   (SELECT COUNT(*) FROM issued_tickets WHERE status<>'void') AS issued,
   (SELECT COUNT(*) FROM issued_tickets WHERE status='used') AS admitted,
   (SELECT COALESCE(SUM(total_amount),0) FROM ticket_orders WHERE status='paid') AS total`);
 const events=await db.query(`SELECT e.id,e.title,e.starts_at,e.venue,e.status,
   COUNT(t.id) FILTER(WHERE t.status='used') AS used,
   COUNT(t.id) FILTER(WHERE t.status IN ('valid','used')) AS issued
   FROM events e LEFT JOIN ticket_orders o ON o.event_id=e.id LEFT JOIN ticket_order_items i ON i.order_id=o.id
   LEFT JOIN issued_tickets t ON t.order_item_id=i.id
   WHERE e.status IN ('on_sale','sold_out') AND e.starts_at>=NOW()-interval '12 hours'
   GROUP BY e.id ORDER BY e.starts_at LIMIT 12`);
 res.json({data:{...totals.rows[0],events:events.rows}});
}));
app.get('/api/admin/events', asyncRoute(async (_req, res) => {
  const result = await db.query('SELECT * FROM events ORDER BY starts_at DESC');
  res.json({ data: result.rows });
}));
app.post('/api/admin/events', asyncRoute(async (req, res) => {
  const e = req.body || {};
  if (!text(e.title) || !text(e.category || '音乐会', 80) || !text(e.startsAt, 40) || Number.isNaN(Date.parse(e.startsAt)) ||
      !Number.isFinite(Number(e.basePrice)) || Number(e.basePrice) < 0 || !modes.includes(e.ticketMode || 'both') ||
      !statuses.includes(e.status || 'draft') || !optionalText(e.description) || !optionalText(e.posterUrl, 2000)) {
    return res.status(400).json({ error: '演出字段不完整或格式不正确' });
  }
  const result = await db.query(
    `INSERT INTO events(title,category,description,venue,starts_at,base_price,ticket_mode,status,poster_url)
     VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
    [e.title.trim(),e.category || '音乐会',e.description || '',e.venue || '莱茵艺术厅',e.startsAt,Number(e.basePrice),e.ticketMode || 'both',e.status || 'draft',e.posterUrl || null]);
  res.status(201).json({ data: result.rows[0] });
}));
app.put('/api/admin/events/:id', asyncRoute(async (req, res) => {
  const e = req.body || {};
  if (!text(e.title) || !text(e.startsAt, 40) || Number.isNaN(Date.parse(e.startsAt)) ||
      !Number.isFinite(Number(e.basePrice)) || Number(e.basePrice) < 0 || !modes.includes(e.ticketMode) ||
      !statuses.includes(e.status) || !optionalText(e.description) || !optionalText(e.posterUrl, 2000)) return res.status(400).json({ error: '演出字段不完整或格式不正确' });
  const result = await db.query(
    `UPDATE events SET title=$1,category=$2,description=$3,venue=$4,starts_at=$5,base_price=$6,ticket_mode=$7,status=$8,poster_url=$9,updated_at=NOW()
     WHERE id=$10 RETURNING *`,
    [e.title.trim(),e.category || '音乐会',e.description || '',e.venue || '莱茵艺术厅',e.startsAt,Number(e.basePrice),e.ticketMode,e.status,e.posterUrl || null,req.params.id]);
  if (!result.rowCount) return res.status(404).json({ error: '演出不存在' });
  res.json({ data: result.rows[0] });
}));
app.delete('/api/admin/events/:id', asyncRoute(async (req, res) => {
  const result = await db.query('DELETE FROM events WHERE id=$1 RETURNING id', [req.params.id]);
  if (!result.rowCount) return res.status(404).json({ error: '演出不存在' });
  res.json({ deleted: true, id: result.rows[0].id });
}));
app.get('/api/admin/courses', asyncRoute(async (_req, res) => {
  const result = await db.query('SELECT * FROM courses ORDER BY created_at DESC');
  res.json({ data: result.rows });
}));
app.post('/api/admin/courses', asyncRoute(async (req, res) => {
  const c = req.body || {};
  if (!text(c.title) || !text(c.category || '器乐课程', 80) || !optionalText(c.description) || !optionalText(c.priceLabel, 100) || !courseStatuses.includes(c.status || 'enrolling')) return res.status(400).json({ error: '课程字段不完整或格式不正确' });
  const result = await db.query(`INSERT INTO courses(title,category,description,price_label,status) VALUES($1,$2,$3,$4,$5) RETURNING *`,
    [c.title.trim(),c.category || '器乐课程',c.description || '',c.priceLabel || '咨询报价',c.status || 'enrolling']);
  res.status(201).json({ data: result.rows[0] });
}));
app.put('/api/admin/courses/:id', asyncRoute(async (req, res) => {
  const c = req.body || {};
  if (!text(c.title) || !courseStatuses.includes(c.status) || !optionalText(c.description) || !optionalText(c.priceLabel, 100)) return res.status(400).json({ error: '课程字段不完整或格式不正确' });
  const result = await db.query(`UPDATE courses SET title=$1,category=$2,description=$3,price_label=$4,status=$5,updated_at=NOW() WHERE id=$6 RETURNING *`,
    [c.title.trim(),c.category || '器乐课程',c.description || '',c.priceLabel || '咨询报价',c.status,req.params.id]);
  if (!result.rowCount) return res.status(404).json({ error: '课程不存在' });
  res.json({ data: result.rows[0] });
}));
app.delete('/api/admin/courses/:id', asyncRoute(async (req, res) => {
  const result = await db.query('DELETE FROM courses WHERE id=$1 RETURNING id', [req.params.id]);
  if (!result.rowCount) return res.status(404).json({ error: '课程不存在' });
  res.json({ deleted: true, id: result.rows[0].id });
}));
app.get('/api/admin/course-bookings', asyncRoute(async (_req, res) => {
  const result = await db.query(`SELECT b.id,b.contact_name,b.phone,b.note,b.status,b.created_at,c.title AS course_title
    FROM course_bookings b JOIN courses c ON c.id=b.course_id ORDER BY b.created_at DESC LIMIT 500`);
  res.json({ data: result.rows });
}));

app.use((req, res) => res.status(404).json({ error: '接口不存在' }));
app.use((err, _req, res, _next) => {
  if(err.code==='23505')return res.status(409).json({error:'记录已存在，请检查名称或编号'});
  if(err.code==='23503')return res.status(409).json({error:'已有订单或预约关联，请下架或关闭'});
  if(['22001','22P02','23514','22003'].includes(err.code)||err.type==='entity.parse.failed')return res.status(400).json({error:'数据格式有误，请检查输入'});
  console.error('API request failed:',err.code||err.name);
  res.status(500).json({ error: '服务器内部错误' });
});

module.exports=app;
if(require.main===module)app.listen(port, () => { console.log(`Rhine Arts Hall API listening on :${port}`); startOrderExpiryWorker(); });
