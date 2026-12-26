// Rest poses for the inspection stand. Rigid parts use their game pivots.
// Robot motion and live material assignments remain in robots/kinds.
import { pose } from "./light_table.mjs";
import { add, sub, spin, mul, unit, each } from "./forge.mjs";

export const bodies={
  keeper:"planet_keeper",
  scrap_cutter:"planet_cutter",
  dredger:"planet_dredger",
  sand_sifter:"planet_sifter",
  frost_plow:"planet_plow"
};
const paintJobs={
  keeper:{paint:[110,149,103],pale:[227,219,191],trim:[52,57,58],glow:[255,193,85],heat:[249,153,64],lens:[255,200,119],patch:[96,111,116]},
  scrap_cutter:{paint:[199,127,31],pale:[215,207,189],glow:[255,174,51],heat:[255,146,43],lamp:[255,209,139],patch:[131,99,77]},
  dredger:{paint:[41,107,92],pale:[215,204,178],hull:[41,107,92],bottom:[42,47,48],trim:[35,55,48],glow:[114,255,154]},
  sand_sifter:{paint:[64,97,140],pale:[230,219,199],glow:[141,169,255],heat:[255,194,127],dust:[182,145,93]},
  frost_plow:{paint:[158,51,38],pale:[204,196,178],glow:[255,135,53],heat:[255,115,39],tail:[235,63,33]}
};
export function draw(files,id,tier,grade,working=null){
  const junk=tier===1,hover=tier===4;
  const colors={...paintJobs[id]};
  if(junk){
    colors.paint=colors.paint.map((v,i)=>.22*v+.78*[110,89,71][i]);
    colors.pale=[94,80,72];
    if(id==="dredger")colors.hull=colors.paint;
    if(id==="keeper"){colors.paint=[117,128,104];colors.pale=[179,171,144];}
  }
  const rig=pose(files,colors,grade);
  const {m,frame,group,head,tool,addPart}=rig;
  const mount=(k,...args)=>group(bodies[id]+"_"+k,...args);
  const cap=(p,w,ratio,tip)=>{
    head(p,w,ratio,tip);
    if(junk&&id!=="keeper"&&grade!=="far")
      frame(p,[],[1,1,1],()=>addPart(id+"_headpatch_salvage"));
  };
  if(id==="sand_sifter"){
    frame([0,hover?.14:0,0],[],[1,1,1],()=>{
      mount("body");
      if(tier>=3)mount("strips");
      if(hover)mount("jets");
      else{
        mount("guards");
        for(const s of [-1,1])for(const t of [-1,1])mount("wheel",[s*.355,.18,t*.4],[0,s===1?0:180]);
        if(junk)tool("dark",p=>p.box([355,358,-410],[132,12,73],"tyre",0,[8]));
      }
      frame([0,.49,.34],[],[1,1,1],()=>{
        mount("cage",[0,0,0],[],[1,1,1],{forge:"solid"});
        if(junk)mount("tension",[0,-.02,.025],[0,0,16],[1.04,.8,1],{forge:"solid"});
        else mount("tension",[0,0,0],[],[1,1,1],{forge:"solid"});
        // Stand-in for the alpha cut-outs of the wire screen.
        tool("dark",p=>{
          const wire=(phi,z)=>[225*Math.cos(phi),225*Math.sin(phi),z];
          for(let i=0;i<26;i++)p.tube([-290,290].map(z=>wire(i*Math.PI/13,z)),2.6,3,"iron");
          for(let i=1;i<=9;i++)p.tube(each(26,j=>wire(j*Math.PI/13,-290+58*i)),2,3,"iron",true);
        });
        frame([0,-.15,0],[],[1,.3,1],()=>tool("dust",p=>p.drum([0,0,0],195,520,12,"zinc",[90])));
      });
      cap([0,.79,-.41],.54,.78,true);
      mount("brim",[0,.952,-.6044],[-12,0,junk?4:0],[1,1,1],junk?{pale:"paint"}:{});
    });
  }
  if(id==="dredger"){
    const h=hover?.38:.345;
    if(hover){
      mount("raft");
      for(const s of [-1,1])mount("fan",[s*.47,.51,.64],[90]);
    }else{
      mount("hull",[0,.1,0]);
      if(junk)mount("growth");
    }
    frame([0,h,0],[],[1,1,1],()=>{
      mount("deck");
      if(!junk)mount("bumpers");
      if(tier>=3)mount("strip");
      if(tier===3)mount("reels");
      cap([0,.432,.44],.58,.8,true);
      const [pitch,slew,length,open]=working||[55,0,.22,0];
      frame([-.2,.1,-.46],[0,slew],[1,1,1],()=>{
        const pivot=[0,.12,-.04],tip=add(pivot,spin([0,0,-.64],[pitch]));
        mount("turret");
        mount("jib",pivot,[pitch]);
        if(tier===3)mount("trace",pivot,[pitch]);
        const a=[-405,40,-150],b=add(mul(pivot,1000),spin([-405,-40,-240],[pitch])),d=unit(sub(b,a));
        tool("dark",p=>p.tube([a,add(a,mul(d,200))],26,10,"slate"));
        tool("steel",p=>p.tube([b,sub(b,mul(d,200))],13,8,"brushed"));
        frame(tip,[],[1,1,1],()=>{
          tool("dark",p=>p.drum([0,-length*500,0],12,length*1000,6,"tyre"));
          mount("grab",[0,-length,0]);
          for(const s of [-1,1])frame([0,-length-.075,0],[0,0,s*34*open],[1,1,1],()=>{
            mount("jaw",[0,0,0],[0,s<0?180:0]);
          });
        });
      });
    });
  }
  if(id==="scrap_cutter"){
    const [a,b,e]=working||[60,-140,0];
    const base=[-.3,.69,-.4],shoulder=[0,.2,.04],elbow=[0,0,-.6],spindle=[-.088,0,-.5];
    const neck=[.25,.74,-.33],headPos=[0,.64*.38,0];
    const toolTip=add(base,add(shoulder,spin(add(elbow,spin(spindle,[b])),[a])));
    const d=sub(toolTip,add(neck,headPos)),weight=.35+.45*e;
    const limited=(theta,lo,hi)=>Math.max(lo,Math.min(hi,theta*weight))*180/Math.PI;
    const yaw=limited(Math.atan2(-d[0],-d[2]),-.75,.75);
    const lean=limited(Math.atan2(d[1],Math.hypot(d[0],d[2])),-.45,.2);
    function ram(x,y,len,r){
      const axis=unit(sub(y,x));
      tool("dark",p=>p.tube([x,add(x,mul(axis,len))],r,10,"slate"));
      tool("steel",p=>p.tube([y,sub(y,mul(axis,len))],r*.5,8,"zinc"));
    }
    mount("bed");
    mount("lamps",[0,0,0],[],[1,1,1],{glow:"lamp"});
    if(junk)mount("patch");
    else mount("bumper");
    if(tier>=3)mount("trim");
    if(hover)mount("skid");
    else{
      mount("tracks");
      for(const s of [-1,1]){
        mount("shoes",[s*.43,.36,0]);
        mount("shoes",[s*.43,0,0],[180]);
        for(const t of [-1,1])mount("drive",[s*.43,.18,t*Math.PI*.18],[0,s<0?180:0]);
      }
    }
    frame(neck,[lean,yaw],[1,1,1],()=>cap(headPos,.64,.8,true));
    frame(base,[],[1,1,1],()=>{
      mount("turret");
      if(!junk)mount("shield");
      ram([0,-100,-100],add(mul(shoulder,1000),spin([0,-75,-340],[a])),300,42);
      frame(shoulder,[a],[1,1,1],()=>{
        mount("boom");
        ram([0,160,-180],add(mul(elbow,1000),spin([0,-50,140],[b])),260,36);
        frame(elbow,[b],[1,1,1],()=>{
          mount("stick");
          mount(junk?"bent":"guard",spindle,[junk?18:0],[1,1,1],{paint:junk?"patch":"pale"});
          mount("saw",spindle);
        });
      });
    });
  }
  if(id==="keeper"){
    frame([0,hover?.05:0,0],[],[1,1,1],()=>{
      mount("tower");
      mount("mast");
      if(hover)mount("pod");
      else{
        mount("base");
        for(let i=0;i<3;i++){
          const a=2*Math.PI*i/3;
          mount("wheel",[.23*Math.sin(a),.068,-.23*Math.cos(a)]);
        }
      }
      if(junk)mount("repair",[0,0,0],[],[1,1,1],{trim:"patch"});
      else mount("service");
      if(tier>=3)mount("seam");
      tool("glow",p=>p.box([-19,.73*1000,-181],[62,14,4],"white"));
      cap([0,1.18,0],.5,.8,false);
      const [yaw,pitch]=working||[38,-48];
      frame([.3,1.3,.31],[0,yaw],[1,1,1],()=>{
        mount("yoke");
        mount("dish",[0,.028,0],[pitch]);
        mount("feed",[0,.028,0],[pitch]);
      });
      // The inspection stand shows a lit sleeve in place of refracting glass.
      const lp=[.06,1.45,.31];
      mount("lantern",lp,[],[1,1,1],{paint:junk?"trim":"paint",glass:"lens"});
      if(junk)mount("tape",lp);
    });
  }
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

// Scoopie supplies the size reference, assembled at its restored rest pose
// from RobotVisual.SC and its untouched worker meshes. The helmet is a live
// sphere pair in-game. Use the game's LOD face set for the ears and crescents.
export function scoo(files,grade){
  const rig=pose(files,{paint:[242,176,33],pale:[224,219,204],glow:[255,186,71],
    accent:[222,160,30],bucket:[220,161,30],trim:[45,46,51],dark:[33,35,37]},grade);
  const {frame,addPart,emit,m,tool}=rig;
  const part=(id,xyz=[0,0,0],rot=[],scl=[1,1,1])=>frame(xyz,rot,scl,()=>addPart("sc_"+id));
  part("base");
  for(const s of [-1,1]){
    for(const z of [-.25,.27])part("tyre",[.355*s,.15,z]);
    const deg=Math.atan2(.15,.37)*180/Math.PI;
    part("ram_cyl",[s*.312,.25,.12],[deg]);
    part("ram_rod",[s*.312,.40,-.25],[-deg,180]);
  }
  for(const f of files.sc_body)emit(f,f.material==="trim"?"pale":"");
  for(const key of ["lamps","ring","status"])part(key);
  for(const f of files.sc_patch)emit(f,"pale");
  part("boom",[0,.53,0]);
  part("bucket",[0,.2,-.535]);
  part("guard",[0,.7,-.2]);
  for(const key of ["antenna","beacon"])part(key,[.11,1.048,-.16],[],[2.1,1.75,2.1]);
  tool("dark",p=>p.turn([0,750,-200],[[-80,110],[80,85]],12,"iron"));
  frame([0,.875,-.21],[],[1,1,1],()=>{
    const stock=key=>addPart("r3_face_0.520_"+key);
    for(const glass of [false,true]){
      const pos=glass?[0,-.0078,-.104]:[0,0,0],s=glass?[.4784,.31616,.3224]:[.52,.416,.4472];
      frame(pos,[],s,()=>{
        if(grade==="low")stock(glass?"1":"0_vc");
        else tool(glass?"glass":"paint",p=>p.turn([0,0,0],each(13,i=>{
          const a=(i-6)*Math.PI/12.1;
          return [500*Math.sin(a),500*Math.cos(a)];
        }),22,"paint"));
      });
    }
    stock("3_vc");stock("4");
    for(const s of [-1,1])frame([s*.1066,.0104,-.24856],[0,-22*s,s>0?67.5:-172.5],
      [1,1,1],()=>addPart("eye_0520_open"));
  });
  return m;
}
