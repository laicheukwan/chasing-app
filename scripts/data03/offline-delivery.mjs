// 將離線 generation 映射到本機 Git 夾具。正式輸出與私有儲存仍待審。
import { createHash } from 'node:crypto';
import { assertSafe, PipelineError } from '../data02/pipeline.mjs';
import { LocalGitPublisher } from './git-publisher.mjs';

// 對本機已確認快照重新產生完全相同的公開 bundle 與 generation 摘要。
function encodeSnapshot(snapshot,secrets) {
  const generationDigest=createHash('sha256').update(JSON.stringify(snapshot)).digest('hex');
  const artifacts={
    'data/events.json':snapshot.ui,
    'data/state.json':{cursors:snapshot.cursors,slot:snapshot.slot,generationDigest},
    'data/provenance.json':{provenance:snapshot.provenance,telemetry:snapshot.telemetry},
  };
  assertSafe(artifacts,secrets);
  const bundle=Object.fromEntries(Object.entries(artifacts).map(([file,value])=>[file,JSON.stringify(value)+'\n']));
  return {generationDigest,bundle};
}

export function fixtureDelivery(publisher, {writer,lease,parent,secrets=[]}) {
  if(!(publisher instanceof LocalGitPublisher)) throw new PipelineError('OFFLINE_ONLY');
  return Object.assign(async (generationDigest, snapshot, previous)=>{
    const {generationDigest:actual,bundle}=encodeSnapshot(snapshot,secrets);
    if(actual!==generationDigest) throw new PipelineError('GENERATION_DIGEST_MISMATCH');
    // 首次發布使用核准的初始父 SHA。後續及重啟從 CURRENT 對帳原始回執。
    // 不採用未核實的遠端 tip；發布鎖內再次驗證父 SHA 和當前回執。
    let expectedParent=parent;
    if(previous) {
      const prior=encodeSnapshot(previous,secrets);
      const receipt=publisher.reconcile({slot:previous.slot,bundle:prior.bundle});
      if(receipt.status!=='confirmed') throw new PipelineError('PARENT_RECEIPT_UNCONFIRMED');
      expectedParent=receipt.commit;
    }
    return publisher.publish({writer,lease,parent:expectedParent,slot:snapshot.slot,bundle,requireTip:true});
  },{offline:true});
}
