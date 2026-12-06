// 雙 worktree、裸倉庫與拒絕 hook 均建在 OS 暫存目錄。
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { FIXTURE_REF, LocalGitPublisher } from './git-publisher.mjs';

const git=(cwd,...args)=>execFileSync('git',['-C',cwd,...args],{
  env:{
    PATH:process.env.PATH,GIT_ALLOW_PROTOCOL:'file',GIT_CONFIG_GLOBAL:'/dev/null',GIT_CONFIG_NOSYSTEM:'1',
    GIT_AUTHOR_NAME:'Fixture',GIT_AUTHOR_EMAIL:'a@example.invalid',
    GIT_COMMITTER_NAME:'Fixture',GIT_COMMITTER_EMAIL:'a@example.invalid',
  },
  timeout:10000,encoding:'utf8',stdio:['ignore','pipe','pipe'],
});

function setup(t, options) {
  const root=mkdtempSync(path.join(tmpdir(),'data03-publisher-test-'));
  t.after(()=>rmSync(root,{recursive:true,force:true}));
  const [source,bare,a,b]=['seed','bare','a','b'].map(x=>path.join(root,x));
  mkdirSync(source);
  git(root,'init','--bare',bare);
  git(source,'init','-b','fixture-seed');
  writeFileSync(path.join(source,'readme.txt'),'untouched\n');
  git(source,'add','readme.txt');
  git(source,'commit','-m','fixture base');
  const parent=git(source,'rev-parse','HEAD').trim();
  git(source,'push',bare,parent+':'+FIXTURE_REF);
  git(source,'worktree','add','--detach',a,parent);
  git(source,'worktree','add','--detach',b,parent);
  return {root,source,bare,a,b,parent,publisher:new LocalGitPublisher({bare,...options})};
}

const bundle=(n=1)=>({
  'data/events.json':JSON.stringify({updatedAt:'2026-12-05',source:'fixture',stars:[],events:[{id:n}]}),
  'data/state.json':JSON.stringify({cursor:n}),
  'data/provenance.json':JSON.stringify({history:[n]}),
});
const rejects=(fn,code)=>assert.throws(fn,error=>error.code===code);

test('D03-02 publishes one atomic commit with exact bundle bytes and clean worktrees', t=>{
  const f=setup(t);
  const payload=bundle();
  const result=f.publisher.publish({writer:f.a,parent:f.parent,lease:f.publisher.rotateLease(),slot:'slot-a',bundle:payload});
  assert.equal(result.status,'confirmed');
  assert.equal(f.publisher.tip(),result.commit);
  assert.equal(git(f.bare,'rev-list','--count',f.parent+'..'+result.commit).trim(),'1');
  assert.equal(git(f.bare,'rev-parse',result.commit+'^').trim(),f.parent);
  assert.deepEqual(git(f.bare,'diff-tree','--no-commit-id','--name-only','-r',result.commit).trim().split('\n'),
    ['data/data03-receipt.json','data/events.json','data/provenance.json','data/state.json']);
  for(const [file,bytes] of Object.entries(payload)) assert.equal(git(f.bare,'show',result.commit+':'+file),bytes);
  for(const writer of [f.a,f.b]) {
    assert.equal(git(writer,'status','--porcelain'),'');
    assert.equal(git(writer,'rev-parse','HEAD').trim(),f.parent);
  }
});

test('D03-02 retry from second worktree confirms same digest without republishing', t=>{
  const f=setup(t);
  const input={writer:f.a,parent:f.parent,lease:f.publisher.rotateLease(),slot:'slot-a',bundle:bundle()};
  const first=f.publisher.publish(input);
  assert.deepEqual(f.publisher.publish({...input,writer:f.b}),first);
  rejects(()=>f.publisher.publish({...input,writer:f.b,bundle:bundle(2)}),'SLOT_BUNDLE_CHANGED');
  assert.equal(f.publisher.tip(),first.commit);
});

