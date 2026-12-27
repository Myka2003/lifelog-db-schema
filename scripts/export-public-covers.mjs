// Run from a private workspace. No writes to PostgreSQL or to the object store.
import { createHash } from 'node:crypto';
import { link, lstat, mkdir, mkdtemp, readFile, rename, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { createRequire } from 'node:module';
const { neon } = createRequire(import.meta.url)('@neondatabase/serverless');
process.umask(0o077);
if (!process.argv[2]) throw Error('Expected a fresh or incomplete private export directory');
const root = resolve(process.argv[2]);
if (await lstat(join(root, 'release')).catch(e => { if(e.code !== 'ENOENT') throw e; })) {
  throw Error('Already published. Use a fresh directory for the next version.');
}
const origin='https://br-lingering-queen-bi26in4t.storage.c-5.ap-southeast-1.aws.neon.tech/lifelog-covers/';
const url = (await readFile(process.env.READER_FILE,'utf8')).trim();
if (new URL(url).username !== 'glance_public') throw Error('Use the restricted media reader');
const sql=neon(url);
let rows;
try {rows=await sql.query('SELECT DISTINCT cover_url FROM serving.work_cover ORDER BY cover_url');}
catch {throw Error('Cannot read cover index');}
const paths=rows.map(({cover_url})=>{
  if(!cover_url?.startsWith(origin)) throw Error('Unexpected origin');
  const key=cover_url.slice(origin.length);
  if(!/^(?:film|music|book|game)\/[0-9]+\.jpg$/.test(key)) throw Error('Unexpected object key');
  return key;
});
if (!paths.length) throw Error('Empty cover index');
console.log('objects',paths.length);
const digest=b=>createHash('sha256').update(b).digest('hex');
// Keys can end in .jpg even when the uploaded original is a PNG. Preserve its bytes and key.
const valid=(b,key)=>{
  if (!b || b.length<=128 || b.length>4194304) return false;
  if (b.subarray(0,8).toString('hex')==='89504e470d0a1a0a' && b.subarray(-8).toString('hex')==='49454e44ae426082') {
    png.add(key); return true;
  }
  return b[0]===255 && b[1]===216 && b[2]===255;
};
const hashes=new Map(), png=new Set(); const queue=paths.values(); let failed=0;
async function copy(key){
  const file=join(root,'assets',key);
  const cached=await readFile(file).catch(()=>null);
  if(valid(cached,key))return digest(cached);
  for(let i=0;i<4;i++){
    try{
      const r=await fetch(origin+key,{redirect:'error',signal:AbortSignal.timeout(18000)});
      if(r.status===429){await r.body.cancel();await sleep(15000);continue;}
      if(!r.ok || Number(r.headers.get('content-length'))>4194304){await r.body.cancel();throw Error('status');}
      const bytes=Buffer.from(await r.arrayBuffer());if(!valid(bytes,key))throw Error('type');
      const sha=digest(bytes);await writeFile(file+'.part',bytes,{mode:0o600});
      if(digest(await readFile(file+'.part'))!==sha)throw Error('readback');
      await rename(file+'.part',file);return sha;
    }catch{await sleep(500*(i+1));}
  }
  throw Error('retry exhausted');
}
async function worker(){while(true){const {done,value:key}=queue.next();if(done)return;try{hashes.set(key, await copy(key));}catch{failed++;}if((hashes.size+failed)%100===0)console.log('verified',hashes.size,'failed',failed);}}
for(const medium of ['film','music','book','game']) await mkdir(join(root,'assets',medium),{recursive:true});
await Promise.all(Array.from({length:12},worker));
if(failed || hashes.size!==paths.length) throw Error(`No release: ${failed} unreadable objects`);
const list=paths.map(k=>`${hashes.get(k)}  ${k}\n`).join('');
await writeFile(join(root,'SHA256SUMS'),list);
const target=k=>png.has(k)?k.replace(/\.jpg$/,'.png'):k;
await writeFile(join(root,'assets.json'), JSON.stringify(Object.fromEntries(paths.map(k=>[origin+k,`/assets/covers/${target(k)}`])))+'\n');
await writeFile(join(root,'release.sha256'),paths.map(k=>`${hashes.get(k)}  ${target(k)}\n`).join(''));
// Keep the original keyspace intact and publish only the explicitly enumerated keys.
const release = await mkdtemp(join(root, '.release-'));
for(const key of paths) {
  const src=join(root,'assets',key);
  if (!(await lstat(src)).isFile()) throw Error('Expected a regular image');
  const rel=target(key);
  await mkdir(join(release,rel.split('/')[0]),{recursive:true});
  await link(src,join(release,rel));
}
const sums=await readFile(join(root,'release.sha256'));
const map=await readFile(join(root,'assets.json'));
await writeFile(join(root,'index.sha256'),digest(map)+'  assets.json\n'+digest(sums)+'  release.sha256\n');
await rename(release,join(root,'release'));
console.log('cover release',digest(sums).slice(0,16));
console.log('PNG originals with JPEG key:',png.size);
console.log('complete',paths.length,'manifest',digest(list));
