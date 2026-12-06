// 所有 fixture 只在 OS temp 寫入；禁止任何真實 fetch，無真實 token。
import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,writeFile,readFile,readdir,rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { Store,collect,PipelineError,mergeEvents,validEvent,Budget } from './pipeline.mjs';
globalThis.fetch=()=>{throw Error('NETWORK_FORBIDDEN');};
const event=(id,extra={})=>({id,star:'IVE',title:'Concert',date:'2026-12-05',time:'未公布',location:'Seoul',ticket_url:'https://example.invalid/event',...extra});
const offline=f=>Object.assign(f,{offline:true});
const source=(id='starship',body={events:[]})=>({id,read:async({request})=>{const b=await request({kind:'list'});return b;}});
async function fixture(t) {
 const dir=await mkdtemp(path.join(os.tmpdir(),'chasing-data02-'));t.after(()=>rm(dir,{recursive:true,force:true}));
 const curatedPath=path.join(dir,'curated.json');await writeFile(curatedPath,JSON.stringify({events:[event('manual')]}));
 const calls=[];const published=new Map();
 const options={platformPolicy:{perRun:100,perDay:100},store:new Store(path.join(dir,'store')),curatedPath,now:'2026-12-05T00:00:00Z',slot:'slot-1',sources:[source()],
 transport:offline(async(id,d)=>{calls.push({id,d});return {status:200,body:{events:[]}};}),
 publisher:offline(async(d,s)=>{published.set(d,s);})};
 return {dir,options,calls,published};
}
const rejectCode=(p,code)=>assert.rejects(p,e=>e.code===code);

