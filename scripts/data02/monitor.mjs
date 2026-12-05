// DATA-02-R01 純離線監測模型；不發 HTTP/Email，不配置 Healthchecks。
import { PipelineError } from './pipeline.mjs';
const HOUR=3600000;
const invalid=code=>{throw new PipelineError(code);};
// 所有時間須明訂時區；不把NaN/Infinity/空值或不合法日期當健康狀態。
function timestamp(value) {
  if(typeof value!=='string'||!/^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2})$/.test(value)) invalid('CLOCK_INVALID');
  const n=Date.parse(value);const day=value.slice(0,10);const d=new Date(day+'T00:00:00Z');
  if(!Number.isFinite(n)||!Number.isFinite(+d)||d.toISOString().slice(0,10)!==day) invalid('CLOCK_INVALID');
  return n;
}
function minutes(value,positive=false) {
  if(typeof value!=='number'||!Number.isFinite(value)||value<0||(positive&&value===0)||!Number.isFinite(value*60000)) invalid('WINDOW_INVALID');
  return value*60000;
}
function clock(now,previousNow) {
  const n=timestamp(now);
  if(previousNow!==undefined&&n<timestamp(previousNow)) invalid('CLOCK_ROLLBACK');
  return n;
}
export function auditWindow({start,end,now,runs,graceMinutes=60,previousNow}) {
  const a=timestamp(start),b=timestamp(end),n=clock(now,previousNow),grace=minutes(graceMinutes);
  // end可為尚未結束的14日觀察窗；start不可在未來，最多336h避免不受控迴圈。
  if(b<=a||(b-a)%HOUR||b-a>336*HOUR||a>n||!Array.isArray(runs)) invalid('WINDOW_INVALID');
  const validated=runs.map(r=>{
    if(!r||typeof r!=='object') invalid('WINDOW_INVALID');
    const completed=timestamp(r.completed_at);
    const scheduled=r.scheduled_for===undefined?null:timestamp(r.scheduled_for);
    if(completed>n||scheduled!==null&&(scheduled>n||completed<scheduled)) invalid('CLOCK_INVALID');
    if(r.event==='schedule'&&scheduled===null) invalid('CLOCK_INVALID');
    return {...r,completed,scheduled};
  });
  const outcomes=[];
  for(let slot=a;slot<b;slot+=HOUR) {
    if(!Number.isFinite(slot+grace)) invalid('WINDOW_INVALID');
    if(slot+grace>n) continue;
    // 到grace的精確邊界納入；手動及不可信slot不填補排程缺席。
    const matching=validated.filter(r=>r.event==='schedule'&&r.slotTrusted===true&&r.scheduled===slot&&r.completed<=slot+grace);
    outcomes.push({scheduled_for:new Date(slot).toISOString(),status:matching.some(r=>r.conclusion==='success')?'success':matching.length?'failed':'missing-unattributed'});
  }
  return {eligible:outcomes.length,success:outcomes.filter(x=>x.status==='success').length,outcomes};
}
export function heartbeatDecision({lastSuccess,now,periodMinutes=60,graceMinutes=60,previousNow}) {
  const n=clock(now,previousNow),period=minutes(periodMinutes,true),grace=minutes(graceMinutes);
  if(!Number.isFinite(period+grace)) invalid('WINDOW_INVALID');
  const s=lastSuccess===null?null:timestamp(lastSuccess);
  if(s!==null&&s>n) invalid('CLOCK_INVALID');
  // 邊界一律以 deadline 到達即alert，與auditWindow同一閉合邊界。
  return s===null||n-s>=period+grace?'alert':'healthy';
}
// 告警失敗只回報delivery狀態，永不呼叫collect或transport。
export async function deliverAlert(send,signal) {
  if(send?.offline!==true) throw new PipelineError('OFFLINE_ONLY');
  try { await send(signal); return 'delivered'; } catch { return 'delivery-failed'; }
}
