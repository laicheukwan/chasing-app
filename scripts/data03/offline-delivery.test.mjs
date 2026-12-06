import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {execFileSync} from 'node:child_process';
import {Store,collect} from '../data02/pipeline.mjs';
import {FIXTURE_REF,LocalGitPublisher} from './git-publisher.mjs';
import {fixtureDelivery} from './offline-delivery.mjs';
import {fixtureAdapters} from './fixture-adapters.mjs';

test('D03 collect to bare Git and reconcile lost receipt without recollection',async t=>{
 const dir=await mkdtemp(join(tmpdir(),'d03-delivery-'));
 t.after(()=>rm(dir,{recursive:true,force:true}));
 const bare=join(dir,'remote.git'),writer=join(dir,'writer');
 const git=(cwd,...args)=>execFileSync('git',['-C',cwd,...args],{
  env:{PATH:process.env.PATH,GIT_ALLOW_PROTOCOL:'file',GIT_CONFIG_NOSYSTEM:'1',GIT_CONFIG_GLOBAL:'/dev/null'},
  encoding:'utf8',timeout:10000,stdio:['ignore','pipe','pipe']
 }).trim();
 git(dir,'init','--bare',bare);
 git(dir,'init',writer);
 git(writer,'-c','user.name=Fixture','-c','user.email=fixture@example.invalid','commit','--allow-empty','-m','base');
 const parent=git(writer,'rev-parse','HEAD');
 git(writer,'push',bare,'HEAD:'+FIXTURE_REF);
 let lose=true;
 const publisher=new LocalGitPublisher({bare,afterPush:()=>{if(lose)throw Error('fixture loses receipt');}});
 const lease=publisher.rotateLease();
 const curatedPath=join(dir,'curated.json');
 const event={id:'synthetic',star:'IVE',title:'Synthetic show',date:'2026-12-05'};
 await writeFile(curatedPath,JSON.stringify({events:[]}));
 const {sources,transport}=fixtureAdapters({x:{synthetic:true,parts:[{status:200,body:{timeline:{posts:[event]},nextCursor:'fixture-next'}}]}});
 let requests=0;
 const options={store:new Store(join(dir,'store')),curatedPath,slot:'fixture-slot',now:'2026-12-05T00:00:00Z',
  sources,transport:Object.assign(async(...args)=>{requests++;return transport(...args);},{offline:true}),
  publisher:fixtureDelivery(publisher,{writer,lease,parent})};
 await assert.rejects(collect(options),error=>error.code==='PUSH_UNKNOWN');
 assert.equal(await options.store.current(),null);
 const tip=git(bare,'rev-parse',FIXTURE_REF);
 assert.notEqual(tip,parent);
 lose=false;
 assert.equal((await collect(options)).recovered,true);
 assert.equal(requests,1);
 assert.equal(git(bare,'rev-parse',FIXTURE_REF),tip);
 assert.deepEqual(JSON.parse(git(bare,'show',tip+':data/events.json')).events,[event]);
 assert.equal(JSON.parse(git(bare,'show',tip+':data/state.json')).cursors.x,'fixture-next');
 assert.equal(JSON.parse(git(bare,'show',tip+':data/provenance.json')).provenance[0].source_record_id,event.id);
 assert.equal(git(writer,'status','--porcelain'),'');
});
