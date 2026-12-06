import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fixtureAdapters,sourceIds} from './fixture-adapters.mjs';
import {collect,Store} from '../data02/pipeline.mjs';

const shape={x:['timeline','posts'],'ive-site':['page','items'],starship:['data','notices'],
 youtube:['playlist','items'],instagram:['feed','items'],'berriz-notices':['notices','items'],'berriz-calendar':['calendar','events']};
const event={id:'fixture-e',title:'Synthetic only',star:'IVE',date:'2026-12-05',route:['Left'],guide:{checklist:['Check']},time:'未公布'};
const part=(id,rows=[event],extra={})=>{const [root,key]=shape[id];return {status:200,body:{[root]:{[key]:rows},...extra}};};
const entry=(...parts)=>({synthetic:true,parts});
async function snapshot(t,fixtures,secrets=[]) {
 const dir=await mkdtemp(join(tmpdir(),'d03-fixture-'));
 t.after(()=>rm(dir,{recursive:true,force:true}));
 const curatedPath=join(dir,'curated.json');
 await writeFile(curatedPath,JSON.stringify({events:[]}));
 const budget={perRun:5,perDay:6};
 const result=await collect({
  ...fixtureAdapters(fixtures,{secrets}),secrets,curatedPath,store:new Store(join(dir,'store')),
  slot:'fixtures',now:'2026-12-05T00:00:00Z',platformPolicy:budget,
  policies:{'berriz-notices':budget,'berriz-calendar':budget},
  publisher:Object.assign(async()=>{}, {offline:true})
 });
 return result.snapshot;
}
for(const id of sourceIds) test('D03-01 synthetic source and UI fields '+id,async t=>{
 const s=await snapshot(t,{[id]:entry(part(id,[{...event,extra:'discard'}],{nextCursor:'cursor-fixture'}))});
 assert.deepEqual(s.ui.events,[event]);
 assert.deepEqual(Object.keys(s.ui).sort(),['events','source','stars','updatedAt']);
 assert.equal(s.cursors[id],'cursor-fixture');
 assert.equal(s.telemetry.find(source=>source.source_id===id).status,'ok');
 assert.equal(s.telemetry.filter(source=>source.status==='disabled').length,6);
});
test('D03-01 absent or unmarked fixtures cannot enable sources',()=>{
 assert.ok(fixtureAdapters({}).sources.every(source=>!source.enabled));
 assert.throws(()=>fixtureAdapters({x:{parts:[part('x')]}}));
 assert.throws(()=>fixtureAdapters({unknown:entry(part('x'))}));
});
test('D03-01 valid empty, business error and drift are distinct',async t=>{
 const s=await snapshot(t,{youtube:entry(part('youtube',[])),starship:entry(part('starship',[],{errors:[{}]})),x:entry({status:200,body:{}})});
 const states=Object.fromEntries(s.telemetry.map(source=>[source.source_id,source.status]));
 assert.equal(states.youtube,'no-new');
 assert.equal(states.starship,'failed');
 assert.equal(states.x,'failed');
});
test('D03-01 valid portion survives subsequent timeout without advancing cursor',async t=>{
 const s=await snapshot(t,{'berriz-calendar':entry(part('berriz-calendar',[event],{nextCursor:'cursor-fixture'}),{failure:'TIMEOUT'})});
 assert.deepEqual(s.ui.events,[event]);
 assert.equal(s.cursors['berriz-calendar'],undefined);
 assert.equal(s.telemetry.find(source=>source.source_id==='berriz-calendar').status,'degraded');
});
test('D03-01 known secret canary in allowed fields never reaches snapshot',async t=>{
 const canary='synthetic-private-value';
 const s=await snapshot(t,{x:entry(part('x',[{...event,title:canary}])),instagram:entry(part('instagram',[event],{nextCursor:canary}))},[canary]);
 assert.equal(s.ui.events.length,0);
 assert.ok(!JSON.stringify(s).includes(canary));
});

test('D03-01 only plain HTTPS links enter public URL fields',async t=>{
 const safe={...event,ticket_url:'https://example.invalid/events'};
 const links=['https://example.invalid/events?ref=synthetic','https://synthetic@example.invalid/events'];
 const s=await snapshot(t,{x:entry(part('x',[safe])),instagram:entry(part('instagram',[{...event,ticket_url:links[0]}])),
  youtube:entry(part('youtube',[{...event,vote_url:links[1]}]))});
 assert.deepEqual(s.ui.events,[safe]);
 assert.equal(s.telemetry.find(source=>source.source_id==='instagram').status,'failed');
 assert.equal(s.telemetry.find(source=>source.source_id==='youtube').status,'failed');
});