test('T01 valid empty response is no-new and preserves curated UI fields',async t=>{
 const f=await fixture(t);const {snapshot:s}=await collect(f.options);
 assert.equal(s.telemetry[0].status,'no-new');assert.deepEqual(s.ui.events,[event('manual')]);
 assert.deepEqual(Object.keys(s.ui).sort(),['events','source','stars','updatedAt']);
});
for(const status of [403,429,500]) test(`T02 HTTP ${status} fails once without retry`,async t=>{
 const f=await fixture(t);let n=0;f.options.transport=offline(async()=>{n++;return {status,body:{events:[]}};});
 const {snapshot:s}=await collect(f.options);assert.equal(n,1);assert.equal(s.telemetry[0].status,'failed');assert.equal(s.telemetry[0].failed,1);
});
test('T02 timeout is classified without raw error',async t=>{
 const f=await fixture(t);f.options.transport=offline(async()=>{throw new PipelineError('TIMEOUT');});
 const {snapshot:s}=await collect(f.options);assert.deepEqual(s.telemetry[0].errors,['TIMEOUT']);
});
for(const body of [{error:'bad',events:[]},{events:null},{events:[event('bad',{date:'2026-02-30'})]}]) test('T03 HTTP200 invalid envelope/schema cannot be no-new',async t=>{
 const f=await fixture(t);f.options.transport=offline(async()=>({status:200,body}));
 const {snapshot:s}=await collect(f.options);assert.equal(s.telemetry[0].status,'failed');assert.deepEqual(s.telemetry[0].errors,['SCHEMA_INVALID']);
});
test('T04 partial month preserves candidates but not cursor',async t=>{
 const f=await fixture(t);let n=0;
 f.options.transport=offline(async()=>++n===1?{status:200,body:{events:[event('auto',{title:'Different concert'})]}}:{status:500});
 f.options.policies={'berriz-calendar':{perRun:2,perDay:2}};
 f.options.sources=[{id:'berriz-calendar',read:async({request})=>{const b=await request({month:1});try{await request({month:2});}catch{}return {...b,cursor:'unsafe'};}}];
 const {snapshot:s}=await collect(f.options);assert.equal(s.telemetry[0].status,'degraded');assert.equal(s.telemetry[0].attempted,2);assert.equal(s.telemetry[0].succeeded,1);assert.equal(s.ui.events.length,2);assert.equal(s.cursors['berriz-calendar'],undefined);
});
test('T05 disabled/unconfigured do not call transport',async t=>{
 const f=await fixture(t);f.options.sources=[{...source('x'),configured:false},{...source('instagram'),enabled:false}];
 const {snapshot:s}=await collect(f.options);assert.equal(f.calls.length,0);assert.deepEqual(s.telemetry.map(r=>r.status),['not-configured','disabled']);
});
for(const corrupt of ['{broken',JSON.stringify({events:[event('a'),event('a')]}),JSON.stringify({events:[event('b',{date:'2026-02-30'})]})]) test('T06 curated failure preserves prior generation, no requests/publish',async t=>{
 const f=await fixture(t);await collect(f.options);const prior=await f.options.store.current();const n=f.calls.length;
 await writeFile(f.options.curatedPath,corrupt);f.options.slot='slot-2';await assert.rejects(collect(f.options));
 assert.deepEqual(await f.options.store.current(),prior);assert.equal(f.calls.length,n);assert.equal(f.published.size,1);
});
test('T06 missing curated fails closed',async t=>{const f=await fixture(t);await rm(f.options.curatedPath);await rejectCode(collect(f.options),'CURATED_UNREADABLE');assert.equal(f.calls.length,0);});
test('T07 same slot rerun is idempotent',async t=>{const f=await fixture(t);await collect(f.options);assert.equal((await collect(f.options)).duplicate,true);assert.equal(f.calls.length,1);assert.equal(f.published.size,1);});
test('T08 artist/date/time/location distinguish context; exact merge records reason',()=>{
 const c=event('manual');const inputs=[event('other',{star:'aespa'}),event('tomorrow',{date:'2026-12-06'}),event('venue',{location:'Tokyo'}),event('time',{time:'20:00'}),event('same')];
 const m=mergeEvents([c],inputs.map(e=>({event:e,source_id:'starship',observed_at:'2026-12-05T00:00:00Z'})));
 assert.equal(m.events.length,5);assert.equal(m.provenance.find(x=>x.source_record_id==='same').reason,'exact-context');
 assert.throws(()=>mergeEvents([c],[{event:event('manual',{star:'aespa'}),source_id:'x'}]),e=>e.code==='IDENTITY_CONFLICT');
});
test('T09 incremental empty run preserves old event and advances cursor atomically',async t=>{
 const f=await fixture(t);let n=0;f.options.transport=offline(async()=>({status:200,body:{events:n++===0?[event('auto',{title:'Different concert'})]:[],cursor:String(n)}}));
 await collect(f.options);f.options.slot='slot-2';const {snapshot:s}=await collect(f.options);
 assert.equal(s.ui.events.length,2);assert.equal(s.cursors.starship,'2');assert.equal(s.cache.starship.auto.event.id,'auto');
});
for(const point of ['after-generation','after-pending','after-publish','after-current']) test(`T10 fault ${point} recovery without cursor/event mismatch`,async t=>{
 const f=await fixture(t);await collect(f.options);f.options.slot='slot-2';f.options.transport=offline(async()=>({status:200,body:{events:[event('auto',{title:'Different concert'})],cursor:'2'}}));
 let fired=false;f.options.store.fault=p=>{if(p===point&&!fired){fired=true;throw Error('injected');}};
 await assert.rejects(collect(f.options));const old=await f.options.store.current();assert.equal(old.ui.events.length,point==='after-current'?2:1);
 f.options.store.fault=()=>{};const s=(await collect(f.options)).snapshot;assert.equal(s.cursors.starship,'2');assert.equal(s.ui.events.length,2);
 assert.equal(await f.options.store.json('PENDING',null),null);
});
test('T10 push rejection preserves pending; recovery never invokes sources',async t=>{
 const f=await fixture(t);await collect(f.options);f.options.slot='slot-2';f.options.publisher=offline(async()=>{throw Error('push rejected');});
 await assert.rejects(collect(f.options));assert.equal((await f.options.store.current()).slot,'slot-1');
 const pending=await f.options.store.json('PENDING',null);assert.ok(pending);let requests=0;
 f.options.transport=offline(async()=>{requests++;throw Error('must not run');});f.options.publisher=offline(async(d,s)=>{f.published.set(d,s);});
 await collect(f.options);assert.equal(requests,0);assert.equal((await f.options.store.current()).slot,'slot-2');
});
test('T11 concurrent run cannot enter publisher or source twice',async t=>{
 const f=await fixture(t);let release,entered;const gate=new Promise(r=>release=r);const started=new Promise(r=>entered=r);
 f.options.transport=offline(async()=>{entered();await gate;return {status:200,body:{events:[]}};});
 const first=collect(f.options);await started;await rejectCode(collect({...f.options,slot:'slot-2'}),'STORE_BUSY');release();await first;
 assert.equal(f.published.size,1);
});
test('T14 secret canary in nested exception never reaches telemetry or stderr',async t=>{
 const f=await fixture(t);const canary=['SYNTHETIC','SECRET','CANARY'].join('_');
 f.options.transport=offline(async()=>{const e=new Error(`https://invalid/?token=${canary}`);e.headers={Authorization:canary};e.cause={cookie:canary};throw e;});
 const {snapshot:s}=await collect(f.options);assert.ok(!JSON.stringify(s).includes(canary));assert.deepEqual(s.telemetry[0].errors,['SOURCE_ERROR']);
});
test('T15 failed Berriz requests consume budget; no retry; cross-day resets; same-day persists',async t=>{
 const f=await fixture(t);f.options.sources=[source('berriz-notices')];f.options.policies={'berriz-notices':{perRun:1,perDay:1}};
 // 額度日界案例改用500；403/429平台停止由R01獨立案例覆蓋，不能用隔日重試假設。
 let calls=0;f.options.transport=offline(async()=>{calls++;return {status:500};});
 await collect(f.options);f.options.slot='slot-2';const s=(await collect(f.options)).snapshot;assert.equal(s.telemetry[0].status,'skipped-limit');assert.equal(calls,1);
 f.options.now='2026-12-06T00:00:00Z';f.options.slot='slot-3';await collect(f.options);assert.equal(calls,2);
 f.options.now='2026-12-05T23:59:00Z';f.options.slot='slot-4';await rejectCode(collect(f.options),'CLOCK_ROLLBACK');
});
test('T15 crash after reservation does not refund daily budget',async t=>{
 const f=await fixture(t);f.options.sources=[source('berriz-calendar')];f.options.policies={'berriz-calendar':{perRun:1,perDay:1}};
 // 確定的 HTTP 500 結算後注入寫入故障。未知傳輸結果另由 C07 測試。
 f.options.transport=offline(async()=>({status:500}));f.options.store.fault=p=>{if(p==='after-generation')throw Error('write failed');};await assert.rejects(collect(f.options));
 f.options.store.fault=()=>{};let calls=0;f.options.transport=offline(async()=>{calls++;return {status:200,body:{events:[]}};});
 const s=(await collect(f.options)).snapshot;assert.equal(calls,0);assert.equal(s.telemetry[0].status,'skipped-limit');
});
test('T15 missing policy never calls Berriz',async t=>{const f=await fixture(t);f.options.sources=[source('berriz-notices')];await collect(f.options);assert.equal(f.calls.length,0);});
test('T17 validates leap day and preserves unknown time/zone',()=>{assert.equal(validEvent(event('a',{date:'2024-02-29'})),true);assert.equal(validEvent(event('a',{date:'2026-02-29'})),false);const e=event('a');assert.deepEqual(mergeEvents([e],[]).events[0],e);});
test('T18 provenance sidecar leaves event UI fields and identity unchanged',()=>{const e=event('auto',{title:'Different concert'});const m=mergeEvents([],[{event:e,source_id:'starship',observed_at:'2026-12-05T00:00:00Z'}]);assert.deepEqual(m.events[0],e);assert.equal(m.provenance[0].source_record_id,e.id);assert.equal(m.provenance[0].canonical_id,e.id);assert.ok(!('artist_id' in m.events[0]));});
test('CLI fatal exits nonzero; no fixture means no network or data changes',()=>{const r=spawnSync(process.execPath,['scripts/data02/cli.mjs'],{encoding:'utf8'});assert.equal(r.status,1);assert.match(r.stderr,/OFFLINE_ONLY/);});
test('offline capability required before filesystem or sources',async t=>{const f=await fixture(t);f.options.transport=async()=>{};await rejectCode(collect(f.options),'OFFLINE_ONLY');assert.equal(f.published.size,0);});

