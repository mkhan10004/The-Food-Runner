const {recommend,provider}=require('./scoring');
'use strict';
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {onDocumentCreated,onDocumentWritten}=require('firebase-functions/v2/firestore');
const {defineSecret}=require('firebase-functions/params');
const admin=require('firebase-admin');
const crypto=require('node:crypto');
const {eligible,rank,transitions}=require('./domain');
admin.initializeApp();
const db=admin.firestore();
const fail=(code,message)=>{throw new HttpsError(code,message)};
const check=(condition,message,code='failed-precondition')=>{if(!condition)fail(code,message)};
const hash=s=>crypto.createHash('sha256').update(s).digest('hex').slice(0,40);
const safeId=s=>{check(typeof s==='string'&&/^[a-zA-Z0-9_-]{1,100}$/.test(s),'Invalid identifier.','invalid-argument');return s;};
const orderRef=id=>db.collection('orders').doc(safeId(id));
const driverRef=uid=>db.collection('drivers').doc(uid);
const who=req=>{
 check(req.auth,'Sign in first.','unauthenticated');
 return {uid:req.auth.uid,role:req.auth.token.role||'customer',shop:req.auth.token.shop||''};
};
const call=fn=>onCall(async req=>fn(who(req),req.data||{}));
const only=(user,role)=>check(user.role===role,'This action is unavailable for your account.','permission-denied');
const event=(tx,ref,stage,user,version)=>tx.set(ref.collection('events').doc(String(version)),{stage,role:user.role,at:Date.now(),version});
exports.createOrder=call(async(user,data)=>{
 only(user,'customer');const {shop,items,note='',key}=data;safeId(key);safeId(shop);
 check(typeof note==='string'&&note.length<=200&&Array.isArray(items)&&items.length>=1&&items.length<=10,'Check cart and note.','invalid-argument');
 const seen=new Set();for(const line of items){safeId(line.id);check(!seen.has(line.id)&&Number.isInteger(line.qty)&&line.qty>=1&&line.qty<=20,'Invalid quantity or repeated item.');seen.add(line.id);}
 const ref=orderRef(hash(user.uid+':'+key));const shopRef=db.collection('restaurants').doc(shop);
 const digest=hash(JSON.stringify([shop,note,items.map(v=>[v.id,v.qty,v.version]).sort()]));
 return db.runTransaction(async tx=>{
 const prior=await tx.get(ref);if(prior.exists){check(prior.data().digest===digest,'This checkout already exists with different items. Start a new cart.');return {id:ref.id};}
 const store=(await tx.get(shopRef)).data();check(store?.open,'Restaurant is closed.');
 const lines=[];let total=0;for(const i of items){const menu=(await tx.get(shopRef.collection('menu').doc(i.id))).data();check(menu?.available&&menu.version===i.version,'Menu changed. Return to the menu to refresh your cart.');lines.push({id:i.id,title:menu.title,qty:i.qty,cents:menu.cents});total+=i.qty*menu.cents;}
 tx.create(ref,{customer:user.uid,shop,restaurant:store.name,driver:null,stage:'placed',version:1,created:Date.now(),items:lines,total,note,digest});event(tx,ref,'placed',user,1);return {id:ref.id};
 });
});
exports.driverPresence=call(async(u,{online})=>{
 only(u,'driver');check(typeof online==='boolean','Invalid availability.');await driverRef(u.uid).set({online,seen:Date.now()},{merge:true});return {};
});
function candidate(uid,d){return {id:uid,online:d?.online===true,load:d?.load,age:Math.floor((Date.now()-(d?.seen||0))/1000),km:d?.km,eta:d?.eta};}
exports.offers=call(async(u)=>{
 only(u,'driver');const d=(await driverRef(u.uid).get()).data();if(!eligible(candidate(u.uid,d)))return {offers:[]};
 const snap=await db.collection('orders').where('stage','==','ready').limit(60).get();
 const open=await Promise.all(snap.docs.map(async o=>(await o.ref.collection('declines').doc(u.uid).get()).exists?null:{id:o.id,restaurant:o.data().restaurant,km:d.km,eta:d.eta}));
 return {offers:open.filter(Boolean).slice(0,5)};
});
exports.changeOrder=call(async(u,{id,next,expected})=>{
 const ref=orderRef(id);
 return db.runTransaction(async tx=>{
 const o=(await tx.get(ref)).data();check(o,'Order unavailable.','not-found');
 if(next==='decline'||next==='assigned'){
 only(u,'driver');if(next==='assigned'&&o.driver===u.uid&&o.stage==='assigned')return {};
 check(o.stage==='ready'&&!o.driver,'Another driver claimed this order or it is no longer ready.');
 const dr=driverRef(u.uid);const d=(await tx.get(dr)).data();check(eligible(candidate(u.uid,d)),'Go online with available capacity.');
 const declined=ref.collection('declines').doc(u.uid);check(!(await tx.get(declined)).exists,'You already declined this job.');
 if(next==='decline'){tx.set(declined,{at:Date.now()});return {};}
 tx.update(dr,{load:d.load+1});tx.update(ref,{driver:u.uid,stage:next,version:o.version+1});tx.delete(db.collection('availableOrders').doc(id));event(tx,ref,next,u,o.version+1);return {};
 }
 const permitted=u.role==='restaurant'&&u.shop===o.shop||u.role==='driver'&&o.driver===u.uid;
 check(permitted,'Order unavailable.','permission-denied');
 if(o.stage===next&&o.version===expected+1)return {};
 check(o.version===expected&&transitions[o.stage]?.[next]===u.role,'Order changed. Refresh to see the current action.');
 if(next==='delivered'){const dr=driverRef(u.uid);const d=(await tx.get(dr)).data();tx.update(dr,{load:Math.max(0,d.load-1)});tx.delete(ref.collection('tracking').doc('current'));}
 tx.update(ref,{stage:next,version:o.version+1,...(next==='delivered'?{completed:Date.now()}:{})});if(next==='ready')tx.set(db.collection('availableOrders').doc(id),{restaurant:o.restaurant,shop:o.shop,stage:'ready',created:o.created});event(tx,ref,next,u,o.version+1);return {};
 });
});
exports.review=call(async(u,{id,rating,comment})=>{
 only(u,'customer');check(Number.isInteger(rating)&&rating>=1&&rating<=5&&typeof comment==='string'&&comment.length<=500,'Use 1–5 stars and at most 500 characters.');
 const ref=orderRef(id);return db.runTransaction(async tx=>{const o=(await tx.get(ref)).data();check(o?.customer===u.uid,'Order unavailable.','permission-denied');check(o.stage==='delivered'&&Date.now()<=o.completed+7*86400000,'Reviews require delivery within the last seven days.');tx.set(ref.collection('reviews').doc(u.uid),{rating,comment,at:Date.now()});return {};});
});
exports.progress=call(async(u,{id,point,stop=false})=>{
 only(u,'driver');check(stop||Number.isInteger(point)&&point>=0&&point<=4,'Invalid route point.');
 const ref=orderRef(id);const track=ref.collection('tracking').doc('current');
 return db.runTransaction(async tx=>{const o=(await tx.get(ref)).data();check(o?.driver===u.uid&&['assigned','picked_up'].includes(o.stage),'Active assignment required.','permission-denied');const prev=(await tx.get(track)).data();
 if(stop){tx.delete(track);return {};}check(!prev||Date.now()-prev.at>=10000,'Wait 10 seconds between route samples.');check(!prev||point>=prev.point,'Choose a later waypoint.');tx.set(track,{point,lat:33.750+point*.001,lng:-84.390+point*.001,at:Date.now()});return {};});
});
exports.token=call(async(u,{token,remove=false})=>{
 check(typeof token==='string'&&token.length>=12&&token.length<=4096,'Invalid device token.');const ref=db.doc('tokens/'+hash(token));await db.runTransaction(async tx=>{const old=await tx.get(ref);if(remove){if(old.data()?.uid===u.uid)tx.delete(ref);}else tx.set(ref,{uid:u.uid,role:u.role,shop:u.shop,token});});return {};
});
exports.notifyEvent=onDocumentCreated('orders/{id}/events/{event}',async e=>{
 if(process.env.FUNCTIONS_EMULATOR==='true')return;
 const o=(await orderRef(e.params.id).get()).data();if(!o)return;
 const tokens=new Set();
 for(const [field,value] of [['uid',o.customer],['shop',o.shop],['uid',o.driver]]){
 if(!value)continue;const list=await db.collection('tokens').where(field,'==',value).limit(100).get();list.forEach(d=>tokens.add(d.data().token));}
 if(tokens.size)await admin.messaging().sendEachForMulticast({tokens:[...tokens],notification:{title:'Food Runner',body:'An order has an update.'},data:{orderId:e.params.id}});
 if(e.data?.data()?.stage==='ready'){
 const drivers=await db.collection('drivers').where('online','==',true).limit(100).get();
 const driverTokens=new Set();
 for(const driver of drivers.docs){
 if(!eligible(candidate(driver.id,driver.data())))continue;
 const list=await db.collection('tokens').where('uid','==',driver.id).limit(100).get();
 list.forEach(token=>driverTokens.add(token.data().token));
 }
 if(driverTokens.size)await admin.messaging().sendEachForMulticast({tokens:[...driverTokens],notification:{title:'Pickup offer',body:'A delivery is ready. Open Driver jobs to respond.'},data:{orderId:e.params.id,notificationType:'ready_offer'}});
 }
});
exports.reviewStats=onDocumentWritten('orders/{id}/reviews/{uid}',async e=>{
 const id=e.params.id;const o=(await orderRef(id).get()).data();if(!o)return;
 // Per-order contribution makes repeated trigger delivery idempotent.
 const src=orderRef(id).collection('reviews').doc(e.params.uid),store=db.doc('restaurants/'+o.shop),ledger=store.collection('ratingLedger').doc(id);
 return db.runTransaction(async tx=>{const [r,l,s]=await Promise.all([tx.get(src),tx.get(ledger),tx.get(store)]);if(!s.exists)return;const v=r.data()?.rating||0,old=l.data()?.rating||0;if(v===old)return;tx.set(ledger,{rating:v});tx.update(store,{ratingTotal:(s.data().ratingTotal||0)+v-old,ratingCount:(s.data().ratingCount||0)+Number(v>0)-Number(old>0)});});
});
async function suggest(u,{id},external){
 only(u,'restaurant');const o=(await orderRef(id).get()).data();check(o?.shop===u.shop&&o.stage==='ready','A ready order from your kitchen is required.');
 const ds=await db.collection('drivers').limit(5).get();const res=rank(ds.docs.map(d=>candidate(d.id,d.data())));
 if(!external||!res.selected)return res;
 const orderBudget=orderRef(id).collection('server').doc('scoringBudget');
 const projectBudget=db.doc('serviceBudgets/scoring');
 const allowed=await db.runTransaction(async tx=>{
   const now=Date.now(),minute=Math.floor(now/60000);
   const [orderLimit,limit]=await Promise.all([tx.get(orderBudget),tx.get(projectBudget)]);
   const count=limit.data()?.minute===minute?limit.data().count:0;
   if(now-(orderLimit.data()?.at||0)<60000||count>=20)return false;
   tx.set(orderBudget,{at:now});tx.set(projectBudget,{minute,count:count+1});return true;
 });
 if(!allowed)return {...res,source:'weighted rule (request limit)'};
 return recommend(res.candidates,input=>provider(external,input));
}
exports.suggest=call((u,data)=>suggest(u,data,null));
const key=defineSecret('RUNNER_SCORING_KEY');
exports.suggestExternal=onCall({secrets:[key]},req=>suggest(who(req),req.data,key.value()));
