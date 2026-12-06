// DATA-02-R01 新增回歸；僅合成資料與OS temp，不呼叫真實來源。
import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm,readFile} from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import {Store,collect} from './pipeline.mjs';
import {auditWindow,heartbeatDecision} from './monitor.mjs';
const offline=f=>Object.assign(f,{offline:true});
const ev=(id,title=id)=>({id,title,star:'IVE',date:'2026-12-05',location:'Seoul',time:'未公布'});
const mod=id=>({id,read:async({request})=>request({kind:'list'})});
async function setup(t) {
 const dir=await mkdtemp(path.join(os.tmpdir(),'chasing-r01-'));t.after(()=>rm(dir,{recursive:true,force:true}));
 const curatedPath=path.join(dir,'curated.json');await writeFile(curatedPath,JSON.stringify({events:[ev('manual')]}));
 const calls=[];let published=0;
 const options={store:new Store(path.join(dir,'store')),curatedPath,now:'2026-12-05T12:00:00Z',slot:'slot-a',
 sources:[mod('berriz-notices'),mod('berriz-calendar')],policies:{'berriz-notices':{perRun:10,perDay:20},'berriz-calendar':{perRun:10,perDay:20}},platformPolicy:{perRun:1,perDay:2},
 transport:offline(async id=>{calls.push(id);return {status:200,body:{events:[]}};}),publisher:offline(async()=>published++)};
 return {options,calls,dir,published:()=>published};
}
const rejects=(p,code)=>assert.rejects(p,e=>e.code===code);
test('C01 combined module/platform budget blocks second module at aggregate run cap',async t=>{
 const f=await setup(t);const s=(await collect(f.options)).snapshot;assert.deepEqual(f.calls,['berriz-notices']);assert.equal(s.telemetry[1].status,'skipped-limit');
 const l=await f.options.store.json('BUDGET');assert.equal(l.days['2026-12-05']['berriz-platform'],1);assert.equal(l.days['2026-12-05']['berriz-notices'],1);assert.equal(l.days['2026-12-05']['berriz-calendar'],undefined);
});
test('C01 module cap remains independent of platform total',async t=>{
 const f=await setup(t);f.options.platformPolicy={perRun:10,perDay:10};f.options.policies['berriz-notices'].perRun=0;
 await collect(f.options);assert.deepEqual(f.calls,['berriz-calendar']);assert.equal((await f.options.store.json('BUDGET')).days['2026-12-05']['berriz-platform'],1);
});
test('C01 platform daily aggregate persists across run and UTC midnight resets only daily',async t=>{
 const f=await setup(t);f.options.platformPolicy={perRun:10,perDay:2};await collect(f.options);assert.equal(f.calls.length,2);
 f.options.slot='slot-b';await collect(f.options);assert.equal(f.calls.length,2);
 f.options.slot='slot-c';f.options.now='2026-12-06T00:00:00Z';await collect(f.options);assert.equal(f.calls.length,4);
});
test('C01 absent platform policy never permits a Berriz request',async t=>{
 const f=await setup(t);delete f.options.platformPolicy;const s=(await collect(f.options)).snapshot;assert.equal(f.calls.length,0);assert.ok(s.telemetry.every(x=>x.errors.includes('BUDGET_INVALID')));
});
for(const status of [403,429]) for(const order of [['berriz-notices','berriz-calendar'],['berriz-calendar','berriz-notices']]) test(`C02 ${status} ${order[0]} stops whole platform across runs and days`,async t=>{
 const f=await setup(t);f.options.sources=order.map(mod);f.options.platformPolicy={perRun:10,perDay:20};f.options.transport=offline(async id=>{f.calls.push(id);return {status};});
 const s=(await collect(f.options)).snapshot;assert.equal(f.calls.length,1);assert.deepEqual(s.telemetry[1].errors,['PLATFORM_STOPPED']);
 const l=await f.options.store.json('BUDGET');assert.equal(l.platformHalt.code,`HTTP_${status}`);assert.equal(l.days['2026-12-05']['berriz-platform'],1);
 f.options.slot='slot-b';f.options.now='2026-12-06T00:00:00Z';await collect(f.options);assert.equal(f.calls.length,1);
});
test('C01 failed 500 is charged to module and platform without retry',async t=>{
 const f=await setup(t);f.options.transport=offline(async id=>{f.calls.push(id);return {status:500};});await collect(f.options);assert.equal(f.calls.length,1);
 const l=await f.options.store.json('BUDGET');assert.equal(l.days['2026-12-05']['berriz-platform'],1);assert.equal(l.platformHalt,undefined);
});
for(const stage of ['reservation','halt']) test(`C01/C02 ledger ${stage} write failure aborts publish even if adapter swallows error`,async t=>{
 const f=await setup(t);f.options.platformPolicy={perRun:10,perDay:20};const old=f.options.store.atomic.bind(f.options.store);let writes=0;
 f.options.store.atomic=async(n,data)=>{if(n==='BUDGET'&&++writes===(stage==='reservation'?1:2))throw Error('disk');return old(n,data);};
 f.options.transport=offline(async id=>{f.calls.push(id);return {status:403};});
 f.options.sources=[{id:'berriz-notices',read:async({request})=>{try{await request({});}catch{}return {events:[]};}},mod('berriz-calendar')];
 await rejects(collect(f.options),'LEDGER_WRITE_FAILED');assert.equal(f.published(),0);assert.equal(await f.options.store.current(),null);assert.equal(f.calls.length,stage==='reservation'?0:1);
});
test('C01 concurrent requests in adapter cannot race ledger or start second transport',async t=>{
 const f=await setup(t);f.options.platformPolicy={perRun:10,perDay:20};
 f.options.sources=[{id:'berriz-notices',read:async({request})=>{await Promise.allSettled([request({n:1}),request({n:2})]);return {events:[]};}}];
 const s=(await collect(f.options)).snapshot;assert.equal(f.calls.length,1);assert.ok(s.telemetry[0].errors.includes('CONCURRENT_REQUEST'));assert.equal((await f.options.store.json('BUDGET')).days['2026-12-05']['berriz-platform'],1);
});
test('C03 changed curated same slot stops without collecting or publishing',async t=>{
 const f=await setup(t);await collect(f.options);const before=await f.options.store.current();await writeFile(f.options.curatedPath,JSON.stringify({events:[ev('manual','edited')]}));
 await rejects(collect(f.options),'SLOT_CURATED_CHANGED');assert.equal(f.calls.length,1);assert.equal(f.published(),1);assert.deepEqual(await f.options.store.current(),before);
});
test('C03 same slot same curated remains duplicate with no source requests',async t=>{
 const f=await setup(t);await collect(f.options);assert.equal((await collect(f.options)).duplicate,true);assert.equal(f.calls.length,1);
});
test('C03 nonadjacent old slot validates its own curated digest',async t=>{
 const f=await setup(t);await collect(f.options);f.options.slot='slot-b';await writeFile(f.options.curatedPath,JSON.stringify({events:[ev('manual','B')]}));await collect(f.options);
 f.options.slot='slot-a';await rejects(collect(f.options),'SLOT_CURATED_CHANGED');assert.equal(f.published(),2);
});
test('C03 legacy completed slot without per-slot evidence requires PM review',async t=>{
 const f=await setup(t);await collect(f.options);const prior=await f.options.store.current();delete prior.slotDigests;prior.completedSlots.push('legacy-slot');
 await f.options.store.lock(async()=>{await f.options.store.prepare(prior);await f.options.store.finish(f.options.publisher);});f.options.slot='legacy-slot';await rejects(collect(f.options),'SLOT_REPLAY_REQUIRES_REVIEW');assert.equal(f.calls.length,1);
});
test('C03 pending curated change blocks recovery without republishing',async t=>{
 const f=await setup(t);f.options.publisher=offline(async()=>{throw Error('reject');});await assert.rejects(collect(f.options));await writeFile(f.options.curatedPath,JSON.stringify({events:[ev('manual','changed')]}));
 await rejects(collect(f.options),'CURATED_CHANGED');assert.equal(f.calls.length,1);assert.ok(await f.options.store.json('PENDING'));
});
test('C04 historical versions and cancelled/withdrawn markers retained without changing UI identity',async t=>{
 const f=await setup(t);f.options.sources=[mod('starship')];let version=0;
 f.options.transport=offline(async()=>({status:200,body:{events:version===0?[ev('auto','old')]:version===1?[ev('auto','new')]:[],recordStatuses:version===2?[{id:'auto',status:'cancelled'}]:version===3?[{id:'auto',status:'withdrawn'}]:[]}}));
 await collect(f.options);version=1;f.options.slot='slot-b';await collect(f.options);version=2;f.options.slot='slot-c';await collect(f.options);version=3;f.options.slot='slot-d';const s=(await collect(f.options)).snapshot;
 assert.equal(s.ui.events.length,2);assert.equal(s.ui.events.find(x=>x.id==='auto').title,'new');assert.ok(!('lifecycle' in s.ui.events.find(x=>x.id==='auto')));
 const r=s.cache.starship.auto;assert.equal(r.lifecycle,'withdrawn');assert.deepEqual(r.history.map(x=>[x.event.title,x.status]),[['old','observed'],['new','observed'],['new','cancelled'],['new','withdrawn']]);
 f.options.sources=[{...mod('starship'),enabled:false}];f.options.slot='slot-e';const kept=(await collect(f.options)).snapshot;assert.equal(kept.cache.starship.auto.history.length,4);assert.equal(kept.ui.events.length,2);
});
test('C04 unknown cancelled ID is not fabricated or published',async t=>{
 const f=await setup(t);f.options.sources=[mod('starship')];f.options.transport=offline(async()=>({status:200,body:{events:[],recordStatuses:[{id:'unknown',status:'cancelled'}]}}));await rejects(collect(f.options),'SOURCE_INVALID');assert.equal(f.published(),0);
});
test('C04 publication failure recovers identical immutable history without source retry',async t=>{
 const f=await setup(t);f.options.sources=[mod('starship')];let calls=0;f.options.transport=offline(async()=>{calls++;return {status:200,body:{events:[ev('auto')]}};});
 f.options.publisher=offline(async()=>{throw Error('push');});await assert.rejects(collect(f.options));f.options.publisher=offline(async()=>{});
 const s=(await collect(f.options)).snapshot;assert.equal(calls,1);assert.equal(s.cache.starship.auto.history.length,1);
});
const NOW='2026-12-05T12:00:00Z';
for(const bad of [NaN,Infinity,-Infinity,'',undefined,'garbage',42,'2026-02-30T00:00:00Z']) test(`C05 invalid lastSuccess ${String(bad)}`,()=>assert.throws(()=>heartbeatDecision({lastSuccess:bad,now:NOW})));
for(const bad of [NaN,Infinity,-Infinity,-1,'60']) test(`C05 nonfinite or invalid grace ${String(bad)}`,()=>{
 assert.throws(()=>heartbeatDecision({lastSuccess:null,now:NOW,graceMinutes:bad}));assert.throws(()=>auditWindow({start:'2026-12-05T00:00:00Z',end:NOW,now:NOW,runs:[],graceMinutes:bad}));
});
test('C05 future success and clock rollback are invalid, never healthy',()=>{
 assert.throws(()=>heartbeatDecision({lastSuccess:'2026-12-05T12:00:01Z',now:NOW}),e=>e.code==='CLOCK_INVALID');
 assert.throws(()=>heartbeatDecision({lastSuccess:null,now:NOW,previousNow:'2026-12-05T12:00:01Z'}),e=>e.code==='CLOCK_ROLLBACK');
 assert.throws(()=>auditWindow({start:'2026-12-05T00:00:00Z',end:NOW,now:NOW,previousNow:'2026-12-05T13:00:00Z',runs:[]}),e=>e.code==='CLOCK_ROLLBACK');
});
test('C05 grace exact boundary, just before and after are explicit',()=>{
 const args={lastSuccess:'2026-12-05T10:00:00Z',periodMinutes:60,graceMinutes:60};
 assert.equal(heartbeatDecision({...args,now:'2026-12-05T11:59:59.999Z'}),'healthy');assert.equal(heartbeatDecision({...args,now:NOW}),'alert');assert.equal(heartbeatDecision({...args,now:'2026-12-05T12:00:00.001Z'}),'alert');
 const window={start:'2026-12-05T10:00:00Z',end:'2026-12-05T11:00:00Z',runs:[],graceMinutes:60};
 assert.equal(auditWindow({...window,now:'2026-12-05T10:59:59.999Z'}).eligible,0);assert.equal(auditWindow({...window,now:'2026-12-05T11:00:00Z'}).eligible,1);
});
for(const field of ['completed_at','scheduled_for']) test(`C05 future run ${field} rejected`,()=>{
 const r={event:'schedule',slotTrusted:true,scheduled_for:'2026-12-05T10:00:00Z',completed_at:'2026-12-05T10:10:00Z'};r[field]='2026-12-05T13:00:00Z';assert.throws(()=>auditWindow({start:'2026-12-05T00:00:00Z',end:NOW,now:NOW,runs:[r]}));
});
test('C05 future end is a planned window, future start is invalid',()=>{
 assert.equal(auditWindow({start:NOW,end:'2026-12-19T12:00:00Z',now:NOW,runs:[]}).eligible,0);
 assert.throws(()=>auditWindow({start:'2026-12-06T12:00:00Z',end:'2026-12-07T12:00:00Z',now:NOW,runs:[]}));
});

