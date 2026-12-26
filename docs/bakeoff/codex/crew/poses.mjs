// Rest poses for the inspection stand. Rigid parts use their game pivots.
// Robot motion and live material assignments remain in robots/kinds.
import { pose } from "./light_table.mjs";
import { add, sub, spin, mul, unit, each } from "./forge.mjs";

export const bodies={
  frost_plow:"planet_plow"
};
const paintJobs={
  frost_plow:{paint:[158,51,38],pale:[204,196,178],glow:[255,135,53],heat:[255,115,39],tail:[235,63,33]}
};
export function draw(files,id,tier,grade){
  const junk=tier===1,hover=tier===4;
  const colors={...paintJobs[id]};
  if(junk){
    colors.paint=colors.paint.map((v,i)=>.22*v+.78*[110,89,71][i]);
    colors.pale=[94,80,72];
  }
  const rig=pose(files,colors,grade);
  const {m,frame,group,head,tool,addPart}=rig;
  const mount=(k,...args)=>group(bodies[id]+"_"+k,...args);
  const cap=(p,w,ratio,tip)=>{
    head(p,w,ratio,tip);
    if(junk&&id!=="keeper"&&grade!=="far")
      frame(p,[],[1,1,1],()=>addPart(id+"_headpatch_salvage"));
  };
  if(id==="frost_plow"){
    frame([0,hover?.07:0,0],[],[1,1,1],()=>{
      mount("body");
      mount("lamps",[0,0,0],[],[1,1,1],{glow:"tail"});
      if(junk)mount("salvage");
      if(tier>=3)mount("strips");
      if(hover)mount("skid");
      else for(const s of [-1,1]){
        const x=s*.385;
        mount("belt",[x,.145,0]);
        mount("shoes",[x,.275,0]);
        mount("shoes",[x,.015,0],[180]);
        for(const z of [-.39,.39])mount("drive",[x,.145,z]);
        if(!junk||s<0)mount("guard",[x,0,0]);
      }
      cap([0,.765,-.1],.54,.78,!junk);
      const tilt=hover?7:-.6;
      mount("blade",[0,.17,-.37],[tilt]);
      for(const s of [-1,1]){
        const a=[s*160,400,-470],b=add([0,170,-370],spin([s*160,90,-165],[tilt]));
        tool("steel",p=>p.tube([a,b],11,6,"zinc"));
        tool("dark",p=>p.tube([a,add(a,mul(unit(sub(b,a)),100))],21,8,"iron"));
      }
    });
  }
  if(junk&&id!=="keeper"&&grade!=="far")addPart(id+"_scrap_salvage");
  return m;
}