test('T12 offline independent watchdog alerts with no workflow run',async()=>{
 const {heartbeatDecision}=await import('./monitor.mjs');assert.equal(heartbeatDecision({lastSuccess:null,now:'2026-12-05T00:00:00Z'}),'alert');
 assert.equal(heartbeatDecision({lastSuccess:'2026-12-05T00:00:00Z',now:'2026-12-05T03:00:00Z'}),'alert');
});
test('T13 alert delivery failure never calls collection',async()=>{
 const {deliverAlert}=await import('./monitor.mjs');let n=0;assert.equal(await deliverAlert(offline(async()=>{n++;throw Error('offline failure');}),{code:'STALE'}),'delivery-failed');assert.equal(n,1);
});
test('T16 14-day window, manual rerun, late and untrusted slots',async()=>{
 const {auditWindow}=await import('./monitor.mjs');
 const start='2026-12-05T00:00:00Z',end='2026-12-19T00:00:00Z';
 const runs=[{event:'schedule',slotTrusted:true,scheduled_for:start,completed_at:'2026-12-05T00:20:00Z',conclusion:'success'},
 {event:'schedule',slotTrusted:true,scheduled_for:start,completed_at:'2026-12-05T00:30:00Z',conclusion:'success'},
 {event:'workflow_dispatch',slotTrusted:true,scheduled_for:'2026-12-05T01:00:00Z',completed_at:'2026-12-05T01:30:00Z',conclusion:'success'},
 {event:'schedule',slotTrusted:false,scheduled_for:'2026-12-05T02:00:00Z',completed_at:'2026-12-05T02:30:00Z',conclusion:'success'},
 {event:'schedule',slotTrusted:true,scheduled_for:'2026-12-05T03:00:00Z',completed_at:'2026-12-05T05:00:00Z',conclusion:'success'}];
 const a=auditWindow({start,end,now:'2026-12-19T01:00:00Z',runs});assert.equal(a.eligible,336);assert.equal(a.success,1);assert.equal(a.outcomes.filter(x=>x.status==='missing-unattributed').length,335);
});

