// DATA-02 純離線監測模型；不發 HTTP/Email，不配置 Healthchecks。
import { PipelineError } from './pipeline.mjs';
const HOUR=3600000;
export function auditWindow({start,end,now,runs,graceMinutes=60}) {
  const [a,b,n]=[start,end,now].map(Date.parse);
  if(![a,b,n].every(Number.isFinite) || b<=a || (b-a)%HOUR || graceMinutes<0) throw new PipelineError('WINDOW_INVALID');
  const eligible=[];
  for(let slot=a;slot<b;slot+=HOUR) if(slot+graceMinutes*60000<=n) eligible.push(slot);
  // scheduled_for 必須由可信觀測指定，手動run及不同attempt不可填補多個slot。
  const outcomes=eligible.map(slot=>{
    const matching=runs.filter(r=>r.event==='schedule' && r.slotTrusted===true && Date.parse(r.scheduled_for)===slot &&
      Date.parse(r.completed_at)<=Math.min(n,slot+graceMinutes*60000) && Date.parse(r.completed_at)>=slot);
    return {scheduled_for:new Date(slot).toISOString(),status:matching.some(r=>r.conclusion==='success')?'success':matching.length?'failed':'missing-unattributed'};
  });
  return {eligible:outcomes.length,success:outcomes.filter(x=>x.status==='success').length,outcomes};
}
export function heartbeatDecision({lastSuccess,now,periodMinutes=60,graceMinutes=60}) {
  const n=Date.parse(now),s=lastSuccess===null?null:Date.parse(lastSuccess);
  if(!Number.isFinite(n)||s!==null&&!Number.isFinite(s)||periodMinutes<=0||graceMinutes<0) throw new PipelineError('CLOCK_INVALID');
  return s===null || n-s>(periodMinutes+graceMinutes)*60000 ? 'alert' : 'healthy';
}
// 告警失敗只回報delivery狀態，永不呼叫collect或transport。
export async function deliverAlert(send,signal) {
  if(send?.offline!==true) throw new PipelineError('OFFLINE_ONLY');
  try { await send(signal); return 'delivered'; } catch { return 'delivery-failed'; }
}
