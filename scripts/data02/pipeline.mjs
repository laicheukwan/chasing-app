// DATA-02 隔離原型：只接受離線 transport，不匯入正式採集器或讀取憑證。
import { mkdir, readFile, writeFile, rename, unlink, open } from 'node:fs/promises';
import path from 'node:path';
import { createHash, randomUUID } from 'node:crypto';

export class PipelineError extends Error {
  constructor(code) { super(code); this.code = code; }
}
const fail = code => { throw new PipelineError(code); };
const clone = x => structuredClone(x);
const SOURCE_IDS = new Set(['x','ive-site','starship','youtube','instagram','berriz-notices','berriz-calendar']);
const sha = x => createHash('sha256').update(x).digest('hex');
const ids = /^(?!(?:constructor|prototype)$)[a-z0-9][a-z0-9-]{0,63}$/;
const iso = value => typeof value === 'string' && Number.isFinite(Date.parse(value));
export function validEvent(e) {
  if (!e || typeof e !== 'object') return false;
  if (!['id', 'star', 'title', 'date'].every(k => typeof e[k] === 'string' && e[k].trim())) return false;
  if (!/^\d{4}-\d{2}-\d{2}$/.test(e.date)) return false;
  const d = new Date(`${e.date}T00:00:00Z`);
  return Number.isFinite(+d) && d.toISOString().slice(0, 10) === e.date;
}
// 來源資料拒絕憑證欄位、敏感查詢及測試秘密；不嘗試改寫產品文字。
export function assertSafe(value, secrets = []) {
  const text = JSON.stringify(value);
  if (secrets.some(s => typeof s === 'string' && s.length && text.includes(s))) fail('SOURCE_INVALID');
  function visit(v) {
    if (v && typeof v === 'object') for (const [k,x] of Object.entries(v)) {
      if (/token|secret|password|authorization|cookie|api.?key/i.test(k)) fail('SOURCE_INVALID');
      visit(x);
    }
    if (typeof v === 'string' && (/gh[pousr]_[A-Za-z0-9_]+|github_pat_[A-Za-z0-9_]+|Bearer\s+\S+/i.test(v) ||
      /[?&](token|key|secret|signature|auth|api_key)=/i.test(v) || /https?:\/\/[^/\s]+@/i.test(v))) fail('SOURCE_INVALID');
  }
  visit(value);
}
export function validateCurated(x) {
  if (!x || !Array.isArray(x.events) || !x.events.every(validEvent)) fail('CURATED_INVALID');
  if (new Set(x.events.map(e => e.id)).size !== x.events.length) fail('CURATED_DUPLICATE_ID');
  return clone(x.events);
}
// 採白名單輸出：不記錄 Error.message、URL、headers、body 或使用者輸入。
export function publicError(e) {
  const allowed = new Set(['HTTP_403','HTTP_429','HTTP_ERROR','TIMEOUT','TRANSPORT_ERROR','SCHEMA_INVALID','REQUEST_LIMIT','SOURCE_INVALID','RETRY_FORBIDDEN','BUDGET_INVALID','CLOCK_ROLLBACK','PLATFORM_STOPPED','CONCURRENT_REQUEST','LEDGER_INVALID']);
  return allowed.has(e?.code) ? e.code : 'SOURCE_ERROR';
}
export function safeTelemetry(r) {
  return {
    source_id: r.source_id, status: r.status, attempted: r.attempted,
    succeeded: r.succeeded, failed: r.failed, raw_count: r.raw_count,
    candidate_count: r.candidate_count, errors: [...new Set(r.errors.map(publicError))],
  };
}
function validRecordStatuses(marks) {return Array.isArray(marks)&&marks.every(x=>x&&typeof x.id==='string'&&['active','withdrawn','cancelled'].includes(x.status))&&new Set(marks.map(x=>x.id)).size===marks.length;}
function validatePolicy(p) {
  if (!p || !Number.isSafeInteger(p.perRun) || !Number.isSafeInteger(p.perDay) || p.perRun < 0 || p.perDay < 0) fail('BUDGET_INVALID');
}
// 先計額再呼叫 transport；失敗不退額；UTC 日分桶，禁止時鐘倒退及自動重試。
export class Budget {
  constructor(ledger, policies, now) {
    if(!ledger || typeof ledger!=='object' || !ledger.days || Array.isArray(ledger.days) || typeof ledger.days!=='object') fail('LEDGER_INVALID');
    if(ledger.lastRequestAt!==undefined&&!iso(ledger.lastRequestAt)) fail('LEDGER_INVALID');
    this.ledger = ledger; this.policies = policies; this.now = now; this.run = {};
    if (!iso(now)) fail('CLOCK_INVALID');
    const day = new Date(now).toISOString().slice(0,10);
    if (ledger.lastDay && ledger.lastDay > day) fail('CLOCK_ROLLBACK');
    ledger.lastDay = day; ledger.days ??= {}; ledger.days[day] ??= {};
    this.day = day;
  }
  reserve(source, instant = this.now) { return this.reserveMany([source],instant); }
  // 模組與平台先共同預檢，再一次計額；任何一層不足均不呼叫 transport。
  reserveMany(sources, instant = this.now) {
    if(!iso(instant)) fail('CLOCK_INVALID');
    const day=new Date(instant).toISOString().slice(0,10);
    if(this.ledger.lastDay > day || this.ledger.lastRequestAt && Date.parse(instant)<Date.parse(this.ledger.lastRequestAt)) fail('CLOCK_ROLLBACK');
    const bucket=this.ledger.days[day]??{};
    if(!bucket || typeof bucket!=='object' || Array.isArray(bucket)) fail('LEDGER_INVALID');
    // 舊版只有模組計數。平台首次扣額時沿用其總和，避免版本切換重發額度。
    let platformDaily;
    if(sources.includes('berriz-platform')) {
      const counts = [bucket['berriz-notices'] ?? 0, bucket['berriz-calendar'] ?? 0];
      if(counts.some(count => !Number.isSafeInteger(count) || count < 0)) fail('LEDGER_INVALID');
      const moduleTotal = counts[0] + counts[1];
      platformDaily = bucket['berriz-platform'] ?? moduleTotal;
      if(!Number.isSafeInteger(moduleTotal) || !Number.isSafeInteger(platformDaily) || platformDaily < moduleTotal) fail('LEDGER_INVALID');
    }
    const dailyCount = source => source === 'berriz-platform' && platformDaily !== undefined
      ? platformDaily : bucket[source] ?? 0;
    for(const source of sources) {
      const p=this.policies[source];validatePolicy(p);
      const daily=dailyCount(source);const run=this.run[source]??0;
      if(!Number.isSafeInteger(daily)||daily<0) fail('LEDGER_INVALID');
      if(run>=p.perRun || daily>=p.perDay) fail('REQUEST_LIMIT');
    }
    this.day=day;this.ledger.lastDay=day;this.ledger.lastRequestAt=new Date(instant).toISOString();this.ledger.days[day]??={};
    // 預存下一份計數，避免共享 bucket 更新順序影響本次額度。
    const updatedCounts=sources.map(source=>[source,dailyCount(source)+1]);
    for(const [source,count] of updatedCounts) {
      this.run[source]=(this.run[source]??0)+1;
      this.ledger.days[day][source]=count;
    }
  }
}

