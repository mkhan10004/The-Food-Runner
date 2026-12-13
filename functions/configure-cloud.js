// Operator-only setup for a disposable course Firebase project.
// Supply a local credentials path yourself. Never commit the credentials.
const fs=require('node:fs');
const admin=require('firebase-admin');
const [projectId,confirm,kitchenUid,driverA,driverB]=process.argv.slice(2);
if(!projectId||confirm!=='--configure-demo'||![kitchenUid,driverA,driverB].every(Boolean)||new Set([kitchenUid,driverA,driverB]).size!==3)throw Error('Pass project ID, --configure-demo and three distinct existing Auth UIDs: kitchen, driver A, driver B.');
if(process.env.FIRESTORE_EMULATOR_HOST||process.env.FIREBASE_AUTH_EMULATOR_HOST)throw Error('Clear emulator variables first.');
const filename=process.env.GOOGLE_APPLICATION_CREDENTIALS;
if(!filename)throw Error('Set GOOGLE_APPLICATION_CREDENTIALS to a local credential file outside this project.');
const cred=JSON.parse(fs.readFileSync(filename,'utf8'));
if(cred.project_id!==projectId)throw Error('Credential project does not match requested project.');
admin.initializeApp({projectId,credential:admin.credential.cert(cred)});
async function setup(){const db=admin.firestore();const people=await Promise.all([kitchenUid,driverA,driverB].map(id=>admin.auth().getUser(id)));
await Promise.all(people.map((p,i)=>admin.auth().setCustomUserClaims(p.uid,{...p.customClaims,role:i?'driver':'restaurant',shop:i?'':'garden'})));
for(const [i,uid] of [driverA,driverB].entries()){const ref=db.doc('drivers/'+uid);if(!(await ref.get()).exists)await ref.create({online:false,load:0,seen:0,km:i?2.4:1.2,eta:i?14:32});}
const ref=db.doc('restaurants/garden');await ref.set({name:'Garden Bowl',open:true,cuisine:'Bowls',tier:2},{merge:true});
for(const [id,title,cents] of [['bowl','Tofu bowl',1050],['side','Rice side',400]])await ref.collection('menu').doc(id).set({title,cents,category:id==='bowl'?'Bowls':'Sides',available:true,version:1},{merge:true});
console.log('Configured demo catalog and roles. Sign out and sign back in to refresh claims.');}
setup().then(()=>process.exit(0)).catch(e=>{console.error(e.message);process.exit(1);});
