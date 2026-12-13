const {rank}=require('./domain');
const cases=require('./scenarios.json');
function expand([id,a,b,mode]){
 return [a,b].flatMap((v,i)=>v?[{id:i?'B':'A',km:v[0],load:v[1],eta:v[2],online:mode!=='offline',age:mode==='staleA'&&!i?60:10}]:[]);
}
function evaluate(){
 const rows=cases.map(c=>({id:c[0],mode:c[3],...rank(expand(c))}));
 const summary={};
 for(const method of ['nearest','selected']){
 const chosen=rows.flatMap(row=>row.candidates.filter(d=>d.id===row[method]));
 summary[method]={assigned:chosen.length,abstentions:rows.length-chosen.length,late:chosen.filter(d=>d.eta>30).length,lateRate:chosen.filter(d=>d.eta>30).length/chosen.length,meanKm:chosen.reduce((sum,d)=>sum+d.km,0)/chosen.length};}
 return {scope:'Synthetic nearest-driver and weighted-rule replay; no live provider calls.',rows,summary};
}
module.exports={expand,evaluate};if(require.main===module)console.log(JSON.stringify(evaluate(),null,2));