// UI 欄位不新增；來源與合併資訊只進 sidecar。不同藝人／日期／情境不模糊合併。
export function mergeEvents(curated, candidates) {
  const events = clone(curated); const provenance = [];
  for (const c of candidates) {
    const e = c.event;
    if (!validEvent(e) || !ids.test(c.source_id)) fail('SOURCE_INVALID');
    const sameId = events.find(x => x.id === e.id);
    if (sameId && (sameId.star !== e.star || sameId.date !== e.date || ['time','location','platform'].some(k=>sameId[k]!==e[k]))) fail('IDENTITY_CONFLICT');
    const exact = sameId || events.find(x => x.star === e.star && x.date === e.date && x.title === e.title &&
      ['time','location','platform','ticket_url'].every(k => x[k] === e[k]));
    const reason = sameId ? 'same-id' : exact ? 'exact-context' : 'retained';
    if (!exact) events.push(clone(e));
    provenance.push({ source_id: c.source_id, source_record_id: e.id, canonical_id: exact?.id ?? e.id,
      reason, observed_at: c.observed_at, parser_version: 'data02-v1' });
  }
  events.sort((a,b) => a.date.localeCompare(b.date) || a.id.localeCompare(b.id));
  return { events, provenance };
}

// 完整快照與游標同一 JSON generation，CURRENT rename 為唯一可見發布點。
// 這是隔離 store，未直接寫正式 data/events.json 或 data/state.json。
export class Store {
  constructor(dir, fault = () => {}) { this.dir = dir; this.fault = fault; }
  async init() { await mkdir(this.dir, { recursive: true }); }
  async lock(fn) {
    await this.init(); let h;
    try { h = await open(path.join(this.dir,'LOCK'),'wx'); } catch (e) { if(e.code === 'EEXIST') fail('STORE_BUSY'); throw e; }
    try { return await fn(); } finally { await h.close(); await unlink(path.join(this.dir,'LOCK')); }
  }
  async atomic(name, data) {
    const tmp = path.join(this.dir, `${name}.${randomUUID()}.tmp`);
    const h = await open(tmp,'wx');
    try { await h.writeFile(data); await h.sync(); } finally { await h.close(); }
    await rename(tmp,path.join(this.dir,name));
    const d = await open(this.dir,'r'); try { await d.sync(); } finally { await d.close(); }
  }
  async json(name, fallback) {
    try { return JSON.parse(await readFile(path.join(this.dir,name),'utf8')); }
    catch(e) { if(e.code === 'ENOENT') return fallback; fail('STORE_CORRUPT'); }
  }
  async current() {
    let ptr;
    try { ptr = await readFile(path.join(this.dir,'CURRENT'),'utf8'); }
    catch(e) { if(e.code === 'ENOENT') return null; throw e; }
    if (!/^[a-f0-9]{64}$/.test(ptr)) fail('STORE_CORRUPT');
    const bytes = await readFile(path.join(this.dir,`${ptr}.json`),'utf8');
    if(sha(bytes)!==ptr) fail('STORE_CORRUPT');
    return JSON.parse(bytes);
  }
  async prepare(snapshot) {
    const bytes = JSON.stringify(snapshot); const digest = sha(bytes);
    await this.atomic(`${digest}.json`,bytes); await this.fault('after-generation');
    await this.atomic('PENDING',JSON.stringify({ digest }));
    await this.fault('after-pending'); return digest;
  }
  async finish(publisher) {
    const pending = await this.json('PENDING',null); if(!pending) return;
    if(!/^[a-f0-9]{64}$/.test(pending.digest)) fail('STORE_CORRUPT');
    const bytes = await readFile(path.join(this.dir,`${pending.digest}.json`),'utf8');
    if(sha(bytes)!==pending.digest) fail('STORE_CORRUPT');
    // publisher 必須以 digest 冪等發布整個 bundle；正式 Git adapter 尚未批准接入。
    // 將已確認的本機 generation 傳給發布器核對上一筆 Git 回執，不盲目採用遠端 tip。
    await publisher(pending.digest,JSON.parse(bytes),await this.current()); await this.fault('after-publish');
    await this.atomic('CURRENT',pending.digest); await this.fault('after-current');
    await unlink(path.join(this.dir,'PENDING'));
  }
}