test('review UTC budget uses instant, not timestamp offset date',()=>{
 const ledger={days:{}};const p={'berriz-notices':{perRun:1,perDay:1}};
 new Budget(ledger,p,'2026-12-06T00:01:00+08:00').reserve('berriz-notices');assert.equal(ledger.lastDay,'2026-12-05');
 assert.throws(()=>new Budget(ledger,p,'2026-12-05T23:00:00Z').reserve('berriz-notices'),e=>e.code==='REQUEST_LIMIT');
});
test('review nonadjacent completed slot cannot recollect or republish',async t=>{
 const f=await fixture(t);await collect(f.options);f.options.slot='slot-2';await collect(f.options);f.options.slot='slot-1';const n=f.calls.length;
 assert.equal((await collect(f.options)).duplicate,true);assert.equal(f.calls.length,n);assert.equal(f.published.size,2);
});
test('review changed cached event identity stops publication',async t=>{
 const f=await fixture(t);f.options.transport=offline(async()=>({status:200,body:{events:[event('auto',{title:'Different'})]}}));await collect(f.options);
 f.options.slot='slot-2';f.options.transport=offline(async()=>({status:200,body:{events:[event('auto',{star:'aespa'})]}}));
 await rejectCode(collect(f.options),'IDENTITY_CONFLICT');assert.equal((await f.options.store.current()).slot,'slot-1');
});
test('review curated invalid blocks pending publication recovery',async t=>{
 const f=await fixture(t);f.options.publisher=offline(async()=>{throw Error('push');});await assert.rejects(collect(f.options));
 await writeFile(f.options.curatedPath,'bad');let n=0;f.options.publisher=offline(async()=>n++);
 await rejectCode(collect(f.options),'CURATED_UNREADABLE');assert.equal(n,0);assert.ok(await f.options.store.json('PENDING',null));
});
for(const kind of ['nested','url','cursor','known-value']) test(`T14 review secret boundary ${kind}`,async t=>{
 const f=await fixture(t);const canary=['FAKE','CANARY','ONLY'].join('_');f.options.secrets=[canary];
 const b={events:[event('auto',{title:'Different'})]};
 if(kind==='nested')b.events[0].extra={Authorization:canary};
 if(kind==='url')b.events[0].ticket_url=`https://invalid/?token=${canary}`;
 if(kind==='cursor')b.cursor=canary;
 if(kind==='known-value')b.events[0].title=canary;
 f.options.transport=offline(async()=>({status:200,body:b}));
 const {snapshot:s}=await collect(f.options);assert.equal(s.telemetry[0].status,'failed');assert.ok(!JSON.stringify(s).includes(canary));
 for(const n of await readdir(f.options.store.dir)) {if(n.endsWith('.json')) assert.ok(!(await readFile(path.join(f.options.store.dir,n),'utf8')).includes(canary));}
});
test('review same-id differing context is blocked',()=>{
 assert.throws(()=>mergeEvents([event('x')],[{event:event('x',{time:'20:00'}),source_id:'x'}]),e=>e.code==='IDENTITY_CONFLICT');
});
test('review repeated request and post-429 attempts never reach transport',async t=>{
 const f=await fixture(t);let n=0;f.options.transport=offline(async()=>{n++;return {status:429};});
 f.options.sources=[{id:'starship',read:async({request})=>{for(let i=0;i<3;i++)try{await request({kind:'list'});}catch{}return {events:[]};}}];
 const {snapshot:s}=await collect(f.options);assert.equal(n,1);assert.equal(s.telemetry[0].status,'failed');
});

