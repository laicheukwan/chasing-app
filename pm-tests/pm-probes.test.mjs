// PM 獨立探針：只使用暫存 Git 倉庫及合成事件，完全不連線真實來源。
import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {execFileSync} from 'node:child_process';
import {Store,collect,PipelineError} from '../scripts/data02/pipeline.mjs';
import {FIXTURE_REF,LocalGitPublisher} from '../scripts/data03/git-publisher.mjs';
import {fixtureDelivery} from '../scripts/data03/offline-delivery.mjs';
import {fixtureAdapters} from '../scripts/data03/fixture-adapters.mjs';
const offline=fn=>Object.assign(fn,{offline:true});
const event={id:'pm-event',star:'IVE',title:'PM synthetic event',date:'2026-12-05'};
const shape={x:['timeline','posts'],'berriz-notices':['notices','items'],'berriz-calendar':['calendar','events']};
function fixture(id,rows,extra={}) {
 const [root,key]=shape[id];
 return {synthetic:true,parts:[{status:200,body:{[root]:{[key]:rows},...extra}}]};
}
async function setup(t) {
 const dir=await mkdtemp(join(tmpdir(),'pm-chasing-probe-'));
 t.after(()=>rm(dir,{recursive:true,force:true}));
 const curatedPath=join(dir,'curated.json');
 await writeFile(curatedPath,JSON.stringify({events:[]}));
 const storePath=join(dir,'store');
 return {dir,curatedPath,storePath,store:new Store(storePath)};
}
const git=(cwd,...args)=>execFileSync('git',['-C',cwd,...args],{env:{PATH:process.env.PATH,GIT_ALLOW_PROTOCOL:'file',GIT_CONFIG_NOSYSTEM:'1',GIT_CONFIG_GLOBAL:'/dev/null'},encoding:'utf8',timeout:10000,stdio:['ignore','pipe','pipe']}).trim();
async function gitSetup(t,afterPush) {
 const f=await setup(t);
 const bare=join(f.dir,'remote.git'),writer=join(f.dir,'writer');
 git(f.dir,'init','--bare',bare);
 git(f.dir,'init',writer);
 git(writer,'-c','user.name=PM Fixture','-c','user.email=pm@example.invalid','commit','--allow-empty','-m','PM fixture base');
 const parent=git(writer,'rev-parse','HEAD');
 git(writer,'push',bare,'HEAD:'+FIXTURE_REF);
 const pub=new LocalGitPublisher({bare,afterPush});
 const lease=pub.rotateLease();
 return {...f,bare,writer,parent,pub,lease,publisher:fixtureDelivery(pub,{writer,lease,parent})};
}
function options(f,slot,day='05',fixtures={x:fixture('x',[event],{nextCursor:slot})}) {
 const budget={perRun:10,perDay:10};
 return {...fixtureAdapters(fixtures),store:f.store,curatedPath:f.curatedPath,slot,now:`2026-12-${day}T00:00:00Z`,publisher:f.publisher??offline(async()=>{}),platformPolicy:budget,policies:{'berriz-notices':budget,'berriz-calendar':budget}};
}

test('PM C07: unknown response reserves once and blocks both Berriz modules across run and UTC day',async t=>{
 const f=await setup(t);let calls=0;
 for(const [slot,day] of [['pm-a','05'],['pm-b','05'],['pm-c','06']]) {
  const o=options({...f,store:new Store(f.storePath)},slot,day,{'berriz-notices':fixture('berriz-notices',[]),'berriz-calendar':fixture('berriz-calendar',[])});
  o.transport=offline(async()=>{calls++;throw new PipelineError('TIMEOUT');});
  await collect(o);
 }
 const ledger=await f.store.json('BUDGET');
 assert.equal(calls,1);
 assert.equal(ledger.platformPending.source_id,'berriz-notices');
 assert.equal(ledger.days['2026-12-05']['berriz-platform'],1);
 assert.equal(ledger.days['2026-12-06']?.['berriz-platform']??0,0);
});

test('PM C08: three sequential generations use verified parents across publisher restart',async t=>{
 const f=await gitSetup(t);
 await collect(options(f,'pm-a'));
 const first=f.pub.tip();
 await collect(options(f,'pm-b'));
 const second=f.pub.tip();
 assert.equal(git(f.bare,'rev-parse',second+'^'),first);
 const restarted=new LocalGitPublisher({bare:f.bare});
 const lease=restarted.rotateLease();
 const f2={...f,store:new Store(f.storePath),publisher:fixtureDelivery(restarted,{writer:f.writer,lease,parent:f.parent})};
 await collect(options(f2,'pm-c'));
 const third=restarted.tip();
 assert.equal(git(f.bare,'rev-parse',third+'^'),second);
 assert.equal(git(f.bare,'rev-list','--count',f.parent+'..'+third),'3');
 assert.equal(JSON.parse(git(f.bare,'show',third+':data/state.json')).cursors.x,'pm-c');
});

test('PM C08: lost acknowledgement on second generation is reconciled after restart without recollecting',async t=>{
 let lose=false;
 const f=await gitSetup(t,()=>{if(lose)throw Error('PM injected lost acknowledgement');});
 await collect(options(f,'pm-a'));
 const first=f.pub.tip();
 lose=true;
 await assert.rejects(collect(options(f,'pm-b')),e=>e.code==='PUSH_UNKNOWN');
 const accepted=f.pub.tip();
 assert.equal(git(f.bare,'rev-parse',accepted+'^'),first);
 assert.equal((await f.store.current()).slot,'pm-a');
 const restarted=new LocalGitPublisher({bare:f.bare});
 const lease=restarted.rotateLease();
 const f2={...f,store:new Store(f.storePath),publisher:fixtureDelivery(restarted,{writer:f.writer,lease,parent:f.parent})};
 const o=options(f2,'pm-b');
 o.transport=offline(async()=>{throw Error('must not recollect pending publication');});
 assert.equal((await collect(o)).recovered,true);
 assert.equal(restarted.tip(),accepted);
 assert.equal((await f2.store.current()).slot,'pm-b');
});

