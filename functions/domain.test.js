const {test}=require('node:test'),assert=require('node:assert/strict'),{expand}=require('./evaluate'),{rank,eligible}=require('./domain');
for(const c of require('./scenarios.json'))test('Scenario '+c[0]+' / '+c[3],()=>{const rows=expand(c),r=rank(rows);assert.equal(r.nearest,c[4]);assert.equal(r.selected===null,c[4]===null);if(r.selected)assert.ok(eligible(rows.find(d=>d.id===r.selected)));});
test('Capacity and time boundaries',()=>{const d={online:true,km:25,eta:45,load:1,age:59};assert.equal(eligible(d),true);for(const changes of [{age:60},{km:25.01},{load:2},{eta:46},{online:false}])assert.equal(eligible({...d,...changes}),false);});
const {recommend}=require('./scoring');
const nearAndFar=expand(require('./scenarios.json')[2]);
test('Validated ranked service output selects the known alias',async()=>{
 const result=await recommend(nearAndFar,async()=>({schemaVersion:1,rankedCandidates:[{driverId:'D1',rank:1,reasonCodes:['FEASIBLE_ETA']},{driverId:'D0',rank:2,reasonCodes:['SHORT_PICKUP']}],selectedDriverId:'D1',confidenceBand:'medium'}));
 assert.equal(result.selected,'B');assert.equal(result.nearest,'A');assert.equal(result.source,'external scoring service');
});
for(const fault of ['unknown ID','timeout','429'])test('Recovery: '+fault,async()=>{
 const r=await recommend(nearAndFar,async()=>{if(fault==='unknown ID')return {selectedDriverId:'unknown'};throw Error(fault);});assert.equal(r.selected,'B');assert.match(r.source,/fallback/);
});
test('No feasible driver abstains before calling the provider',async()=>{let invoked=false;const r=await recommend([],async()=>{invoked=true});assert.equal(r.selected,null);assert.equal(invoked,false);});
