const esbuild=require('esbuild');
const path=require('node:path');
const fs=require('node:fs');
const dir=path.resolve(__dirname,'../backend/migrations');
const sql=fs.readdirSync(dir).filter(f=>/^\d+.*\.sql$/.test(f)).sort()
  .map(f=>[f,fs.readFileSync(path.join(dir,f),'utf8')]);
sql.push(['sample-v1',fs.readFileSync(path.join(__dirname,'seed.sql'),'utf8')]);
esbuild.build({
 entryPoints:[path.resolve(__dirname,'start.cjs')],bundle:true,platform:'node',format:'cjs',target:'node22',
 outfile:path.resolve(process.argv[2]||'dist/stage.cjs'),minify:true,legalComments:'eof',
 nodePaths:[path.resolve(__dirname,'../backend/node_modules')],
 external:['@electric-sql/pglite'],loader:{'.html':'text'},
 define:{EMBEDDED_MIGRATIONS:JSON.stringify(sql)},
 plugins:[{name:'rehearsal-only',setup(build){
   build.onResolve({filter:/^\.\/db$/},args=>{
     if(args.resolveDir===path.resolve(__dirname,'../backend/src'))return {path:path.resolve(__dirname,'store.cjs')};
   });
 }}]
}).catch(()=>{process.exitCode=1});
