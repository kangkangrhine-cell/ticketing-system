const http = require('node:http');
const crypto = require('node:crypto');
const os = require('node:os');
const { spawn } = require('node:child_process');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const rateLimit=require('express-rate-limit');
const express = require('express');
const db = require('./store.cjs');
const html = require('../admin-web/index.html');
const port = 4180;
const base = 'http://127.0.0.1:'+port;
const password = crypto.randomBytes(8).toString('hex');
const launch = crypto.randomBytes(24).toString('hex');
const key=crypto.randomBytes(48).toString('hex');
Object.assign(process.env,{JWT_SECRET:key,CORS_ORIGINS:base,ADMIN_USERNAME:'admin',
  ADMIN_PASSWORD_HASH:bcrypt.hashSync(password,10),NODE_ENV:'production'});
const app=require('../backend/src/server');
const {requireAdmin}=require('../backend/src/auth');
const {startOrderExpiryWorker}=require('../backend/src/order-expiry-worker');
const lab=express();
lab.disable('x-powered-by');
const addresses=()=>{try{return Object.values(os.networkInterfaces()).flat().filter(n=>n&&!n.internal&&n.family==='IPv4'&&
  /^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)/.test(n.address)).map(n=>'http://'+n.address+':'+port)}catch{return []}};
let ready=false;
lab.use((req,res,next)=>{
  res.set('Cache-Control','no-store');
  res.set('X-Frame-Options','DENY');
  res.set('Referrer-Policy','no-referrer');
  if(!ready)return res.status(503).json({error:'联调服务正在启动，请稍后重试'});
  if(req.get('origin')&&req.get('origin')!==base)return res.sendStatus(403);
  next();
});
function onComputer(req,res,next){
  if(req.socket.remoteAddress!=='127.0.0.1'||req.get('host')!=='127.0.0.1:'+port)return res.sendStatus(403);
  next();
}
lab.get('/',onComputer,(_req,res)=>res.type('html').send(html.replace('<html lang="zh-CN">','<html lang="zh-CN" data-lab="yes">')));
lab.use('/api/admin',onComputer);
const parse=express.json({limit:'4kb'});
const limiter=()=>rateLimit({windowMs:60000,limit:12,standardHeaders:true,legacyHeaders:false});
let allowedLaunch=true;
lab.post('/api/admin/desktop',limiter(),parse,(req,res)=>{
 if(!allowedLaunch||req.body?.launch!==launch)return res.sendStatus(403);
 allowedLaunch=false;
 res.json({token:jwt.sign({role:'admin',username:'admin'},key,{expiresIn:'12h',issuer:'rhine-api'})});
});
let current=null,pairedAt=null,lastMember='';
lab.get('/api/admin/pair',requireAdmin,(_req,res)=>{
 res.json({addresses:addresses(),pairedAt,lastMember,pending:Boolean(current&&current.expires>Date.now()&&current.tries<5),requestId:current?.requestId});
});
lab.post('/api/admin/pair',requireAdmin,parse,(req,res)=>{
 const member=Number(req.body?.member);
 if(![1,2,3].includes(member))return res.status(400).json({error:'请选择联调会员'});
 const code=crypto.randomInt(100000000).toString().padStart(8,'0');
 current={member,code,requestId:crypto.randomUUID(),expires:Date.now()+600000,tries:0};
 res.json({code,requestId:current.requestId,expires:current.expires,addresses:addresses(),member});
});
lab.post('/api/auth/pair',limiter(),parse,async(req,res)=>{
 const candidate=current;
 if(!candidate||candidate.expires<=Date.now()||candidate.tries>=5)return res.status(401).json({error:'配对码已用过或已过期，请在电脑重新生成'});
 if(typeof req.body?.code!=='string'||req.body.code!==candidate.code){
   candidate.tries++;
   return res.status(401).json({error:candidate.tries>=5?'请在电脑重新生成配对码':'配对码不正确，请核对电脑显示的 8 位数字'});
 }
 current=null;
 try{
   const r=await db.query('SELECT id,phone,display_name FROM app_users WHERE phone=$1 AND active',['1380000000'+candidate.member]);
   const user=r.rows[0];if(!user)return res.status(403).json({error:'测试会员暂不可用'});
   const token=jwt.sign({role:'customer',userId:user.id},key,{issuer:'rhine-api',expiresIn:'12h'});
   pairedAt=Date.now();lastMember=user.display_name;
   res.json({token,user,mode:'practice'});
 }catch{res.status(503).json({error:'联调账号读取失败，请在电脑重新配对'})}
});
// The local runtime does not have payment, callback or phone registration services.
lab.use(['/api/auth/sms','/api/webhooks','/api/ticketing/orders/:id/payments'],(_req,res)=>res.status(403).json({error:'联调环境仅支持配对登录和测试出票'}));
lab.use(app);
let worker,stopping=false;
const server=http.createServer(lab);
server.on('error',err=>{
 console.error(err.code==='EADDRINUSE'?'端口 4180 正在使用。若已启动，请打开 '+base:'服务启动失败 '+err.message);process.exitCode=1;
});
server.listen(port,'0.0.0.0',async()=>{
 try{
  await db.start(EMBEDDED_MIGRATIONS);
  worker=startOrderExpiryWorker();ready=true;
  console.log('\n莱茵艺术厅  ·  手机与电脑联调  0.4.0\n');
  console.log('电脑管理网页  '+base+'    （请保持此窗口打开）');
  console.log('若网页未自动登录，账号 admin   本次密码 '+password);
  console.log('手机地址  '+addresses().join('   '));
  console.log('仅限可信局域网测试，请用虚拟资料。按 Ctrl+C 停止。');
  if(process.platform==='win32'&&process.env.RHINE_NO_BROWSER!=='1'){
    spawn('cmd.exe',['/d','/c','start','',base+'/#launch='+launch],{stdio:'ignore',windowsHide:true}).on('error',()=>console.log('请手动打开电脑管理网页'));
  }
 }catch(e){console.error('测试服务启动失败',e.message);server.close();process.exitCode=1}
});
async function stop(){
 if(stopping)return;
 stopping=true;ready=false;clearInterval(worker);
 server.close(async()=>{await db.close();process.exit(0)});
}
process.on('SIGINT',stop);process.on('SIGTERM',stop);
