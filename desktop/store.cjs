// This adapter is linked only into the Windows rehearsal build. It has no
// DATABASE_URL and never opens a connection to a venue PostgreSQL server.
const path = require('node:path');
const fs = require('node:fs');
const os = require('node:os');
const { PGlite } = require('@electric-sql/pglite');
let engine;
let line = Promise.resolve();
async function connect(){
  // PGlite owns one SQL session. Hold it until the route releases its client,
  // including every statement between BEGIN and COMMIT/ROLLBACK.
  let unlock;
  const wait=line;
  line=new Promise(resolve=>{unlock=resolve});
  await wait;
  let closed=false;
  return {
    async query(sql,params=[]){
      if(closed)throw new Error('Connection already released');
      const r=await engine.query(sql,params);
      return {...r,rowCount:r.rowCount??r.affectedRows??r.rows.length};
    },
    release(){if(!closed){closed=true;unlock()}}
  };
}
async function query(...args){
  const db=await connect();
  try{return await db.query(...args)}finally{db.release()}
}
async function start(migrations){
  const root=path.join(process.env.LOCALAPPDATA||os.homedir(),'RhineStudio','practice-v1');
  fs.mkdirSync(root,{recursive:true});
  engine=new PGlite(path.join(root,'store'));
  await engine.waitReady;
  await engine.exec('CREATE TABLE IF NOT EXISTS practice_schema (version TEXT PRIMARY KEY)');
  for(const [name,sql] of migrations){
    if((await query('SELECT version FROM practice_schema WHERE version=$1',[name])).rowCount)continue;
    await engine.transaction(async tx=>{
      await tx.exec(sql);
      await tx.query('INSERT INTO practice_schema VALUES($1)',[name]);
    });
  }
  console.log('测试记录目录  '+root);
}
async function close(){
  const client=await connect();
  try{if(engine)await engine.close()}finally{client.release()}
}
module.exports={pool:{connect},query,start,close,isPractice:true};
