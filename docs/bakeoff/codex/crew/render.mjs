import { readFileSync, writeFileSync } from "node:fs";
import { atlas, unpack, png } from "./light_table.mjs";
import { bodies } from "./poses.mjs";
import { panels } from "./studies.mjs";

const source=id=>new URL("../../../../assets/helpers/"+id+".glb",import.meta.url);
const files={high:{},low:{}}, texture=atlas();
for(const grade of ["high","low"]){
  const suffix=grade==="high"?"":"_mid";
  const ids=["planet_helm",...Object.values(bodies),"worker_junk"+suffix,"scoopie"+suffix,
    "worker_faces_mid","worker_eyes_mid"];
  for(const id of ids)Object.assign(files[grade],unpack(id,readFileSync(source(id))));
}
const all=["family",...Object.keys(bodies)];
for(const id of process.argv.length>2?process.argv.slice(2):all){
  if(!all.includes(id))throw Error("Choose one of "+all.join(", "));
  const {w,h,rgb}=panels(files,texture,id);
  writeFileSync(new URL(id+".png",import.meta.url),png(w,h,rgb));
}
