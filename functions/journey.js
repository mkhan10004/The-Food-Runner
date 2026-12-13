'use strict';
const assert=require('node:assert/strict');
const direct=process.argv.includes('--handlers');
const {execFileSync}=require('node:child_process');
const project=require('./project-id');
const root='http://127.0.0.1:5001/'+project+'/us-central1/';
async function sign(id){
 const r=await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email:id+'@example.test',password:'RunnerDemo2026!',returnSecureToken:true})});
 const b=await r.json();assert.ok(b.idToken,JSON.stringify(b));return b.idToken;
}
async function fn(token,name,data){
 if(direct){
 if(!process.env.FIREBASE_AUTH_EMULATOR_HOST||!process.env.FIRESTORE_EMULATOR_HOST)throw Error('Start the emulators before using --handlers.');
 const backend=require('./index'),admin=require('firebase-admin');
 const claims=await admin.auth().verifyIdToken(token);
 return backend[name].run({auth:{uid:claims.uid,token:claims},data});
 }
 const r=await fetch(root+name,{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify({data})});const b=await r.json();if(!r.ok||b.error)throw Error(name+': '+JSON.stringify(b));return b.result;}
async function main(){
 execFileSync(process.execPath,[require.resolve('./seed')],{stdio:'inherit'});
 const [c,k,a,b,stranger]=await Promise.all(['customer','kitchen','driver-a','driver-b','customer2'].map(sign));
 const payload={key:require('node:crypto').randomUUID(),shop:'garden',note:'Demo pickup',items:[{id:'bowl',qty:2,version:1}]};
 const o=await fn(c,'createOrder',payload);const id=o.id;
 assert.equal((await fn(c,'createOrder',payload)).id,id);
 await assert.rejects(()=>fn(c,'createOrder',{...payload,key:'invalid',items:[{id:'bowl',qty:21,version:1}]}));
 await assert.rejects(()=>fn(stranger,'changeOrder',{id,next:'accepted',expected:1}));
 for(const [i,next] of ['accepted','preparing','ready'].entries())await fn(k,'changeOrder',{id,next,expected:i+1});
 const availableUrl='http://127.0.0.1:8080/v1/projects/'+project+'/databases/(default)/documents/availableOrders/'+id;
 const readAvailable=token=>fetch(availableUrl,{headers:{Authorization:'Bearer '+token}});
 assert.equal((await readAvailable(a)).status,200);
 assert.equal((await readAvailable(stranger)).status,403);
 await Promise.all([a,b].map(t=>fn(t,'driverPresence',{online:true})));
 assert.ok((await fn(a,'offers',{})).offers.some(o=>o.id===id));
 assert.ok((await fn(k,'suggest',{id})).selected);
 const results=await Promise.allSettled([a,b].map(t=>fn(t,'changeOrder',{id,next:'assigned'})));assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
 const winner=results[0].status==='fulfilled'?a:b;
 assert.equal((await readAvailable(winner)).status,404);
 await fn(winner,'changeOrder',{id,next:'picked_up',expected:5});
 await fn(winner,'progress',{id,point:1});
 await fn(winner,'changeOrder',{id,next:'delivered',expected:6});
 await fn(c,'review',{id,rating:5,comment:'Hot on arrival'});await fn(c,'review',{id,rating:4,comment:'Edited'});
 await assert.rejects(()=>fn(stranger,'review',{id,rating:5,comment:'Wrong owner'}));
 const url='http://127.0.0.1:8080/v1/projects/'+project+'/databases/(default)/documents/orders/'+id;
 const get=(t,path)=>fetch(url+path,{headers:{Authorization:'Bearer '+t}});
 assert.equal((await get(c,'')).status,200);assert.equal((await get(stranger,'')).status,403);assert.equal((await get(stranger,'/reviews/customer')).status,403);
 console.log('PASS: duplicate retry, cart limit, kitchen permissions/transitions, offers, ranking, competing claim, tracking, delivery, editable review, cross-account reads.');
}
main().catch(e=>{console.error(e);process.exitCode=1;});
