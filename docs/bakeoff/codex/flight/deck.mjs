// Flight inspection math. Lengths are metres, with +Z facing the player.
const add=(a,b)=>[a[0]+b[0],a[1]+b[1],a[2]+b[2]];
const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]];
const mul=(a,k)=>[a[0]*k,a[1]*k,a[2]*k];
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x];
const unit=a=>mul(a,1/Math.max(1e-10,Math.sqrt(dot(a,a))));
const up=[0,1,0],zero=[0,0,0],tau=Math.PI*2;
const each=(n,f)=>Array.from({length:n},(_,i)=>f(i));
function rot(v,[a=0,b=0,c=0]=zero){
  let [x,y,z]=v;
  for(const d of [c,a,b]){
    const s=Math.sin(d*Math.PI/180),t=Math.cos(d*Math.PI/180);
    [x,y,z]=[x*t-y*s,x*s+y*t,z];
    [x,y,z]=[y,z,x];
  }
  return [x,y,z];
}
function bounds(points){
  const lo=[1e9,1e9,1e9],hi=[-1e9,-1e9,-1e9];
  for(const v of points)for(let j=0;j<3;j++){
    lo[j]=Math.min(lo[j],v[j]);hi[j]=Math.max(hi[j],v[j]);
  }
  return [lo,hi];
}
export function unpack(id,raw) {
  const data=new DataView(raw.buffer,raw.byteOffset,raw.length);
  const N=data.getUint32(12,true);
  if(data.getUint32(0,true)!==0x46546c67||data.getUint32(8,true)!==raw.length||
     data.getUint32(20+N,true)+28+N!==raw.length) throw Error(id);
  let str="";
  for(let i=20;i<20+N;i+=4096)str+=String.fromCharCode(...raw.subarray(i,Math.min(i+4096,20+N)));
  const doc=JSON.parse(str),bytes=raw.subarray(28+N);
  const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
  function values(ix) {
    const a=doc.accessors[ix],v=doc.bufferViews[a.bufferView];
    const width={SCALAR:1,VEC2:2,VEC3:3,VEC4:4}[a.type];
    const stride={5126:4,5125:4,5123:2,5121:1}[a.componentType];
    if(!width||!stride||a.sparse||v.buffer!==0) throw Error("Unsupported stream in "+id);
    const raw=at=>a.componentType===5126?view.getFloat32(at,true):stride===4?
      view.getUint32(at,true):stride===2?view.getUint16(at,true):view.getUint8(at);
    const read=at=>a.normalized ? raw(at)/(stride===1?255:65535):raw(at);
    const base=(v.byteOffset||0)+(a.byteOffset||0);
    return each(a.count,i=>{
      const start=base+i*(v.byteStride||width*stride);
      return width===1?read(start):each(width,k=>read(start+k*stride));
    });
  }
  const library={};
  for(const node of doc.nodes) {
    if(node.mesh===undefined||node.name.endsWith('-convcolonly'))continue;
    if(library[node.name])throw Error(node.name);
    library[node.name]=doc.meshes[node.mesh].primitives.map(pr=>{
      const a=pr.attributes;
      const p=values(a.POSITION),n=values(a.NORMAL),index=values(pr.indices);
      const material=doc.materials[pr.material].name;
      if(p.length!==n.length||index.length%3||index.some(i=>i>=p.length))
        throw Error(node.name);
      return {p,n,index,material,uv:a.TEXCOORD_0===undefined?null:values(a.TEXCOORD_0),
        color:a.COLOR_0===undefined?null:values(a.COLOR_0)};
    });
  }
  return library;
}

// Stock ShipTiers combinations. Nose +Z, gear rests at y=0.
const partsFor=t=>["hull_rear","hull_front","wing",t>=3?"canopy_b":"canopy_a",t>=3?"eng_b":"eng_a",
  ...(t>=4?["gear_n","gear_l","gear_r","pods"]:["skid_l","skid_r"]),
  ...(t>=6?["wing_big"]:t>=2?["wing_ext"]:[]),...(t>=5?["hull_mid","eng_c","fins"]:[]),
  ...(t>=6?["ring","eng_tip"]:[]),...(t>=7?["vault","eng_core"]:[])];
const forward=new Set(["hull_front","canopy_a","canopy_b","gear_n"]);
const scales=[1.15,1.15,1.15,1.2,1.25,1.35,1.5,1.75];
function shipFrame(t,points){
  const front=t>=5?points.mid:0,parts=[];
  for(const name of partsFor(t)){
    const pos=add(points.pivots[name]||zero,[0,0,forward.has(name)?front:0]);
    parts.push([name,add(pos,[0,-.035,0])]);
    for(const sub of points.subs[name]||[])
      parts.push([sub,sub.endsWith("_foot")?pos:add(points.pivots[sub],[0,-.035,0])]);
  }
  for(const f of points.fans)for(const sign of [-1,1])
    parts.push(["rotor",[sign*f.pos[0],f.y_rotor-.035,f.pos[2]]]);
  return parts;
}
const pigments=(t,finish={})=>({
  paint:finish.paint||"d9d2c4",accent:finish.trim||"d9772b",glow:finish.glow||"ffb342",
  panel:["","8f9191","8f9191","85878a","5c5e66","33363d","2b2e36","212229"][t],
  patch:"4d7573",tile:"424348",steel:t>=7?"dbb875":"929499",trim:"1c1e22",dark:"101215",
  glass:"163141",vault_glass:"66af9c",thruster:"17171a",land:"ffecce",vault:"70f990",leaf:"4dad42",
  decal:"ffffff",lamp:"ff5018"
});
function craft(lib,points,t,finish={}){
  const paints=pigments(t,finish);
  const m={t,p:[],n:[],uv:[],index:[],color:[],wear:[],bounds(){return bounds(this.p)}};
  const layers=[];
  for(const [name,pos] of shipFrame(t,points))for(const s of lib[name])layers.push([s,pos,name]);
  for(const [s,pos,name] of layers){
    const off=m.p.length,mat=s.material;
    const kind=["paint","patch","panel","accent"].includes(mat)?0:mat==="steel"?1:
      ["trim","dark","tile","thruster"].includes(mat)?2:["glass","vault_glass"].includes(mat)?6:
      mat==="decal"?9:mat==="leaf"?4:8;
    const base=each(3,i=>parseInt(paints[mat].slice(2*i,2*i+2),16));
    for(let i=0;i<s.p.length;i++){
      m.p.push(add(pos,s.p[i]));m.n.push(s.n[i]);
      const [ao,edge,cavity,stain]=s.color[i];
      const shade=(kind===1||kind===0||mat==="tile")?(.42+.58*ao)*(1-.52*cavity+.092*edge):1;
      const tint=mat==="steel"?[1-.18*stain,1-.36*stain,1-.28*stain]:[1,1,1];
      m.color.push([...base.map((x,k)=>x*shade*tint[k]),kind]);
      m.wear.push([edge,cavity,stain]);m.uv.push(s.uv?.[i]||[-1,-1]);
    }
    for(const i of s.index)m.index.push(off+i);
  }
  return m;
}

export {partsFor,shipFrame,forward,craft,scales,add,sub,mul,dot,cross,unit,up,zero,tau,each,rot,bounds};
