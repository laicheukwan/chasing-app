// D03-01 只接受合成封套。來源缺 fixture 時保持 disabled，沒有 HTTP transport。
import { PipelineError, assertSafe, validEvent } from '../data02/pipeline.mjs';

const formats = {
  x: ['timeline', 'posts'],
  'ive-site': ['page', 'items'],
  starship: ['data', 'notices'],
  youtube: ['playlist', 'items'],
  instagram: ['feed', 'items'],
  'berriz-notices': ['notices', 'items'],
  'berriz-calendar': ['calendar', 'events'],
};
export const sourceIds = Object.freeze(Object.keys(formats));
const fail = code => { throw new PipelineError(code); };

function normalize(body, source, secrets) {
  if (!body || typeof body !== 'object' || body.error || (body.errors && !Array.isArray(body.errors)) || body.errors?.length) {
    fail('SCHEMA_INVALID');
  }
  const [envelope, items]=formats[source];
  const rows=body[envelope]?.[items];
  if (!Array.isArray(rows)) fail('SCHEMA_INVALID');
  const events=rows.map(row=>{
    if (!row || typeof row !== 'object') fail('SCHEMA_INVALID');
    const {id,star,date,title}=row;
    const event={id,star,date,title};
    for (const field of ['address','category','city','desc','location','platform','scope','ticket_url','time','vote_url']) {
      const value=row[field];
      if(value!==undefined) {
        if(typeof value!=='string') fail('SCHEMA_INVALID');
        if((field==='ticket_url'||field==='vote_url')&&value) {
          let url;
          try { url=new URL(value); } catch { fail('SCHEMA_INVALID'); }
          if(url.protocol!=='https:' || url.username || url.password || url.search || url.hash) {
            fail('SCHEMA_INVALID');
          }
        }
        event[field]=value;
      }
    }
    const stringList=value=>Array.isArray(value)&&value.every(item=>typeof item==='string');
    for(const field of ['tags','route']) {
      if(row[field]===undefined) continue;
      if(!stringList(row[field])) fail('SCHEMA_INVALID');
      event[field]=[...row[field]];
    }
    if(row.guide!==undefined) {
      if(!row.guide||typeof row.guide!=='object'||Array.isArray(row.guide)) fail('SCHEMA_INVALID');
      event.guide={};
      for(const field of ['checklist','security']) {
        if(row.guide[field]===undefined) continue;
        if(!stringList(row.guide[field])) fail('SCHEMA_INVALID');
        event.guide[field]=[...row.guide[field]];
      }
    }
    if(!validEvent(event)) fail('SCHEMA_INVALID');
    return event;
  });
  const cursor=body.nextCursor;
  if(cursor!==undefined&&(typeof cursor!=='string'||!cursor.length)) fail('SCHEMA_INVALID');
  // 只接受來源明示、可核實的狀態；不可由空結果推測取消或撤回。
  const marks=body.recordStatuses;
  if(marks!==undefined && (!Array.isArray(marks) || marks.some(m=>!m || typeof m.id!=='string' || !m.id.trim() || !['active','withdrawn','cancelled'].includes(m.status)) || new Set(marks.map(m=>m.id)).size!==marks.length)) fail('SCHEMA_INVALID');
  const result={events,...(cursor===undefined?{}:{cursor}),...(marks===undefined?{}:{recordStatuses:marks.map(({id,status})=>({id,status}))})};
  // 僅對外回傳白名單欄位，拒絕已知秘密進入事件或游標。
  assertSafe(result,secrets);
  return result;
}

// fixture 以來源分組，每個 part 都是獨立的合成結果。沒有 fixture 即不啟用。
export function fixtureAdapters(fixtures, {secrets=[]}={}) {
  if(!fixtures||typeof fixtures!=='object'||Array.isArray(fixtures)||
     Object.keys(fixtures).some(id=>!Object.hasOwn(formats,id))) fail('SOURCE_INVALID');
  const enabled=new Map();
  for(const id of sourceIds) {
    if(!Object.hasOwn(fixtures,id)) continue;
    const input=fixtures[id];
    if(input?.synthetic!==true || !Array.isArray(input.parts) || !input.parts.length ||
       input.parts.some(part=>!part||typeof part!=='object')) fail('SOURCE_INVALID');
    enabled.set(id,structuredClone(input.parts));
  }
  const transport=Object.assign(async(id,{part})=>{
    const response=enabled.get(id)?.[part];
    if(!response) fail('SOURCE_INVALID');
    // HTTP 及傳輸錯誤仍由 DATA-02 管線記錄。invalid schema 以標準無效封套回傳。
    if(response.failure) fail(response.failure==='TIMEOUT'?'TIMEOUT':'TRANSPORT_ERROR');
    if(response.status<200||response.status>=300) return {status:response.status};
    try {return {status:response.status,body:normalize(response.body,id,secrets)};}
    catch {return {status:response.status,body:{error:true}};}
  },{offline:true});

  const sources=sourceIds.map(id=>({
    id, enabled:enabled.has(id),
    async read({request}) {
      if(!enabled.has(id)) fail('SOURCE_INVALID');
      const events=[];
      const statuses=new Map();
      let cursor;
      for(let part=0;part<enabled.get(id).length;part++) {
        let result;
        try {
          result=await request({part});
        } catch(error) {
          if(error?.code==='LEDGER_WRITE_FAILED') throw error;
          if(['HTTP_403','HTTP_429','TIMEOUT','TRANSPORT_ERROR','PLATFORM_STOPPED','REQUEST_LIMIT'].includes(error?.code)) break;
          // 封套失敗已交由管線計入 degraded。其他已驗證部分可保留。
          continue;
        }
        events.push(...result.events);
        if(result.cursor!==undefined) cursor=result.cursor;
        // 同一狀態重複可合併；不同狀態缺乏排序依據，停止該來源，不推進游標。
        for(const mark of result.recordStatuses??[]) {
          if(statuses.has(mark.id) && statuses.get(mark.id)!==mark.status) fail('SOURCE_INVALID');
          statuses.set(mark.id,mark.status);
        }
      }
      const recordStatuses=Array.from(statuses,([id,status])=>({id,status}));
      return {events,...(cursor===undefined?{}:{cursor}),...(recordStatuses.length?{recordStatuses}:{})};
    }
  }));
  return {transport,sources};
}