test('PM C09: cancellation and withdrawal survive adapter into retained history',async t=>{
 const f=await setup(t);
 await collect(options(f,'pm-a'));
 const c=await collect(options(f,'pm-b','05',{x:fixture('x',[],{recordStatuses:[{id:event.id,status:'cancelled'}],nextCursor:'c'})}));
 assert.equal(c.snapshot.cache.x[event.id].lifecycle,'cancelled');
 assert.deepEqual(c.snapshot.ui.events,[event]);
 const w=await collect(options(f,'pm-c','05',{x:fixture('x',[],{recordStatuses:[{id:event.id,status:'withdrawn'}],nextCursor:'w'})}));
 assert.equal(w.snapshot.cache.x[event.id].lifecycle,'withdrawn');
 assert.deepEqual(w.snapshot.cache.x[event.id].history.map(x=>x.status),['observed','cancelled','withdrawn']);
 assert.deepEqual(w.snapshot.ui.events,[event]);
});

test('PM C09: malformed status cannot be interpreted as empty successful response or advance cursor',async t=>{
 const f=await setup(t);
 await collect(options(f,'pm-a'));
 const r=await collect(options(f,'pm-b','05',{x:fixture('x',[],{recordStatuses:[{id:event.id,status:'invented'}],nextCursor:'bad'})}));
 assert.equal(r.snapshot.telemetry.find(x=>x.source_id==='x').status,'failed');
 assert.equal(r.snapshot.cursors.x,'pm-a');
 assert.equal(r.snapshot.cache.x[event.id].lifecycle,'observed');
});

// 實際啟動新 Node 程序；只能使用上一個本機 CURRENT 的已核實回執。
test('PM C08: fresh Node process resumes from durable CURRENT and verifies parent',async t=>{
 const f=await gitSetup(t);
 await collect(options(f,'pm-a'));
 const first=f.pub.tip();
 const code=`
 import {Store,collect} from ${JSON.stringify(new URL('../scripts/data02/pipeline.mjs',import.meta.url).href)};
 import {LocalGitPublisher} from ${JSON.stringify(new URL('../scripts/data03/git-publisher.mjs',import.meta.url).href)};
 import {fixtureDelivery} from ${JSON.stringify(new URL('../scripts/data03/offline-delivery.mjs',import.meta.url).href)};
 import {fixtureAdapters} from ${JSON.stringify(new URL('../scripts/data03/fixture-adapters.mjs',import.meta.url).href)};
 const f=${JSON.stringify({bare:f.bare,writer:f.writer,parent:f.parent,storePath:f.storePath,curatedPath:f.curatedPath})};
 const pub=new LocalGitPublisher({bare:f.bare});const lease=pub.rotateLease();
 await collect({...fixtureAdapters({x:${JSON.stringify(fixture('x',[event],{nextCursor:'pm-child'}))}}),store:new Store(f.storePath),curatedPath:f.curatedPath,slot:'pm-child',now:'2026-12-05T01:00:00Z',publisher:fixtureDelivery(pub,{writer:f.writer,lease,parent:f.parent})});
 `;
 const {spawnSync}=await import('node:child_process');
 const r=spawnSync(process.execPath,['--require','./scripts/data02/no-network.cjs','--input-type=module','-e',code],{encoding:'utf8',timeout:10000});
 assert.equal(r.status,0,r.stderr);
 const second=f.pub.tip();
 assert.equal(git(f.bare,'rev-parse',second+'^'),first);
 assert.equal((await f.store.current()).slot,'pm-child');
});

test('PM C08: unrelated advanced tip is rejected, no blind rebase and previous CURRENT preserved',async t=>{
 const f=await gitSetup(t);
 await collect(options(f,'pm-a'));
 const first=f.pub.tip();
 // 模擬另一筆已確認發布，不能讓原管線直接採用未知遠端 tip。
 const other=f.pub.publish({writer:f.writer,lease:f.lease,parent:first,slot:'pm-other',bundle:{'data/events.json':'{}','data/state.json':'{}','data/provenance.json':'{}'}});
 await assert.rejects(collect(options(f,'pm-b')),e=>e.code==='REMOTE_DIVERGED');
 assert.equal(f.pub.tip(),other.commit);
 assert.equal((await f.store.current()).slot,'pm-a');
 assert.ok(await f.store.json('PENDING',null));
});

test('PM C09: conflicting explicit statuses across parts stop the source and preserve its cursor',async t=>{
 const f=await setup(t);
 await collect(options(f,'pm-a'));
 const cancelled=fixture('x',[],{recordStatuses:[{id:event.id,status:'cancelled'}],nextCursor:'c'}).parts[0];
 const withdrawn=fixture('x',[],{recordStatuses:[{id:event.id,status:'withdrawn'}],nextCursor:'w'}).parts[0];
 const r=await collect(options(f,'pm-b','05',{x:{synthetic:true,parts:[cancelled,withdrawn]}}));
 assert.equal(r.snapshot.telemetry.find(x=>x.source_id==='x').status,'degraded');
 assert.equal(r.snapshot.cursors.x,'pm-a');
 assert.equal(r.snapshot.cache.x[event.id].lifecycle,'observed');
});
