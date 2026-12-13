'use strict';
const {rank}=require('./domain');
const reasons=['BALANCED_LOAD','FEASIBLE_ETA','SHORT_PICKUP'];
function validate(reply,aliases){
 if(reply?.schemaVersion!==1||!['medium','high'].includes(reply.confidenceBand)||!Array.isArray(reply.rankedCandidates)||reply.rankedCandidates.length!==aliases.length)throw Error('Incomplete or uncertain ranking');
 const seen=new Set();
 for(const [i,row] of reply.rankedCandidates.entries()){
 if(!aliases.includes(row.driverId)||seen.has(row.driverId)||row.rank!==i+1||!Array.isArray(row.reasonCodes)||row.reasonCodes.length<1||row.reasonCodes.some(code=>!reasons.includes(code)))throw Error('Invalid rank or reason');
 seen.add(row.driverId);
 }
 if(reply.selectedDriverId!==reply.rankedCandidates[0].driverId)throw Error('Inconsistent selection');
 return reply.rankedCandidates;
}
async function provider(key,input){
 const model=process.env.RUNNER_MODEL||'gemini-2.5-flash';
 const format={schemaVersion:1,rankedCandidates:[{driverId:'D0',rank:1,reasonCodes:['FEASIBLE_ETA']}],selectedDriverId:'D0',confidenceBand:'medium'};
 const response=await fetch('https://generativelanguage.googleapis.com/v1beta/models/'+encodeURIComponent(model)+':generateContent',{method:'POST',signal:AbortSignal.timeout(8000),headers:{'content-type':'application/json','x-goog-api-key':key},body:JSON.stringify({contents:[{parts:[{text:'Rank every driver by pickup ETA, load and distance. Minimize lateness beyond 30 min. Output JSON matching '+JSON.stringify(format)+'. Reason codes: '+reasons.join(', ')+'. Confidence low, medium or high. Use only these candidates: '+JSON.stringify(input)}]}],generationConfig:{responseMimeType:'application/json',temperature:0}})});
 if(!response.ok)throw Error('Service unavailable');
 const body=await response.json();return JSON.parse(body.candidates[0].content.parts[0].text);
}
async function recommend(candidates,invoke){
 const base=rank(candidates);
 if(!base.selected||!invoke)return base;
 const rows=base.candidates.map((d,i)=>({driverId:'D'+i,distanceKm:d.km,activeLoad:d.load,capacity:2,etaMinutes:d.eta}));
 try{const reply=await invoke({schemaVersion:1,maxEtaMinutes:45,candidates:rows});const ranked=validate(reply,rows.map(r=>r.driverId));
 const ordered=ranked.map(r=>({...base.candidates[Number(r.driverId.slice(1))],reasons:r.reasonCodes}));
 return {...base,candidates:ordered,selected:ordered[0].id,reason:ordered[0].reasons.join(', '),source:'external scoring service'};
 }catch{return {...base,source:'weighted rule (service fallback)'};}
}
module.exports={recommend,provider,validate};
