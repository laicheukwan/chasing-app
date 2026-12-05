// 只載入經明確指定的離線 fixture；CLI 致命錯誤不回傳0、不輸出任意例外內容。
import { collect, Store, PipelineError } from './pipeline.mjs';
import { pathToFileURL } from 'node:url';
import path from 'node:path';
export async function main(args) {
  if(args.length!==2 || args[0]!=='--offline-fixture' || !path.isAbsolute(args[1])) throw new PipelineError('OFFLINE_ONLY');
  const { options }=await import(pathToFileURL(args[1]).href);
  await collect({ ...options,store:new Store(options.storePath) });
}
const codes=new Set(['OFFLINE_ONLY','CURATED_INVALID','CURATED_DUPLICATE_ID','CURATED_UNREADABLE','CURATED_CHANGED','STORE_BUSY','STORE_CORRUPT','INPUT_INVALID','SOURCE_INVALID','IDENTITY_CONFLICT','CLOCK_INVALID','CLOCK_ROLLBACK','LEDGER_INVALID','LEDGER_WRITE_FAILED','SLOT_CURATED_CHANGED','SLOT_REPLAY_REQUIRES_REVIEW']);
main(process.argv.slice(2)).catch(e=>{ console.error(JSON.stringify({ error:e instanceof PipelineError && codes.has(e.code) ? e.code : 'FATAL' })); process.exitCode=1; });