test('C04 legacy cache pure status update preserves original event history',async t=>{
 const f=await setup(t);f.options.sources=[mod('starship')];f.options.transport=offline(async()=>({status:200,body:{events:[ev('auto')]}}));await collect(f.options);
 const old=await f.options.store.current();delete old.cache.starship.auto.history;delete old.cache.starship.auto.lifecycle;
 await f.options.store.lock(async()=>{await f.options.store.prepare(old);await f.options.store.finish(f.options.publisher);});
 f.options.slot='slot-b';f.options.transport=offline(async()=>({status:200,body:{events:[],recordStatuses:[{id:'auto',status:'withdrawn'}]}}));
 const s=(await collect(f.options)).snapshot;assert.deepEqual(s.cache.starship.auto.history.map(x=>x.status),['observed','withdrawn']);assert.equal(s.ui.events.length,2);
});
test('C04 invalid status cannot leak into existing cache sidecar',async t=>{
 const f=await setup(t);f.options.sources=[mod('starship')];f.options.transport=offline(async()=>({status:200,body:{events:[ev('auto')]}}));await collect(f.options);f.options.slot='slot-b';
 f.options.transport=offline(async()=>({status:200,body:{events:[],recordStatuses:[{id:'auto',status:'invalid'}]}}));const s=(await collect(f.options)).snapshot;assert.equal(s.telemetry[0].status,'failed');assert.equal(s.cache.starship.auto.lifecycle,'observed');assert.equal(s.cache.starship.auto.history.length,1);
});
test('C02 failed halt persistence keeps pre-request marker blocking next run',async t=>{
 const f=await setup(t);const old=f.options.store.atomic.bind(f.options.store);let n=0;f.options.store.atomic=async(name,data)=>{if(name==='BUDGET'&&++n===2)throw Error('disk');return old(name,data);};
 f.options.transport=offline(async id=>{f.calls.push(id);return {status:403};});await rejects(collect(f.options),'LEDGER_WRITE_FAILED');
 assert.ok((await f.options.store.json('BUDGET')).platformPending);f.options.store.atomic=old;f.options.slot='slot-b';const s=(await collect(f.options)).snapshot;assert.equal(f.calls.length,1);assert.ok(s.telemetry.every(x=>x.errors.includes('PLATFORM_STOPPED')));
});
test('C01 successful response but failed settlement remains conservatively stopped after restart',async t=>{
 const f=await setup(t);const old=f.options.store.atomic.bind(f.options.store);let n=0;f.options.store.atomic=async(name,data)=>{if(name==='BUDGET'&&++n===2)throw Error('disk');return old(name,data);};
 await rejects(collect(f.options),'LEDGER_WRITE_FAILED');f.options.store.atomic=old;f.options.slot='slot-b';await collect(f.options);assert.equal(f.calls.length,1);
});
test('C05 monitor 24-hour normalized time is rejected without changing product parsing',()=>assert.throws(()=>heartbeatDecision({lastSuccess:'2026-12-04T24:00:00Z',now:NOW})));

