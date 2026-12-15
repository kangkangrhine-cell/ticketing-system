const test = require('node:test');
const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const base = 'http://127.0.0.1:4180/api';

async function call(route, status, token, body) {
  const result = await fetch(base + route, {
    method: body ? 'POST' : 'GET',
    headers: { 'Content-Type': 'application/json', ...(token ? {Authorization:'Bearer '+token} : {}) },
    body: body ? JSON.stringify(body) : undefined,
    signal: AbortSignal.timeout(8000),
  });
  assert.equal(result.status, status, route+' returned '+result.status);
  return result.json();
}

test('standalone rehearsal, isolated accounts, ticket lifecycle and restart', {timeout:60000}, async t => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(),'rhine 本地 '));
  let child;
  async function stop() {
    if (!child || child.exitCode !== null || child.signalCode) return;
    const closed=once(child,'close');
    child.kill('SIGTERM');
    await closed;
  }
  t.after(async()=>{ await stop(); fs.rmSync(folder,{recursive:true,force:true}); });
  async function start() {
    child=spawn(process.execPath,[path.join(__dirname,'dist','stage.cjs')], {
      env:{...process.env,LOCALAPPDATA:folder,RHINE_NO_BROWSER:'1',DATABASE_URL:'postgres://invalid.invalid'},
      stdio:['ignore','pipe','inherit']
    });
    const password=await new Promise((resolve,reject)=>{
      let log='';
      const timer=setTimeout(()=>reject(new Error('Local service startup timed out')),20000);
      child.stdout.setEncoding('utf8').on('data',chunk=>{
        log+=chunk;
        const match=log.match(/本次密码 ([a-f0-9]{16})/);
        if(match){clearTimeout(timer);resolve(match[1]);}
      });
      child.once('exit',()=>{clearTimeout(timer);reject(new Error('Local service stopped before startup'));});
      child.once('error',reject);
    });
    assert.equal((await call('/health',200)).mode,'practice');
    return (await call('/admin/login',200,null,{username:'admin',password})).token;
  }
  let admin=await start();
  const issueCode=async member=>(await call('/admin/pair',200,admin,{member})).code;
  const connect=async code=>(await call('/auth/pair',200,null,{code})).token;
  await call('/admin/pair',401);
  await call('/auth/sms/send',403,null,{phone:'13800000001'});
  const first=await issueCode(1);
  assert.match(first,/^\d{8}$/);
  await call('/auth/pair',401,null,{code:'invalid'});
  const buyer=await connect(first);
  await call('/auth/pair',401,null,{code:first});
  const second=await connect(await issueCode(2));
  await call('/admin/pair',403,buyer,{member:3});
  const orders='/ticketing/orders';
  const selection={eventId:1,seatIds:[1,2],quantity:2,expectedCents:32000};
  const created=(await call(orders,201,buyer,selection)).data;
  await call(orders,409,second,selection);
  const order=orders+'/'+created.id;
  await call(order+'/payments',403,buyer,{provider:'alipay'});
  await call(order+'/practice-issue',404,second,{});
  for(let i=0;i<2;i++)await call(order+'/practice-issue',200,buyer,{});
  const tickets='/ticketing/tickets';
  assert.equal((await call(tickets,200,second)).data.length,0);
  const issued=(await call(tickets,200,buyer)).data;
  assert.equal(issued.length,2);
  assert.match(issued[0].ticket_code,/^LAB-[A-F0-9]{36}$/);
  const gate='/admin'+tickets+'/'+issued[0].ticket_code+'/checkin';
  await call(gate,400,admin,{});
  await call(gate,409,admin,{eventId:2});
  await call(gate,200,admin,{eventId:1});
  await call(gate,409,admin,{eventId:1});
  assert.equal(Number((await call('/admin/overview',200,admin)).data.admitted),1);
  await stop();
  admin=await start();
  await call(tickets,401,buyer);
  const next=await connect(await issueCode(1));
  const restored=(await call(tickets,200,next)).data;
  assert.deepEqual(restored.map(x=>x.status).sort(),['used','valid']);
});
