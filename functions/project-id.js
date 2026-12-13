'use strict';
const fs=require('node:fs');
const path=require('node:path');
const config=path.join(__dirname,'..','android','app','google-services.json');
let projectId='demo-food-runner';
if(fs.existsSync(config)){
 const parsed=JSON.parse(fs.readFileSync(config,'utf8'));
 projectId=parsed.project_info?.project_id;
 if(typeof projectId!=='string'||!projectId)throw Error('Missing project_info.project_id in android/app/google-services.json.');
}
if(require.main===module)console.log(projectId);
module.exports=projectId;
