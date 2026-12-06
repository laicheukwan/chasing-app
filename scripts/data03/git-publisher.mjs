// DATA-03 隔離發布器。只接受系統暫存目錄內的本機 Git 夾具。
import { spawnSync } from 'node:child_process';
import { createHash, randomUUID } from 'node:crypto';
import {
  mkdirSync, mkdtempSync, readFileSync, realpathSync, renameSync, rmSync, rmdirSync, statSync, writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';

export const FIXTURE_REF = 'refs/heads/data03-fixture';
const ARTIFACTS = ['data/events.json', 'data/state.json', 'data/provenance.json'];
const RECEIPT = 'data/data03-receipt.json';

export class PublishError extends Error {
  constructor(code) { super(code); this.code = code; }
}
const reject = code => { throw new PublishError(code); };
const sha = bytes => createHash('sha256').update(bytes).digest('hex');

function fixturePath(value) {
  if(typeof value!=='string' || !path.isAbsolute(value)) reject('NOT_LOCAL_FIXTURE');
  const root=realpathSync(tmpdir());
  let resolved;
  try { resolved=realpathSync(value); } catch { reject('NOT_LOCAL_FIXTURE'); }
  const rel=path.relative(root,resolved);
  if(!rel || rel==='..' || rel.startsWith('..'+path.sep) || path.isAbsolute(rel) || !statSync(resolved).isDirectory()) {
    reject('NOT_LOCAL_FIXTURE');
  }
  return resolved;
}

function git(cwd, args, { input, index, allowFailure=false } = {}) {
  // 不繼承 Git repository/index 設定、全域設定、網路協定或互動憑證。
  const env={
    PATH:process.env.PATH, GIT_ALLOW_PROTOCOL:'file', GIT_CONFIG_NOSYSTEM:'1',
    GIT_CONFIG_GLOBAL:'/dev/null', GIT_TERMINAL_PROMPT:'0',
    GIT_AUTHOR_NAME:'DATA-03 Fixture', GIT_AUTHOR_EMAIL:'fixture@example.invalid',
    GIT_COMMITTER_NAME:'DATA-03 Fixture', GIT_COMMITTER_EMAIL:'fixture@example.invalid',
  };
  if(index) env.GIT_INDEX_FILE=index;
  const result=spawnSync('git',['-C',cwd,...args],{
    env,input,timeout:10000,maxBuffer:8*1024*1024,
  });
  if(!allowFailure && (result.error || result.status!==0)) reject('LOCAL_GIT_FAILED');
  return result;
}

const str = result => result.stdout.toString('utf8').trim();

function encodeBundle(bundle) {
  if(!bundle || typeof bundle!=='object' || Object.keys(bundle).sort().join('\n')!==[...ARTIFACTS].sort().join('\n')) {
    reject('INVALID_BUNDLE');
  }
  const bytes=ARTIFACTS.map(file=>{
    const value=bundle[file];
    if(typeof value!=='string' && !Buffer.isBuffer(value)) reject('INVALID_BUNDLE');
    const content=Buffer.from(value);
    try { JSON.parse(content.toString('utf8')); } catch { reject('INVALID_BUNDLE'); }
    return [file,content];
  });
  const files=Object.fromEntries(bytes.map(([file,content])=>[file,sha(content)]));
  return {bytes,files,digest:sha(JSON.stringify(files))};
}

function validateRequest(slot, parent) {
  if(typeof slot!=='string' || !/^[a-z0-9][a-z0-9-]{0,63}$/.test(slot)) reject('INVALID_SLOT');
  if(parent!==undefined && (typeof parent!=='string' || !/^[a-f0-9]{40}$/.test(parent))) reject('INVALID_PARENT');
}

export class LocalGitPublisher {
  constructor({ bare, afterPush }={}) {
    this.bare=fixturePath(bare);
    if(str(git(this.bare,['rev-parse','--is-bare-repository']))!=='true' ||
        fixturePath(str(git(this.bare,['rev-parse','--absolute-git-dir'])))!==this.bare) reject('NOT_BARE_FIXTURE');
    this.afterPush=afterPush;
    this.lock=path.join(this.bare,'data03-publisher.lock');
    this.lease=path.join(this.bare,'data03-publisher.lease');
  }

  // 鎖覆蓋租約更新、推送及讀回。程序中斷後殘鎖要求人工對帳。
  withLock(fn) {
    try { mkdirSync(this.lock); } catch(error) {
      if(error.code==='EEXIST') reject('PUBLISHER_BUSY');
      throw error;
    }
    try { return fn(); } finally { rmdirSync(this.lock); }
  }

  rotateLease() {
    return this.withLock(()=>{
      const token=randomUUID();
      const candidate=path.join(this.lock,'lease');
      writeFileSync(candidate,token,{flag:'wx',mode:0o600});
      renameSync(candidate,this.lease);
      return token;
    });
  }

  assertLease(token) {
    let current;
    try { current=readFileSync(this.lease,'utf8'); } catch { reject('STALE_WRITER'); }
    if(typeof token!=='string' || current!==token) reject('STALE_WRITER');
  }

  tip() { return str(git(this.bare,['rev-parse','--verify',FIXTURE_REF])); }

  findReceipt(tip, slot, bundle) {
    const history=str(git(this.bare,['log','--first-parent','--format=%H',tip,'--',RECEIPT]));
    if(!history) return null;
    for(const commit of history.split('\n')) {
      let receipt;
      try { receipt=JSON.parse(str(git(this.bare,['show',commit+':'+RECEIPT]))); }
      catch { reject('INVALID_RECEIPT'); }
      if(receipt.slot!==slot) continue;
      if(receipt.digest!==bundle.digest) reject('SLOT_BUNDLE_CHANGED');
      for(const [file,content] of bundle.bytes) {
        const actual=git(this.bare,['show',commit+':'+file]).stdout;
        if(!actual.equals(content) || receipt.files?.[file]!==sha(actual)) reject('INVALID_RECEIPT');
      }
      return {commit,digest:bundle.digest,status:'confirmed'};
    }
    return null;
  }

  // 結果未知時可單獨讀回，此方法無提交或推送。
  reconcile({ slot, bundle }) {
    validateRequest(slot);
    const encoded=encodeBundle(bundle);
    return this.withLock(()=>this.findReceipt(this.tip(),slot,encoded) ?? {status:'unconfirmed',digest:encoded.digest});
  }

  publish({ writer, lease, parent, slot, bundle, requireTip=false }) {
    validateRequest(slot,parent);
    if(parent===undefined) reject('INVALID_PARENT');
    const encoded=encodeBundle(bundle);
    const cwd=fixturePath(writer);
    // gitfile 指向的實際物件目錄也必須屬於離線夾具。
    fixturePath(str(git(cwd,['rev-parse','--path-format=absolute','--git-common-dir'])));
    return this.withLock(()=>{
      this.assertLease(lease);
      const before=this.tip();
      const known=this.findReceipt(before,slot,encoded);
      if(known) {
        // 嚴格管線模式：歷史回執可供唯讀對帳，但不得被當成當前發布成功。
        if(requireTip && (known.commit!==before ||
            (known.commit!==parent && str(git(this.bare,['rev-parse',known.commit+'^']))!==parent))) {
          reject('REMOTE_DIVERGED');
        }
        return known;
      }
      if(before!==parent) reject('REMOTE_DIVERGED');
      const indexDir=mkdtempSync(path.join(tmpdir(),'data03-index-'));
      const index=path.join(indexDir,'index');
      try {
        // 私有 index 只改三檔及回執，工作樹與既有 index 均保持原樣。
        git(cwd,['read-tree',parent],{index});
        const receipt=JSON.stringify({slot,digest:encoded.digest,files:encoded.files})+'\n';
        for(const [file,input] of [...encoded.bytes,[RECEIPT,receipt]]) {
          const blob=str(git(cwd,['hash-object','-w','--stdin'],{input}));
          git(cwd,['update-index','--add','--cacheinfo','100644,'+blob+','+file],{index});
        }
        const tree=str(git(cwd,['write-tree'],{index}));
        const commit=str(git(cwd,['commit-tree',tree,'-p',parent,'-m','DATA-03 fixture publication'],{index}));
        const result=git(cwd,['push','--porcelain','--',this.bare,commit+':'+FIXTURE_REF],{allowFailure:true});
        if(result.error) reject('PUSH_UNKNOWN');
        if(result.status!==0) {
          if(/\[(?:remote )?rejected\]/.test(result.stdout.toString('utf8'))) reject('PUSH_REJECTED');
          reject('PUSH_UNKNOWN');
        }
        try { this.afterPush?.(); } catch { reject('PUSH_UNKNOWN'); }
        const confirmed=this.findReceipt(this.tip(),slot,encoded);
        if(confirmed?.commit!==commit) reject('PUSH_UNKNOWN');
        return confirmed;
      } finally {
        rmSync(indexDir,{recursive:true,force:true});
      }
    });
  }
}
