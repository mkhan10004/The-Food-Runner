'use strict';
const admin=require('firebase-admin');
const projectId=require('./project-id');
for(const key of ['FIRESTORE_EMULATOR_HOST','FIREBASE_AUTH_EMULATOR_HOST']){
 const port=key.startsWith('FIRESTORE')?8080:9099;
 if(process.env[key] && !['localhost:'+port,'127.0.0.1:'+port].includes(process.env[key]))throw Error('This seed is restricted to localhost emulators.');
 process.env[key]='127.0.0.1:'+port;
}
admin.initializeApp({projectId});const db=admin.firestore();
async function seed(){
 for(const [uid,role] of [['customer','customer'],['customer2','customer'],['kitchen','restaurant'],['driver-a','driver'],['driver-b','driver']]){
 const email=uid+'@example.test';
 try{await admin.auth().createUser({uid,email,password:'RunnerDemo2026!'});}catch(e){if(e.code!=='auth/uid-already-exists'&&e.code!=='auth/email-already-exists')throw e;}
 await admin.auth().setCustomUserClaims(uid,role==='restaurant'?{role,shop:'garden'}:{role});
 if(role==='driver'&&!(await db.doc('drivers/'+uid).get()).exists)await db.doc('drivers/'+uid).set({online:false,load:0,seen:0,km:uid==='driver-a'?1.2:2.4,eta:uid==='driver-a'?32:14});
 }
 for(const [id,name,cuisine,open,tier] of [['garden','Garden Bowl','Bowls',true,2],['oven','Juniper Oven','Pizza',false,1]]){
 const ref=db.doc('restaurants/'+id);await ref.set({name,cuisine,open,tier});
 for(const [item,title,category,cents,available] of [['bowl','Tofu bowl','Bowls',1050,true],['side','Rice side','Sides',400,true],['soup','Miso soup','Sides',325,false]])await ref.collection('menu').doc(item).set({title,category,cents,available,version:1});
 } console.log('Seeded 5 emulator accounts and 2 restaurants.');}
seed().then(()=>process.exit(0)).catch(e=>{console.error(e.message);process.exit(1);});