test('review malformed budget ledger fails closed',()=>{assert.throws(()=>new Budget({days:[]},{},'2026-12-05T00:00:00Z'),e=>e.code==='LEDGER_INVALID');});
test('review special record keys do not pollute cache prototype',async t=>{
 const f=await fixture(t);f.options.transport=offline(async()=>({status:200,body:{events:[event('__proto__',{title:'Different'})]}}));
 const s=(await collect(f.options)).snapshot;assert.ok(Object.hasOwn(s.cache.starship,'__proto__'));assert.equal(s.ui.events.length,2);assert.equal({}.event,undefined);
});
test('review real SIGKILL leaves lock fail-closed and prior generation intact',async t=>{
 const f=await fixture(t);await collect(f.options);const prior=await f.options.store.current();
 const code=`import {Store,collect} from ${JSON.stringify(new URL('./pipeline.mjs',import.meta.url).href)};
 const mark=f=>Object.assign(f,{offline:true});await collect({store:new Store(${JSON.stringify(f.options.store.dir)}),curatedPath:${JSON.stringify(f.options.curatedPath)},now:'2026-12-05T00:00:00Z',slot:'crash',sources:[{id:'starship',read:async({request})=>request({})}],transport:mark(async()=>{process.kill(process.pid,'SIGKILL');}),publisher:mark(async()=>{})});`;
 const r=spawnSync(process.execPath,['--input-type=module','-e',code],{encoding:'utf8'});assert.equal(r.signal,'SIGKILL');
 await rejectCode(collect({...f.options,slot:'after-crash'}),'STORE_BUSY');assert.deepEqual(await f.options.store.current(),prior);
});
test('test network preload rejects builtin HTTPS without request',()=>{
 const r=spawnSync(process.execPath,['--require','./scripts/data02/no-network.cjs','-e',"require('node:https').get('https://example.invalid')"],{encoding:'utf8'});assert.notEqual(r.status,0);assert.match(r.stderr,/NETWORK_FORBIDDEN/);
});