test('C01 older module counters carry forward into shared daily limit', async t => {
 const f=await setup(t);
 f.options.platformPolicy={perRun:10,perDay:3};
 await f.options.store.lock(()=>f.options.store.atomic('BUDGET',JSON.stringify({
   days:{'2026-12-05':{'berriz-notices':1,'berriz-calendar':1}}
 })));
 await collect(f.options);
 assert.deepEqual(f.calls,['berriz-notices']);
 const bucket=(await f.options.store.json('BUDGET')).days['2026-12-05'];
 assert.equal(bucket['berriz-platform'],3);
 assert.equal(bucket['berriz-notices'],2);
 assert.equal(bucket['berriz-calendar'],1);
});

test('C01 inconsistent persisted total cannot grant new budget', async t => {
 const f=await setup(t);
 f.options.platformPolicy={perRun:10,perDay:10};
 await f.options.store.lock(()=>f.options.store.atomic('BUDGET',JSON.stringify({
   days:{'2026-12-05':{'berriz-notices':2,'berriz-platform':1}}
 })));
 const {snapshot}=await collect(f.options);
 assert.equal(f.calls.length,0);
 assert.ok(snapshot.telemetry.every(item=>item.errors.includes('LEDGER_INVALID')));
});

for (const [label, simulate] of [
 ['timeout', ()=>{throw Object.assign(Error(),{code:'TIMEOUT'});}],
 ['transport error', ()=>{throw Object.assign(Error(),{code:'TRANSPORT_ERROR'});}],
 ['unknown exception', ()=>{throw Error();}],
 ['null rejection', ()=>{throw null;}],
 ['undefined rejection', ()=>{throw undefined;}],
 ['missing response', ()=>undefined],
 ['invalid HTTP status', ()=>({status:0})],
]) test('C07 '+label+' retains charged pending across modules, runs and UTC day',async t=>{
 const f=await setup(t);
 f.options.transport=offline(async id=>{f.calls.push(id);return simulate();});
 const first=(await collect(f.options)).snapshot;
 assert.deepEqual(f.calls,['berriz-notices']);
 assert.deepEqual(first.telemetry[1].errors,['PLATFORM_STOPPED']);
 for (const [slot,now] of [['slot-b','2026-12-05T13:00:00Z'],['slot-c','2026-12-06T00:00:00Z']]) {
  f.options={...f.options,slot,now,store:new Store(f.options.store.dir)};
  const {snapshot}=await collect(f.options);
  assert.ok(snapshot.telemetry.every(source=>source.errors.includes('PLATFORM_STOPPED')));
 }
 const ledger=await f.options.store.json('BUDGET');
 assert.equal(ledger.platformPending.source_id,'berriz-notices');
 assert.equal(ledger.days['2026-12-05']['berriz-platform'],1);
 assert.equal(ledger.days['2026-12-05']['berriz-notices'],1);
 assert.equal(f.calls.length,1);
});