export async function collect({ store, curatedPath, sources, policies = {}, platformPolicy, now, slot, transport, publisher, secrets = [], clock = () => now }) {
  if (transport?.offline !== true || publisher?.offline !== true) fail('OFFLINE_ONLY');
  if (!iso(now) || !ids.test(slot)) fail('INPUT_INVALID');
  return store.lock(async () => {
    // 先完成尚未確認的發布，不重抓來源；任何 publisher 失敗保留 PENDING 及舊 CURRENT。
    let curated;
    try { curated = validateCurated(JSON.parse(await readFile(curatedPath,'utf8'))); }
    catch(e) { if(e instanceof PipelineError) throw e; fail('CURATED_UNREADABLE'); }
    assertSafe(curated,secrets);
    const curatedDigest=sha(JSON.stringify(curated));
    const pending = await store.json('PENDING',null);
    if(pending) {
      if(!/^[a-f0-9]{64}$/.test(pending.digest)) fail('STORE_CORRUPT');
      const staged=await store.json(`${pending.digest}.json`,null);
      if(staged?.curatedDigest!==curatedDigest) fail('CURATED_CHANGED');
      await store.finish(publisher); return { recovered: true, snapshot: await store.current() };
    }
    const previous = await store.current();
    if(previous?.completedSlots?.includes(slot)) {
      const original=previous.slotDigests?.[slot]??(previous.slot===slot?previous.curatedDigest:null);
      if(!original) fail('SLOT_REPLAY_REQUIRES_REVIEW');
      if(original!==curatedDigest) fail('SLOT_CURATED_CHANGED');
      return { duplicate: true, snapshot: previous };
    }
    if(!Array.isArray(sources) || new Set(sources.map(s=>s.id)).size!==sources.length || sources.some(s=>!SOURCE_IDS.has(s.id))) fail('SOURCE_INVALID');
    const ledger = await store.json('BUDGET', { days: {} });
    const budget = new Budget(ledger,{...policies,'berriz-platform':platformPolicy},now);
    let platformStopped=Boolean(ledger.platformHalt||ledger.platformPending);let ledgerFatal=false;
    const persistLedger=async()=>{try{await store.atomic('BUDGET',JSON.stringify(ledger));}catch{ledgerFatal=true;fail('LEDGER_WRITE_FAILED');}};
    const cache = clone(previous?.cache ?? {}); const cursors = clone(previous?.cursors ?? {}); const telemetry = [];
    for(const s of sources) {
      const r = { source_id:s.id, status:'ok', attempted:0,succeeded:0,failed:0,raw_count:0,candidate_count:0,errors:[] };
      if(s.enabled === false) { r.status='disabled'; telemetry.push(safeTelemetry(r)); continue; }
      if(s.configured === false) { r.status='not-configured'; telemetry.push(safeTelemetry(r)); continue; }
      const additions = []; let recordStatuses=[];let requestInFlight=false;let outstanding=null; const requested=new Set(); let stopped=false; let nextCursor = clone(cursors[s.id]);
      const executeRequest = async descriptor => {
        if(stopped) fail('REQUEST_LIMIT');
        const requestKey=JSON.stringify(descriptor);
        if(requested.has(requestKey)) { const e=new PipelineError('RETRY_FORBIDDEN'); r.errors.push(e); throw e; }
        requested.add(requestKey);
        // Berriz 預算未明訂即 fail closed；測試數值不是正式限額。
        if(s.id.startsWith('berriz-')) {
          try { if(platformStopped) fail('PLATFORM_STOPPED'); budget.reserveMany([s.id,'berriz-platform'],clock());ledger.platformPending={source_id:s.id,at:ledger.lastRequestAt}; }
          catch(e) { stopped=true; r.errors.push(e); throw e; }
          await persistLedger();
        }
        r.attempted++;
        let receivedHttpStatus=false;
        try {
          const response = await transport(s.id,descriptor);
          const status=response?.status;
          // 沒有確定的最終 HTTP 回應時，不可結算或清除平台 pending。
          if(!Number.isInteger(status)||status<200||status>599) fail('TRANSPORT_ERROR');
          receivedHttpStatus=true;
          if(status === 403) fail('HTTP_403');
          if(status === 429) fail('HTTP_429');
          if(status >= 300) fail('HTTP_ERROR');
          if(!response.body || response.body.error || !Array.isArray(response.body.events) || !response.body.events.every(validEvent)||!validRecordStatuses(response.body.recordStatuses??[])) fail('SCHEMA_INVALID');
          assertSafe(response.body,secrets);
          if(s.id.startsWith('berriz-')) {delete ledger.platformPending;await persistLedger();}
          r.succeeded++; r.raw_count += response.body.events.length;
          return clone(response.body);
        } catch(e) {
          if(e?.code==='LEDGER_WRITE_FAILED') throw e;
          if(receivedHttpStatus&&(e?.code==='HTTP_403'||e?.code==='HTTP_429')) {
            stopped=true;
            if(s.id.startsWith('berriz-')) {
              platformStopped=true;ledger.platformHalt={code:e.code,at:ledger.lastRequestAt};
              delete ledger.platformPending;await persistLedger();
            }
          }
          if(s.id.startsWith('berriz-')&&!platformStopped) {
            const unknown=!receivedHttpStatus||e?.code==='TIMEOUT'||e?.code==='TRANSPORT_ERROR';
            if(unknown) {
              platformStopped=true;
              stopped=true;
            } else {
              delete ledger.platformPending;
              await persistLedger();
            }
          }
          r.failed++; r.errors.push(e); throw e;
        }
      };
      // 避免adapter內並行reserve/write導致舊ledger覆蓋新值；原型不排隊重試。
      const request=async descriptor=>{
        if(requestInFlight) { const e=new PipelineError('CONCURRENT_REQUEST');r.errors.push(e);throw e; }
        requestInFlight=true;try{outstanding=executeRequest(descriptor);return await outstanding;}finally{requestInFlight=false;}
      };
      try {
        const result = await s.read({ request, cursor:clone(cursors[s.id]) });
        if(!result || !Array.isArray(result.events) || !result.events.every(validEvent)) fail('SOURCE_INVALID');
        assertSafe(result,secrets);
        const marks=result.recordStatuses??[];
        if(!validRecordStatuses(marks)) fail('SOURCE_INVALID');
        recordStatuses=marks;
        additions.push(...result.events); nextCursor = result.cursor ?? nextCursor;
      } catch(e) { if(e?.code==='LEDGER_WRITE_FAILED') throw e; if(!r.errors.includes(e)) r.errors.push(e); }
      if(requestInFlight) {await outstanding.catch(()=>{});r.errors.push(new PipelineError('SOURCE_INVALID'));}
      if(ledgerFatal) fail('LEDGER_WRITE_FAILED');
      const limited = r.errors.some(e=>e?.code==='REQUEST_LIMIT');
      // adapter 捕捉部分失敗仍可交回有效候選；游標只在全部成功時前進。
      if(r.errors.length) r.status = r.succeeded ? 'degraded' : limited && !r.attempted ? 'skipped-limit' : 'failed';
      else r.status = additions.length ? 'ok' : 'no-new';
      if(r.attempted===0 && r.errors.length===0) fail('SOURCE_INVALID');
      r.candidate_count=additions.length;
      if(!Object.hasOwn(cache,s.id)) cache[s.id] = Object.create(null);
      for(const e of additions) {
        const old=Object.hasOwn(cache[s.id],e.id)?cache[s.id][e.id].event:undefined;
        if(old && (old.star!==e.star || old.date!==e.date || ['time','location','platform'].some(k=>old[k]!==e[k]))) fail('IDENTITY_CONFLICT');
        const entry=Object.hasOwn(cache[s.id],e.id)?cache[s.id][e.id]:null;
        const status=entry?.lifecycle??'observed';
        const history=clone(entry?.history??(entry?[{event:entry.event,status,observed_at:entry.observed_at}]:[]));
        if(!entry||JSON.stringify(entry.event)!==JSON.stringify(e)) history.push({event:clone(e),status,observed_at:now});
        Object.defineProperty(cache[s.id],e.id,{value:{event:clone(e),source_id:s.id,observed_at:now,lifecycle:status,history},enumerable:true,writable:true,configurable:true});
      }
      // 撤回／取消只記sidecar，不刪歷史、不決定公開展示或TTL。
      for(const mark of recordStatuses) {
        if(!Object.hasOwn(cache[s.id],mark.id)) fail('SOURCE_INVALID');
        const entry=cache[s.id][mark.id];
        entry.lifecycle??='observed';entry.history??=[{event:clone(entry.event),status:entry.lifecycle,observed_at:entry.observed_at}];
        if(entry.lifecycle!==mark.status) {
          entry.lifecycle=mark.status;
          entry.history.push({event:clone(entry.event),status:mark.status,observed_at:now});
        }
      }
      if(!r.errors.length && nextCursor!==undefined) cursors[s.id]=clone(nextCursor);
      telemetry.push(safeTelemetry(r));
    }
    const candidates = Object.values(cache).flatMap(x=>Object.values(x));
    const merged=mergeEvents(curated,candidates);
    const slotDigests={...(previous?.slotDigests??{}),...(previous?.slot?{[previous.slot]:previous.curatedDigest}:{}),[slot]:curatedDigest};
    const snapshot={ schema_version:1,slot,curatedDigest,slotDigests,completedSlots:[...(previous?.completedSlots??[]),slot],observed_at:now,
      ui:{ updatedAt:now,source:'CHASING isolated DATA-02 offline prototype',stars:[...new Set(merged.events.map(e=>e.star))],events:merged.events },
      cursors,cache,provenance:merged.provenance,telemetry };
    await store.prepare(snapshot); await store.finish(publisher);
    return { snapshot };
  });
}