test('review unknown/aliased source ID cannot bypass Berriz budget',async t=>{
 const f=await fixture(t);f.options.sources=[source('berriz')];await rejectCode(collect(f.options),'SOURCE_INVALID');assert.equal(f.calls.length,0);
});
test('T15 long run crossing UTC midnight charges actual request day',async t=>{
 const f=await fixture(t);f.options.now='2026-12-05T23:59:59Z';let n=0;
 f.options.clock=()=>n++===0?'2026-12-05T23:59:59Z':'2026-12-06T00:00:01Z';f.options.sources=[{id:'berriz-calendar',read:async({request})=>{await request({month:12});await request({month:1});return {events:[]};}}];
 f.options.policies={'berriz-calendar':{perRun:2,perDay:1}};
 const s=(await collect(f.options)).snapshot;assert.equal(s.telemetry[0].attempted,2);assert.equal(s.telemetry[0].status,'no-new');
 const ledger=await f.options.store.json('BUDGET',null);assert.equal(ledger.days['2026-12-05']['berriz-calendar'],1);assert.equal(ledger.days['2026-12-06']['berriz-calendar'],1);
});

test('T06 CLI invalid curated nonzero; previous data preserved',async t=>{
 const f=await fixture(t);await collect(f.options);const prior=await f.options.store.current();await writeFile(f.options.curatedPath,'bad');
 const file=path.join(f.dir,'cli-fixture.mjs');
 await writeFile(file,`export const options={storePath:${JSON.stringify(f.options.store.dir)},curatedPath:${JSON.stringify(f.options.curatedPath)},now:'2026-12-05T00:00:00Z',slot:'cli-slot',sources:[],transport:Object.assign(async()=>{throw Error('MUST_NOT_CALL')},{offline:true}),publisher:Object.assign(async()=>{throw Error('MUST_NOT_CALL')},{offline:true})};`);
 const r=spawnSync(process.execPath,['--require','./scripts/data02/no-network.cjs','scripts/data02/cli.mjs','--offline-fixture',file],{encoding:'utf8'});
 assert.equal(r.status,1);assert.match(r.stderr,/CURATED_UNREADABLE/);assert.ok(!r.stderr.includes('MUST_NOT_CALL'));assert.deepEqual(await f.options.store.current(),prior);
});
test('T14 CLI arbitrary PipelineError code never prints secret',async t=>{
 const f=await fixture(t);const secret=['SYNTHETIC','CLI','CANARY'].join('_');const file=path.join(f.dir,'cli-secret.mjs');
 await writeFile(file,`import {PipelineError} from ${JSON.stringify(new URL('./pipeline.mjs',import.meta.url).href)};throw new PipelineError(${JSON.stringify(secret)});`);
 const r=spawnSync(process.execPath,['scripts/data02/cli.mjs','--offline-fixture',file],{encoding:'utf8'});assert.equal(r.status,1);assert.ok(!r.stderr.includes(secret));assert.match(r.stderr,/FATAL/);
});
test('T08 cross-language and adjacent-day lookalikes remain separate',()=>{
 const m=mergeEvents([event('manual')],[event('ko',{title:'아이브 콘서트'}),event('next',{date:'2026-12-06'})].map(e=>({event:e,source_id:'starship'})));assert.equal(m.events.length,3);
});
