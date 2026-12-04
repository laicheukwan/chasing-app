// 測試子程序防護：攔截內建 HTTP/TCP/UDP/TLS/DNS 及 fetch；不是 OS sandbox。
const { syncBuiltinESMExports }=require('node:module');
const deny=()=>{throw new Error('NETWORK_FORBIDDEN');};
for(const [name,keys] of Object.entries({http:['request','get'],https:['request','get'],net:['connect','createConnection'],tls:['connect'],dgram:['createSocket'],dns:['lookup','resolve','resolve4','resolve6']})) {
 const mod=require('node:'+name);for(const k of keys)mod[k]=deny;
}
globalThis.fetch=deny;syncBuiltinESMExports();
