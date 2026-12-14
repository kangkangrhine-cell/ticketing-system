const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { Client } = require('pg');
const jwt = require('jsonwebtoken');

test('Rhine ticket office on an isolated PostgreSQL schema', {skip:!process.env.TEST_DATABASE_URL}, async t=>{
  const schema='rt_'+crypto.randomBytes(10).toString('hex');
  const url=new URL(process.env.TEST_DATABASE_URL);
  const bootstrap=new Client({connectionString:url.toString()});
  await bootstrap.connect();
  await bootstrap.query('CREATE SCHEMA '+schema);
  url.searchParams.set('options','-c search_path='+schema);
  process.env.DATABASE_URL=url.toString();
  process.env.JWT_SECRET=crypto.randomBytes(40).toString('hex');
  process.env.SMS_PROVIDER_URL='';
  process.env.WECHAT_PAY_APP_ID='';
  process.env.ALIPAY_APP_ID='';
  const db=require('../src/db');
  const app=require('../src/server');
  const server=app.listen(0,'127.0.0.1');
  const network=global.fetch;
  t.after(async()=>{
    global.fetch=network;
    await new Promise(done=>server.close(done));
    await db.pool.end();
    await bootstrap.query('DROP SCHEMA '+schema+' CASCADE');
    await bootstrap.end();
  });
  assert.equal((await db.query('select current_schema() s')).rows[0].s,schema);
  const dir=path.resolve(__dirname,'../migrations');
  for(const f of fs.readdirSync(dir).filter(v=>v.endsWith('.sql')).sort())await db.query(fs.readFileSync(path.join(dir,f),'utf8'));
  const admin=jwt.sign({role:'admin'},process.env.JWT_SECRET);
  const call=async(route,auth,body,method=body?'POST':'GET')=>{
    const r=await network('http://127.0.0.1:'+server.address().port+'/api'+route,{
      method,headers:{'content-type':'application/json',...(auth?{authorization:'Bearer '+auth}:{})},
      body:body?JSON.stringify(body):undefined
    });
    const raw=await r.text();
    return {status:r.status,...(raw.startsWith('{')?JSON.parse(raw):{raw})};
  };
  let user,other,seat,eventId,tier,free,pending;
  const phone='13800000000';
  const orders='/ticketing/orders';
  await t.test('SMS gateway rejects absent config, rate limits, consumes each OTP once',async()=>{
    assert.equal((await call('/auth/sms/send',null,{phone})).status,503);
    process.env.SMS_PROVIDER_URL='https://example.invalid/sms';
    process.env.SMS_PROVIDER_TOKEN='test';
    let code;
    global.fetch=async(url,opts)=>{
      assert.equal(url,process.env.SMS_PROVIDER_URL);
      code=JSON.parse(opts.body).code;
      return Response.json({ok:true});
    };
    const response=await call('/auth/sms/send',null,{phone});
    assert.equal(response.status,200);assert.equal(response.code,undefined);
    assert.equal((await call('/auth/sms/send',null,{phone})).status,429);
    const verify=()=>call('/auth/sms/verify',null,{phone,code});
    const both=await Promise.all([verify(),verify()]);
    assert.deepEqual(both.map(x=>x.status).sort(),[200,401]);
    user=both.find(x=>x.token).token;
    const {rows:[u]}=await db.query("INSERT INTO app_users(phone) VALUES('13900000000') RETURNING id");
    other=jwt.sign({role:'customer',userId:u.id},process.env.JWT_SECRET);
    assert.equal((await call('/me',user,{displayName:'测试会员'},'PATCH')).data.display_name,'测试会员');
  });
  await t.test('venue rejects rehearsal login, ticket issue and check-in', async()=>{
    assert.equal((await call('/health')).mode,'venue');
    assert.equal((await call('/auth/pair',null,{code:'00000000'})).status,404);
    assert.equal((await call('/admin/pair',admin,{member:1})).status,404);
    assert.equal((await call(orders+'/1/practice-issue',user,{})).status,404);
    assert.equal((await call('/admin/ticketing/tickets/LAB-'+'A'.repeat(36)+'/checkin',admin,{eventId:1})).status,400);
    assert.equal((await call('/admin/overview',user)).status,403);
  });
  await t.test('admin inventory and event publication',async()=>{
    const e=await call('/admin/events',admin,{title:'测试演出',startsAt:new Date(Date.now()+86400000).toISOString(),basePrice:0,status:'on_sale'});
    assert.equal(e.status,201);eventId=e.data.id;
    const base='/admin/ticketing/events/'+eventId;
    const one={sectionName:'A',rowLabel:'1',seatLabel:'1',seatCode:'A-1-1',price:128.5};
    assert.equal((await call(base+'/seats',admin,{seats:[one]})).status,201);
    seat=(await call(base+'/seats',admin)).data[0].id;
    tier=(await call(base+'/ticket-types',admin,{name:'楼座',price:88,capacity:2})).data.id;
    free=(await call(base+'/ticket-types',admin,{name:'观摩票',price:0,capacity:3})).data.id;
    assert.equal((await call(base+'/ticket-types',admin,{name:'意外空价格',price:'',capacity:4})).status,400);
  });
  await t.test('same seat, two simultaneous buyers, no leakage, cancellation releases the seat',async()=>{
    const buy=u=>call(orders,u,{eventId,seatIds:[seat],expectedCents:12850});
    const results=await Promise.all([buy(user),buy(other)]);
    assert.deepEqual(results.map(x=>x.status).sort(),[201,409]);
    const index=results.findIndex(x=>x.data);
    const route=orders+'/'+results[index].data.id;
    assert.equal((await call(route,[other,user][index])).status,404);
    assert.equal((await call(route+'/cancel',[user,other][index],{})).status,200);
    assert.equal((await call('/ticketing/events/'+eventId+'/seats')).data[0].status,'available');
  });
  await t.test('reprice rollback, request replay, oversell prevention and expired holds',async()=>{
    const body={eventId,ticketTypeId:tier,quantity:2,requestId:'a'.repeat(32),expectedCents:17600};
    assert.equal((await call(orders,user,{...body,expectedCents:0})).status,409);
    const pair=await Promise.all([call(orders,user,body),call(orders,user,body)]);
    assert.deepEqual(pair.map(x=>x.status).sort(),[200,201]);
    assert.equal(pair[0].data.id,pair[1].data.id);
    assert.equal((await call(orders,user,{...body,quantity:1})).status,409);
    assert.equal((await call(orders,other,{eventId,ticketTypeId:tier})).status,409);
    const id=pair[0].data.id;
    assert.equal((await call(orders+'/'+id+'/payments',user,{provider:'wechat'})).status,503);
    assert.equal((await call(orders+'/'+id+'/payments',user,{provider:'alipay'})).status,503);
    await db.query("UPDATE ticket_orders SET expires_at = NOW()-interval '1 second' WHERE id=$1",[id]);
    const {expirePendingOrders}=require('../src/order-expiry-worker');
    await Promise.all([expirePendingOrders(),expirePendingOrders()]);
    assert.equal((await call(orders+'/'+id,user)).data.status,'expired');
    assert.equal((await db.query('SELECT held_count FROM event_ticket_types WHERE id=$1',[tier])).rows[0].held_count,0);
  });
  await t.test('free issue, per-ticket check-in, wrong event, preview and replay rejected',async()=>{
    const r=await call(orders,user,{eventId,ticketTypeId:free,quantity:2,expectedCents:0});
    assert.equal(r.data.status,'paid');
    const tickets=(await call('/ticketing/tickets',user)).data;
    assert.equal(tickets.length,2);
    assert.notEqual(tickets[0].ticket_code,tickets[1].ticket_code);
    const use=(code,auth=admin,id=eventId)=>call('/admin/ticketing/tickets/'+code+'/checkin',auth,{eventId:id});
    const key=tickets[0].ticket_code;
    assert.equal((await use('DEMO-ONLY-123')).status,400);
    assert.equal((await use(key,user)).status,403);
    assert.equal((await use(key,admin,Number(eventId)+1)).status,409);
    assert.deepEqual((await Promise.all([use(key),use(key)])).map(r=>r.status).sort(),[200,409]);
    assert.equal((await call('/ticketing/tickets',user)).data.filter(x=>x.status==='valid').length,1);
  });
  await t.test('offline signed payment fixture issues once, no contact with a payment network',async()=>{
    pending=(await call(orders,user,{eventId,ticketTypeId:tier,quantity:1})).data;
    const keys=crypto.generateKeyPairSync('rsa',{modulusLength:2048});
    process.env.ALIPAY_PUBLIC_KEY=keys.publicKey.export({type:'spki',format:'pem'});
    process.env.ALIPAY_APP_ID='test-app';
    const data={app_id:'test-app',trade_status:'TRADE_SUCCESS',trade_no:'fixture1',out_trade_no:pending.order_no,total_amount:'88.00'};
    const content=Object.keys(data).sort().map(k=>k+'='+data[k]).join('&');
    const sign=crypto.sign('RSA-SHA256',Buffer.from(content),keys.privateKey).toString('base64');
    const payload={...data,sign,sign_type:'RSA2'};
    const notify=body=>call('/webhooks/alipay',null,body);
    assert.equal((await notify({...payload,total_amount:'0.01'})).status,401);
    for(const response of await Promise.all([notify(payload),notify(payload)]))assert.equal(response.raw,'success');
    assert.equal((await call('/ticketing/tickets',user)).data.length,3);
    assert.equal((await db.query('SELECT COUNT(*) n FROM payment_events')).rows[0].n,'1');
  });
  await t.test('course booking ownership, history and cancellation',async()=>{
    const course=(await call('/admin/courses',admin,{title:'钢琴体验'})).data;
    const b=await call('/courses/'+course.id+'/bookings',user,{contactName:'测试学员',phone});
    assert.equal(b.status,201);
    assert.equal((await call('/course-bookings',other)).data.length,0);
    const route='/course-bookings/'+b.data.id+'/cancel';
    assert.equal((await call(route,other,{})).status,409);
    assert.equal((await call(route,user,{})).data.status,'cancelled');
    assert.equal((await call('/admin/course-bookings/'+b.data.id+'/status',admin,{status:'contacted'},'PUT')).status,409);
    assert.equal((await call('/course-bookings',user)).data[0].status,'cancelled');
  });
});