test('C07 hard exit after reservation keeps pending after operator clears orphan lock',async t=>{
 const {spawnSync}=await import('node:child_process');
 const f=await setup(t);
 const moduleUrl=new URL('./pipeline.mjs',import.meta.url).href;
 const child=`import {collect,Store} from ${JSON.stringify(moduleUrl)};
 const offline=f=>Object.assign(f,{offline:true});
 await collect({store:new Store(${JSON.stringify(f.options.store.dir)}),
 curatedPath:${JSON.stringify(f.options.curatedPath)},now:'2026-12-05T12:00:00Z',slot:'slot-a',
 policies:{'berriz-notices':{perRun:2,perDay:2}},platformPolicy:{perRun:2,perDay:2},
 sources:[{id:'berriz-notices',read:({request})=>request({kind:'list'})}],
 transport:offline(async()=>process.kill(process.pid,'SIGKILL')),publisher:offline(async()=>{})});`;
 const result=spawnSync(process.execPath,['--require','./scripts/data02/no-network.cjs','--input-type=module','-e',child],{timeout:5000});
 assert.equal(result.signal,'SIGKILL');
 assert.ok((await f.options.store.json('BUDGET')).platformPending);
 await rejects(collect(f.options),'STORE_BUSY');
 // 子程序已退出。此處只在測試暫存區模擬人工處理殘鎖。
 await rm(path.join(f.options.store.dir,'LOCK'));
 f.options.slot='slot-b';f.options.now='2026-12-06T00:00:00Z';
 await collect(f.options);
 assert.deepEqual(f.calls,[]);
 assert.ok((await f.options.store.json('BUDGET')).platformPending);
});
