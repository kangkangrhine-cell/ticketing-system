const crypto = require('node:crypto');
const jwt = require('jsonwebtoken');
const db = require('./db');

// Contract for a venue-controlled SMS gateway. Never return an OTP to the app.
const valid = phone => typeof phone === 'string' && /^1[3-9]\d{9}$/.test(phone);
const hash = (phone, code) => crypto.createHmac('sha256', process.env.JWT_SECRET)
  .update(['otp-v1', phone, code].join(':')).digest('hex');
async function send(req, res) {
  const { phone } = req.body || {};
  if (!valid(phone)) return res.status(400).json({error:'请输入正确的中国大陆手机号'});
  const { SMS_PROVIDER_URL: url, SMS_PROVIDER_TOKEN: token } = process.env;
  if (!url || !token || !url.startsWith('https://')) {
    return res.status(503).json({error:'场馆暂未开通短信登录，请联系工作人员'});
  }
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SELECT pg_advisory_xact_lock(hashtext($1))', ['sms:'+phone]);
    const recent = await client.query(
      "SELECT COUNT(*) AS n, MAX(created_at)>NOW()-interval '60 seconds' AS cooling FROM sms_login_codes WHERE phone=$1 AND created_at>NOW()-interval '1 day'", [phone]);
    if (recent.rows[0].cooling || Number(recent.rows[0].n)>=10) {
      await client.query('ROLLBACK');
      return res.status(429).json({error:'验证码申请过于频繁，请稍后再试'});
    }
    const code = crypto.randomInt(1000000).toString().padStart(6,'0');
    await client.query('UPDATE sms_login_codes SET consumed_at=NOW() WHERE phone=$1 AND consumed_at IS NULL',[phone]);
    await client.query("INSERT INTO sms_login_codes(phone,code_hash,expires_at) VALUES ($1,$2,NOW()+interval '5 minutes')",[phone,hash(phone,code)]);
    try {
      const r = await fetch(url, {method:'POST', redirect:'error', signal:AbortSignal.timeout(6000),
        headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
        body:JSON.stringify({phone,code,expiresIn:300})});
      if(!r.ok || (await r.json()).ok!==true) throw new Error('rejected');
    } catch {
      await client.query('ROLLBACK');
      return res.status(502).json({error:'短信发送未成功，请稍后重试'});
    }
    await client.query('COMMIT');
    return res.json({ok:true,expiresIn:300});
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}
async function verify(req,res) {
  const {phone,code}=req.body||{};
  if(!valid(phone)||typeof code!=='string'||!/^\d{6}$/.test(code))
    return res.status(400).json({error:'手机号或验证码格式不正确'});
  const client=await db.pool.connect();
  try{
    await client.query('BEGIN');
    await client.query('SELECT pg_advisory_xact_lock(hashtext($1))',['sms:'+phone]);
    const {rows:[row]}=await client.query(
      'SELECT id,attempts,code_hash FROM sms_login_codes WHERE phone=$1 AND consumed_at IS NULL AND expires_at>NOW() ORDER BY id DESC LIMIT 1 FOR UPDATE',[phone]);
    if(!row||row.attempts>=5) {
      await client.query('ROLLBACK');return res.status(401).json({error:'请重新获取验证码'});
    }
    const expected=Buffer.from(hash(phone,code)), actual=Buffer.from(row.code_hash);
    if(expected.length!==actual.length||!crypto.timingSafeEqual(expected,actual)){
      await client.query('UPDATE sms_login_codes SET attempts=attempts+1 WHERE id=$1',[row.id]);
      await client.query('COMMIT');return res.status(401).json({error:'验证码错误'});
    }
    await client.query('UPDATE sms_login_codes SET consumed_at=NOW() WHERE id=$1',[row.id]);
    const {rows:[user]}=await client.query('INSERT INTO app_users(phone) VALUES($1) ON CONFLICT(phone) DO UPDATE SET phone=EXCLUDED.phone WHERE app_users.active RETURNING id,phone,display_name',[phone]);
    await client.query('COMMIT');
    if(!user)return res.status(403).json({error:'会员账户已停用'});
    const token=jwt.sign({role:'customer',userId:user.id},process.env.JWT_SECRET,{expiresIn:'30d',issuer:'rhine-api'});
    res.json({token,tokenType:'Bearer',user});
  }catch(e){await client.query('ROLLBACK');throw e;}finally{client.release();}
}
module.exports={send,verify};