test('D03-02 lost response after accepted push reconciles exact publication', t=>{
  const f=setup(t,{afterPush(){throw Error('simulated lost acknowledgment');}});
  const input={writer:f.a,parent:f.parent,lease:f.publisher.rotateLease(),slot:'slot-a',bundle:bundle()};
  rejects(()=>f.publisher.publish(input),'PUSH_UNKNOWN');
  const actual=f.publisher.reconcile(input);
  assert.equal(actual.status,'confirmed');
  assert.equal(actual.commit,f.publisher.tip());
  assert.deepEqual(f.publisher.publish({...input,writer:f.b}),actual);
  assert.equal(git(f.bare,'rev-list','--count',f.parent+'..'+actual.commit).trim(),'1');
});

test('D03-03 bare pre-receive rejection preserves old ref and leaves no published receipt', t=>{
  const f=setup(t);
  writeFileSync(path.join(f.bare,'hooks','pre-receive'),'#!/bin/sh\nexit 1\n',{mode:0o700});
  const input={writer:f.a,parent:f.parent,lease:f.publisher.rotateLease(),slot:'slot-a',bundle:bundle()};
  rejects(()=>f.publisher.publish(input),'PUSH_REJECTED');
  assert.equal(f.publisher.tip(),f.parent);
  assert.equal(f.publisher.reconcile(input).status,'unconfirmed');
});

test('D03-03 competing worktree parent is rejected after first publication', t=>{
  const f=setup(t);
  const lease=f.publisher.rotateLease();
  const first=f.publisher.publish({writer:f.a,parent:f.parent,lease,slot:'slot-a',bundle:bundle()});
  rejects(()=>f.publisher.publish({writer:f.b,parent:f.parent,lease,slot:'slot-b',bundle:bundle(2)}),'REMOTE_DIVERGED');
  assert.equal(f.publisher.tip(),first.commit);
});

test('D03-03 rotation fences stale writer even with unchanged Git parent', t=>{
  const f=setup(t);
  const stale=f.publisher.rotateLease();
  // 另一控制器實例也必須使用相同 bare 倉庫的持久代次。
  const lease=new LocalGitPublisher({bare:f.bare}).rotateLease();
  rejects(()=>f.publisher.publish({writer:f.a,parent:f.parent,lease:stale,slot:'slot-a',bundle:bundle()}),'STALE_WRITER');
  assert.equal(f.publisher.tip(),f.parent);
  assert.equal(f.publisher.publish({writer:f.b,parent:f.parent,lease,slot:'slot-a',bundle:bundle()}).status,'confirmed');
});

test('D03-03 pending publication excludes concurrent lease rotation', t=>{
  let error;
  const f=setup(t,{afterPush(){
    try { new LocalGitPublisher({bare:f.bare}).rotateLease(); } catch(e) { error=e.code; }
  }});
  const result=f.publisher.publish({writer:f.a,parent:f.parent,lease:f.publisher.rotateLease(),slot:'slot-a',bundle:bundle()});
  assert.equal(result.status,'confirmed');
  assert.equal(error,'PUBLISHER_BUSY');
});

test('D03-02 only allowlisted fixture paths and all three files are permitted', t=>{
  const f=setup(t);
  rejects(()=>new LocalGitPublisher({bare:'https://example.invalid/git'}),'NOT_LOCAL_FIXTURE');
  rejects(()=>new LocalGitPublisher({bare:f.a}),'NOT_BARE_FIXTURE');
  const input={writer:f.a,parent:f.parent,lease:f.publisher.rotateLease(),slot:'slot-a'};
  rejects(()=>f.publisher.publish({...input,bundle:{...bundle(),'other.json':'{}'}}),'INVALID_BUNDLE');
  rejects(()=>f.publisher.publish({...input,bundle:{'data/events.json':'{}'}}),'INVALID_BUNDLE');
  assert.equal(f.publisher.tip(),f.parent);
});
