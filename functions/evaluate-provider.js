const {provider,recommend}=require('./scoring');
const {expand}=require('./evaluate');
const scenarios=require('./scenarios.json');
async function main(){
 const key=process.env.RUNNER_SCORING_KEY;if(!key)throw Error('Set RUNNER_SCORING_KEY locally for a live synthetic evaluation.');
 const rows=[];
 for(const scenario of scenarios){const [id,,,fault]=scenario;
 const r=await recommend(expand(scenario),input=>{
 if(fault==='timeout')throw Error('Injected timeout');
 if(fault==='invalid-output')return {selectedDriverId:'unknown'};
 return provider(key,input);});rows.push({id,...r});
 }
 const summary={};for(const method of ['selected','nearest']){
 const assignments=rows.flatMap(r=>r.candidates.filter(d=>d.id===r[method]));const n=assignments.length;
 summary[method]={assigned:n,infeasible:rows.length-n,late:assignments.filter(d=>d.eta>30).length,lateRate:n?assignments.filter(d=>d.eta>30).length/n:null,meanKm:n?assignments.reduce((s,d)=>s+d.km,0)/n:null};}
 console.log(JSON.stringify({date:new Date().toISOString(),model:process.env.RUNNER_MODEL||'gemini-2.5-flash',dataset:'scenarios.json v1',rows,summary},null,2));
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
