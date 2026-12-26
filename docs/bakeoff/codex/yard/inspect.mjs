// Independent replay of the inspection bake using the checked-in stock meshes.
// Edit tools/yard_build/machines/*_levels.py for production changes.
// Run from the root with Node 22.2 or newer. No install or game writes.
import {readFileSync} from "node:fs";
import {unpack} from "./lineup.mjs";

// Yard inspection math. Lengths are metres, with +Z facing the player.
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

function components({p,index}){
  const parent=[],coincide=new Map();
  for(const v of p){
    const key=v.map(a=>Math.round(a*1e5)).join(",");
    if(!coincide.has(key))coincide.set(key,parent.length);
    parent.push(coincide.get(key));
  }
  function root(i){
    while(i!==parent[i]){parent[i]=parent[parent[i]];i=parent[i]}
    return i;
  }
  for(let j=0;j<index.length;j+=3){
    const i=root(index[j]);
    parent[root(index[j+1])]=i;parent[root(index[j+2])]=i;
  }
  const group=new Map();
  for(let j=0;j<index.length;j+=3){
    const i=root(index[j]);
    if(!group.has(i))group.set(i,[]);
    group.get(i).push(...index.slice(j,j+3));
  }
  return Array.from(group.values(),faces=>({faces,box:bounds(faces.map(i=>p[i]))}));
}
function trim(s,volumes,expected,only=false){
  if(!expected||s.material!=="Yard")return s;
  const omit=({box:[a,b]})=>volumes.some(([lo,hi])=>a.every((x,i)=>x>=lo[i]-1e-6&&b[i]<=hi[i]+1e-6));
  const drop=new Set(components(s).filter(omit).flatMap(g=>g.faces));
  const kept=s.index.filter(i=>only===drop.has(i)),used=Array.from(new Set(kept)).sort((a,b)=>a-b);
  const remap=new Map(used.map((x,i)=>[x,i]));
  if(drop.size===0||(only?kept.length:s.index.length-kept.length)/3!==expected)throw Error("Changed stock triangles "+(s.index.length-kept.length)/3+" expected "+expected);
  const out={index:kept.map(i=>remap.get(i)),material:s.material};
  for(const field of ["p","n","uv","color"])out[field]=used.map(i=>s[field][i]);
  return out;
}

function staticPart(lib,spec,lod,tail){
  if(!spec.part)return [];
  const out=lib[spec.part+tail].map(s=>trim(s,spec.bounds,spec.remove[lod]));
  if(spec.shelf&&lod===0){
    const low=trim(lib.UpperLow.find(s=>s.material==="Yard"),spec.bounds,spec.restore,true);
    const i=out.findIndex(s=>s.material==="Yard"),hi=out[i];
    const joined={index:hi.index.concat(low.index.map(q=>q+hi.p.length)),material:hi.material};
    for(const key of ["p","n","uv","color"])joined[key]=hi[key].concat(low[key]);
    out[i]=joined;
  }
  return out;
}

// Inspection build bridge. Only the two kit primitives used by these fittings.
const tiles={"steel":[0,0],"rust":[1,0],"chipped":[2,0],"rubber":[3,0],"worn":[0,1],"rusty":[1,1],"paint":[2,1],"panel":[3,1],"wood":[0,2],"concrete":[1,2],"cloth":[2,2],"perf":[0,3],"plate":[2,3],"tread":[3,3]};
const marks={"glow":[0.7675,0.6725,0.9825,0.7325],"hazard":[0.9307,0.583,0.986,0.652],"tools":[0.835,0.5957,0.8906,0.6494],"dot":[0.8965,0.61,0.9062,0.64],"marks":[0.776,0.518,0.972,0.547],"label":[0.068,0.87,0.17,0.89],"turntable":[0.26,0.76,0.49,0.99],"panel":[0.755,0.255,0.995,0.495]};
function rng42(){
  // State immediately after seeding default_rng(42) in the native builder.
  let state=274674114334540486603088602300644985544n;
  return ()=>{
    state=BigInt.asUintN(128,state*47026247687942121848144207491837523525n+332724090758049132448979897138935081983n);
    const x=BigInt.asUintN(64,(state>>64n)^state),r=state>>122n;
    return Number(BigInt.asUintN(64,(x>>r)|(x<<(64n-r)))>>11n)/9007199254740992;
  };
}
const even=x=>x-Math.floor(x)===.5?2*Math.round((x-.5)/2):Math.round(x);
const clamp=x=>Math.max(0,Math.min(1,x));
const axes=[[0,1,2],[1,2,0],[2,0,1]],signs=[-1,1];
class Fittings{
  constructor(lod){
    this.lod=lod;this.near=lod===0;this.low=lod===1;this.far=lod===2;
    this.items=[];this.random=rng42();
  }
  emit(pos,angles,half,mat,P,N,U,index,fit=false){
    const [kind,tint]=mat.split(":"),[hex,mark]=tint.split("@");
    const mn=each(2,i=>Math.min(...U.map(v=>v[i])));
    const span=each(2,i=>Math.max(1e-9,Math.max(...U.map(v=>v[i]))-mn[i]));
    let uv;
    if(mark){
      const r=marks[mark];
      uv=U.map(v=>each(2,i=>r[i]+(v[i]-mn[i])/span[i]*(r[i+2]-r[i])));
    }else{
      const tile=tiles[kind];
      if(!tile)throw Error("Unknown tile "+kind);
      const lim=[.93,kind==="perf"?.30:kind==="cloth"?.46:.93];
      const scale=Math.min(1,...each(2,i=>lim[i]*1.1/span[i]));
      const off=each(2,i=>.035+(fit?0:this.random()*Math.max(lim[i]-span[i]*scale/1.1,0)));
      uv=U.map(v=>each(2,i=>(tile[i]+off[i]+(v[i]-mn[i])*(fit?.93/span[i]:scale/1.1))/4));
    }
    const jitter=1+(this.random()-.5)*.05;
    const color=each(3,i=>{
      const c=parseInt(hex.slice(i*2,i*2+2),16)/255;
      return (c<=.04045?c/12.92:((c+.055)/1.055)**2.4)*jitter;
    });
    const p=P.map(q=>add(pos,rot(q,angles))),n=N.map(q=>unit(rot(q,angles)));
    const frame=each(3,a=>rot(each(3,j=>+(j===a)),angles));
    this.items.push({p,n,uv,color,index,pos,half,frame});
  }
  box(size,pos,mat,angles=zero,bevel=0,keep=1,fit=false){
    if(this.lod>keep)return;
    const smallest=Math.min(...size),h=mul(size,.5);
    let b=Math.min(bevel,.45*smallest);
    if(b<[.0001,.035,9][this.lod]||this.lod&&smallest<.06)b=0;
    const P=[],N=[],U=[],F=[],corner={};
    const wind=(i,j,k)=>{
      const a=P[i],n=cross(sub(P[j],a),sub(P[k],a));
      if(dot(n,a)<0)F.push(i,k,j);else F.push(i,j,k);
    };
    for(const [a,u,v] of axes)for(const s of signs){
      const i=P.length;
      for(const [su,sv] of [[-1,-1],[1,-1],[1,1],[-1,1]]){
        const p=zero.slice(),n=zero.slice();
        p[a]=s*h[a];p[u]=su*(h[u]-b);p[v]=sv*(h[v]-b);n[a]=s;
        corner[[a,s,su,sv]]=P.length;
        P.push(p);N.push(n);U.push(a===1?[p[v],p[u]*s]:[p[u]*s,-p[v]]);
      }
      wind(i,i+1,i+2);wind(i,i+2,i+3);
    }
    if(b){
      for(const [a,u] of axes)for(const s of signs)for(const t of signs){
        const [i,j]=signs.map(g=>corner[[a,s,t,g]]);
        const [m,n]=signs.map(g=>corner[[u,t,g,s]]);
        wind(i,j,n);wind(i,n,m);
      }
      for(const x of signs)for(const y of signs)for(const z of signs)
        wind(corner[[0,x,y,z]],corner[[1,y,z,x]],corner[[2,z,x,y]]);
    }
    this.emit(pos,angles,h,mat,P,N,U,F,fit);
  }
  cyl(r,h,pos,mat,angles=zero,segments=12,bevel=0,keep=1){
    if(this.lod>keep)return;
    const seg=this.far?Math.max(5,even(segments*.34)):this.low?Math.max(6,even(segments*.6)):segments;
    let b=Math.min(bevel,.4*Math.min(r,h));
    if(b<[.0001,.035,9][this.lod])b=0;
    const profile=b?[[r-b,-h/2],[r,-h/2+b],[r,h/2-b],[r-b,h/2]]:[[r,-h/2],[r,h/2]];
    const P=[],N=[],U=[],F=[],cols=seg+1;
    const points=each(cols,j=>[Math.cos(j*tau/seg),Math.sin(j*tau/seg),j*tau/seg]);
    let dist=0;
    for(let i=0;i<profile.length;i++){
      const [R,y]=profile[i],phi=b?[-45,-22.5,22.5,45][i]*tau/360:0;
      if(i)dist+=Math.hypot(R-profile[i-1][0],y-profile[i-1][1]);
      for(const [c,s,a] of points){
        P.push([R*c,y,R*s]);N.push([c*Math.cos(phi),Math.sin(phi),s*Math.cos(phi)]);
        U.push([r*a,-dist]);
      }
      if(i)for(let j=0;j<seg;j++){
        const a=(i-1)*cols+j,d=a+cols;
        F.push(a,d,d+1,a,d+1,a+1);
      }
    }
    for(const s of signs){
      const base=P.length,R=r-b,y=h/2*s;
      for(const [x,z] of points){
        P.push([R*x,y,R*z]);N.push([0,s,0]);U.push([R*x,R*z]);
      }
      const m=P.length;P.push([0,y,0]);N.push([0,s,0]);U.push([0,0]);
      for(let j=base;j<base+seg;j++)if(s<0)F.push(m,j,j+1);else F.push(m,j+1,j);
    }
    this.emit(pos,angles,[r,h*.5,r],mat,P,N,U,F);
  }
  bake(){
    const out={p:[],n:[],uv:[],color:[],index:[],material:"Yard"};
    for(const c of this.items){
      const offset=out.p.length;
      for(let i=0;i<c.p.length;i++){
        const p=c.p[i],n=c.n[i];
        let hits=0;
        for(const d of [.03,.08,.16]){
          const q=add(p,mul(n,d));
          if(this.items.some(t=>{
            if(c===t)return false;
            const loc=sub(q,t.pos);
            return t.frame.every((v,j)=>Math.abs(dot(loc,v))<=t.half[j]+1e-4);
          }))hits++;
        }
        const shade=(1-.5*hits/3)*(.72+.28*clamp(p[1]/.35));
        out.p.push(p.map(Math.fround));out.n.push(n.map(Math.fround));out.uv.push(c.uv[i].map(Math.fround));
        out.color.push([...c.color.map(x=>even(255*clamp(shade*x))/255),1]);
      }
      for(const i of c.index)out.index.push(i+offset);
    }
    return weld(out);
  }
}
function weld(s){
  const key=s.p.map((p,i)=>[...p.map(x=>even(x*20000)),...s.n[i].map(x=>even(x*500)),
    ...s.uv[i].map(x=>even(x*8192)),...s.color[i].slice(0,3).map(x=>even(x*255))]);
  function compare(i,j){
    for(let k=0;k<11;k++){const d=key[i][k]-key[j][k];if(d)return d;}
    return 0;
  }
  const order=each(s.p.length,i=>i).sort(compare),unique=[],remap=[];
  for(const i of order){
    if(!unique.length||compare(i,unique[unique.length-1]))unique.push(i);
    remap[i]=unique.length-1;
  }
  const out={index:[],material:s.material};
  for(const field of ["p","n","uv","color"])out[field]=unique.map(i=>s[field][i]);
  for(let j=0;j<s.index.length;j+=3){
    const a=remap[s.index[j]],b=remap[s.index[j+1]],c=remap[s.index[j+2]];
    if(a!==b&&a!==c&&b!==c)out.index.push(a,b,c);
  }
  return out;
}

function glb(library){
  const chunks=[],bufferViews=[],accessors=[],nodes=[],meshes=[];
  let cursor=0;
  const append=bytes=>{chunks.push(bytes);cursor+=bytes.length;};
  const align=()=>{if(cursor%4)append(new Uint8Array(4-cursor%4));};
  function stream(items,type,componentType,range=false){
    align();
    const indices=type==="SCALAR",u8=componentType===5121;
    const values=indices?items:items.flat();
    const bytes=indices?new Uint8Array(new Uint16Array(values).buffer):
      u8?Uint8Array.from(values,x=>Math.round(x*255)):new Uint8Array(new Float32Array(values).buffer);
    const a={bufferView:bufferViews.length,componentType,count:items.length,type};
    if(range)[a.min,a.max]=bounds(items);
    if(u8)a.normalized=true;
    bufferViews.push({buffer:0,byteOffset:cursor,byteLength:bytes.length,target:indices?34963:34962});
    append(bytes);accessors.push(a);return accessors.length-1;
  }
  const materials=["Yard","Lamp","Pilot"].map((name,i)=>{
    const m={name,pbrMetallicRoughness:{baseColorTexture:{index:0},metallicRoughnessTexture:{index:2}},
      normalTexture:{index:1},occlusionTexture:{index:2}};
    if(i)m.emissiveFactor=i===1?[.82,.48,.17]:[.88,.467,.08];
    return m;
  });
  const flag={p:[[0,-.01,0],[.001,-.01,0],[0,-.01,.001]].map(v=>v.map(Math.fround)),n:each(3,()=>up),
    uv:each(3,()=>[.01,.01]),color:each(3,()=>[1,1,1,1]),index:[0,1,2]};
  library.MatFlags=[0,1,2,0].map(i=>({...flag,material:materials[i].name}));
  for(const [name,surfaces] of Object.entries(library)){
    const primitives=surfaces.map(s=>{
      if(s.p.length>=65536)throw Error("Stream too long");
      const material=materials.findIndex(m=>s.material===m.name);
      const attributes={POSITION:stream(s.p,"VEC3",5126,true),NORMAL:stream(s.n,"VEC3",5126),
        TEXCOORD_0:stream(s.uv,"VEC2",5126),COLOR_0:stream(s.color,"VEC4",5121)};
      return {attributes,indices:stream(s.index,"SCALAR",5123),material};
    });
    nodes.push({name,mesh:meshes.length});meshes.push({name,primitives});
  }
  align();
  const doc={asset:{version:"2.0",generator:"Greenfall tools/yard_build (inspection bridge)"},
    scene:0,scenes:[{nodes:each(nodes.length,i=>i)}],nodes,meshes,materials,
    textures:each(3,source=>({source,sampler:0})),samplers:[{magFilter:9729,minFilter:9987,wrapS:10497,wrapT:10497}],
    images:["yard_color.png","yard_normal.png","yard_orm.png"].map(uri=>({uri})),
    buffers:[{byteLength:cursor}],bufferViews,accessors};
  let json=JSON.stringify(doc);while(json.length%4)json+=" ";
  const out=new Uint8Array(28+json.length+cursor),dw=new DataView(out.buffer);
  const u32=(i,x)=>dw.setUint32(i,x,true);
  u32(0,0x46546c67);u32(4,2);u32(8,out.length);u32(12,json.length);u32(16,0x4e4f534a);
  for(let i=0;i<json.length;i++)out[20+i]=json.charCodeAt(i);
  u32(20+json.length,cursor);u32(24+json.length,0x004e4942);
  let off=28+json.length;
  for(const data of chunks){out.set(data,off);off+=data.length;}
  return out;
}
function refit(base,spec,draw){
  const out={};
  for(const [lod,suffix] of ["","Low","Far"].entries()){
    const stock=staticPart(base,spec,lod,suffix);
    for(let l=spec.first;l<=spec.last;l++){
      const k=new Fittings(lod);
      draw(k,l);
      const add=k.bake(),body=stock.find(s=>s.material==="Yard");
      if(body){
        const offset=add.p.length;
        for(const key of ["p","n","uv","color"])add[key]=body[key].concat(add[key]);
        add.index=body.index.concat(add.index.map(i=>i+body.p.length));
        if(offset===0)throw Error("Empty fitting");
      }
      const name=!spec.shelf?spec.part+"L"+String(l).padStart(2,"0"):l===3?"Desk":"Requests";
      out[name+suffix]=[weld(add),...stock.filter(s=>s.material!=="Yard")];
    }
  }
  return glb(out);
}

function bench(k,l){
  const S=a=>a.map(v=>v*.001), Z=[0,0,0],
    b=(s,p,m,v=0,t=1,r=Z)=>k.box(S(s),S(p),m,r,v*.001,t),
    c=(r,h,p,m,a=Z,n=10,v=0,t=1)=>k.cyl(r*.001,h*.001,S(p),m,a,n,v*.001,t),
    iron='steel:444950', teal='chipped:388687', ivory='worn:d9d2c4',
    brass='steel:b49054', orange='paint:d9782b', dark='rubber:263748';
  // Cast yoke hung on the front edge of the upper shelf.
  b([142,56,102],[270,1817,-169],teal,6,2);
  b([85,403,66],[270,1613,-140],iron,8,2);
  b([328,44,358],[270,1405,14],teal,8,2);
  b([156,118,267],[270,1594,-21],ivory,14,2);
  if(k.far){
    b([160,134,166],[270,1567,72],teal,0,2);
    b([123,159,124],[270,1690,151],dark,0,2,[45,0,0]);
  }else{
    c(87,104,[270,1582,78],teal,Z,12,7);
    c(52,66,[270,1514,78],brass,Z,10,0);
    c(60,194,[270,1679,133],dark,[45,0,0],10);
    c(63,65,[367,1581,43],orange,[0,0,90],10,5);
    c(61,17,[270,1524,78],dark,Z,10,0,0);
    c(45,23,[270,1477,78],iron,Z,10,0,0);
    c(70,33,[270,1735,189],brass,[45,0,0],12,0,0);
    c(47,12,[270,1750,204],'paint:68c5ce',[45,0,0],12,0,0);
    c(31,12,[405,1581,43],iron,[0,0,90],8,0,0);
    b([220,12,138],[270,1431,78],ivory);
    b([81,24,52],[270,1447,78],'paint:c9844e',4,0,[0,-20,0]);
  }
  if(l!==4)return;
  // Sliding clips and staggered request cards on the shelf.
  b([498,49,85],[-137,1813,-180],iron,0,1);
  b([547,374,k.far?116:37],[-137,1823,k.far?-162:-123],'wood:976335',8,2);
  if(k.far){
    b([474,242,16],[-137,1822,-98],ivory,0,2);
    return;
  }
  b([523,344,12],[-137,1824,-100],'paint:2e6a6c');
  b([532,33,23],[-137,1976,-86],orange,4);
  for(const [i,h,a,col] of [[-1,212,-4,'cloth:f1dfb0'],[0,251,2,'cloth:f6edda'],[1,230,-5,'cloth:90cdc1']]){
    const x=-137+162*i,y=1949-h/2;
    b([132,h,9],[x,y,-91],col,0,1,[0,0,a]);
    b([58,52,20],[x,1941,-78],iron,0,1);
    b([36,15,8],[x,1943,-66],brass,0,0);
    for(let j=0;j<3;j++)b([j===2?55:90,8,4],[x-(j===2?17:0),1877-j*31,-85],dark,0,j===0?1:0,[0,0,a]);
  }
}

function baler(k,l) {
  const O=[0,0,0], Z=[90,0,0], X=[0,0,90];
  const iron="steel:444950", chrome="steel:a8adb2", grey="rubber:2b2d30", vent="perf:263748";
  const skin=l<3?"rusty:b09981":l<6?"chipped:bdb5a8":l<9?"worn:d9d2c4":"paint:d9d2c4";
  const blue=l<4?"worn:4e655e":l<7?"chipped:388687":"paint:388687";
  const hot=l<4?"rusty:be6528":l<8?"worn:d9782b":"paint:d9782b";
  const rail=l<6?"steel:596067":"paint:263748";
  const L=-1.075,R=1.25;
  const box=(x,y,z,w,h,d,m,q=1,b=0)=>k.box([w,h,d],[x,y,z],m,O,k.near?b:0,q);
  const can=(x,y,z,r,h,m)=>k.cyl(r,h,[x,y,z],m,O,k.near?10:6,0,1);
  if (k.far) {
    for (const x of [-.33,.33]) {
      box(x,3.44,0,.31,1.12,.31,hot,2);
      box(x,2.885,0,.395,.18,.385,iron,2);
      box(x,3.96,0,.395,.11,.385,iron,2);
    }
    box(1.22,.95,-.14,.31,.35,.54,blue,2);
    box(L,.62,-.04,.32,.89,.78,skin,2);
    if(l>=2)box(L,1.325,-.04,.35,.57,.82,vent,2);
    if(l>=3)box(R,1.43,.045,.29,.65,.28,blue,2);
    if(l>=4)box(L,1.96,-.05,.3,.73,.3,blue,2);
    if(l>=5)box(R,1.72,-.31,.31,1.26,.31,skin,2);
    if(l>=6)box(.095,2.515,.13,2.66,.44,.57,rail,2);
    if(l>=7)box(L,3.2,-.05,.305,.97,.305,hot,2);
    if(l>=8)box(R,3.2,-.05,.305,.97,.305,hot,2);
    if(l>=9)box(.085,3.885,-.17,2.64,.42,.49,rail,2);
    if(l===10)box(.085,4.11,-.08,2.66,.04,.75,skin,2);
    return;
  }
  for(const x of [-.33,.33]){
    k.cyl(.155,.966,[x,3.44,0],hot,O,k.near?12:8,0,1);
    for(const y of [2.92,3.96])box(x,y,0,.396,.11,.384,rail);
    if(k.near)for(const a of [-.153,.153])for(const z of [-.138,.138])
      box(x+a,3.44,z,.025,.986,.025,chrome);
  }
  box(1.22,.807,-.14,.35,.07,.51,iron);
  k.cyl(.16,.52,[1.22,.966,-.14],blue,Z,k.near?12:7,0,1);
  k.cyl(.084,.078,[1.22,.966,.154],iron,Z,8,0,1);
  if(k.near)for(const z of [-.295,-.145,.005])
    k.cyl(.178,.027,[1.22,.966,z],iron,Z,9,0,0);
  box(-1.05,.224,-.04,.377,.1,.842,iron);
  box(L,.657,-.04,.315,.795,.77,skin,1,.026);
  box(L,.685,.349,.084,.48,.024,grey);
  box(L,.611,.365,.039,.278,.014,hot,0);
  box(-.929,1.026,-.24,.19,.055,.128,iron);
  if(l>=2){
    box(L,1.318,-.04,.33,.54,.79,vent);
    for(const y of [1.08,1.565])box(L,y,-.04,.36,.063,.82,blue);
    if(k.near)for(const y of [1.165,1.27,1.375,1.48])box(-1.243,y,-.04,.03,.028,.73,chrome);
  }
  if(l>=3){
    box(1.23,1.14,-.133,.358,.092,.56,rail);
    can(R,1.454,.047,.133,.56,blue);
    box(R,1.744,.047,.294,.078,.293,iron);
    box(1.06,1.738,.075,.4,.067,.08,iron,0);
  }
  if(l>=4){
    can(L,1.922,-.054,.155,.67,blue);
    box(L,2.267,-.054,.33,.094,.33,rail);
    box(-.994,1.877,-.054,.286,.092,.341,iron);
  }
  if(l>=5){
    can(R,1.737,-.306,.157,1.142,skin);
    box(R,2.291,-.306,.326,.08,.327,rail);
    box(R,1.542,-.14,.33,.068,.667,iron);
  }
  if(l>=6){
    box(1.14,2.53,.207,.57,.17,.334,iron);
    for(const x of [L,R]){
      box(x,2.525,-.05,.325,.436,.625,rail,1,.024);
      box(x,2.53,.272,.225,.265,.04,blue);
    }
  }
  for(const [x,stage] of [[L,7],[R,8]])if(l>=stage){
    can(x,3.2,-.05,.154,.946,hot);
    for(const y of [2.79,3.626])box(x,y,-.05,.334,.119,.33,skin);
    if(k.near)box(x,3.203,.100,.079,.571,.02,chrome);
  }
  if(l>=9){
    for(const x of [L,R])box(x,3.879,-.17,.327,.421,.605,rail);
    k.cyl(.089,2.33,[.0875,3.874,-.403],blue,X,8,0,1);
  }
  if(l===10){
    box(.0875,4.152,-.077,2.66,.14,.79,skin,1,.027);
    box(.0875,4.155,.319,2.41,.054,.026,blue);
  }
}

// Replace the side motor inside the existing skid. The left cyclone gains
// collection towers, return ducts, readouts and finally a common header.
function recycler(k,l){
  const n=k.near?10:k.low?6:5,ax=[0,0,90],z=[0,0,0];
  const steel="steel:596067",iron="steel:444950",teal=l<6?"chipped:2e6a6c":"paint:388687";
  const deck=l<4?"rusty:8a6350":l<9?"worn:bdb5a8":"paint:d9d2c4";
  const safety=l<5?"chipped:d9782b":"paint:d9782b";
  if(!k.far){
    k.box([.47,.067,.385],[1.31,.423,.15],iron);
    k.cyl(.203,.484,[1.30,.625,.15],safety,ax,k.near?14:6);
    k.cyl(.211,.136,[1.582,.625,.15],teal,ax,n);
    k.box([.18,.32,.116],[1.30,.54,.383],iron);
    k.box([.145,.16,.022],[1.30,.59,.445],deck,z,0,0,true);
    k.cyl(.155,.013,[1.652,.625,.15],"perf:2b2d30",ax,10,0,0);
    for(let i=0;i<3;i++)k.cyl(.222,.024,[1.165+.118*i,.625,.15],l<5?"rust:8a3c22":iron,ax,10,0,0);
  }
  k.cyl(.267,.31,[-1.55,2.25,-.30],teal,z,n,0,2);
  if(l<2)return;
  const twin=l>=6;
  k.box([twin?1.45:.86,.128,.28],[twin?-1.55:-1.845,2.26,-.30],steel,z,0,2);
  for(const s of twin?[-1,1]:[-1]){
    const x=-1.55+.536*s,a=l-(s<0?0:4);
    if(a<3)continue;
    const top=l>=11?3.30:l>=10?3.10:a>=4?2.89:2.57;
    k.cyl(.176,top-2.30,[x,(top+2.30)/2,-.30],deck,z,n,0,2);
    k.cyl(.19,.064,[x,top-.015,-.30],teal,z,n);
    k.cyl(.196,.052,[x,2.369,-.30],iron,z,9,0,0);
    if(a>=5)k.box([.44,.135,.162],[x-.27*s,2.737,-.30],teal,z,0,2);
    if(l>=10)k.box([.175,.210,.046],[x,2.591,-.133],"panel:263748",z,0,1,true);
    if(l>=11)k.cyl(.196,.052,[x,2.99,-.30],safety,z,8,0,0);
  }
  if(l>=12)k.box([1.42,.137,.238],[-1.55,3.322,-.30],teal,z,0,2);
}

// Heavy drive, protection saddle, inverter pair, governor and tachometer.
// Keep the actual terminal, oil filler and harness on the original skid.
function conveyor(k,l) {
  const iron="steel:444950",nickel="steel:a8adb2",steel="steel:596067";
  const vent="perf:263748",orange=l<5?"chipped:d9782b":"paint:d9782b";
  const coat=l<4?"rusty:a39278":l<8?"worn:bdb5a8":"paint:d9d2c4";
  const teal=l<3?"worn:4e655e":l<6?"chipped:2e6a6c":"paint:388687";
  const X=[0,0,90],F=[90,0,0],M=1.331;
  const b=(x,y,z,w,h,d,m,a=1,r=0,f=false)=>k.box([w,h,d],[x,y,z],m,zero,r,a,f);
  if(k.far){
    b(1.49,.30,-.43,.58,.38,.385,teal,2);
    b(1.21,.31,-.218,.642,.379,.112,orange,2);
    if(l>=2)b(M,.439,-.669,.70,.77,.139,steel,2);
    if(l>=3)b(1.15,.814,-.455,.345,.428,.48,coat,2);
    if(l>=4)b(1.515,.812,-.455,.388,.436,.485,vent,2);
    if(l>=5)b(M,1.05,-.46,.828,.103,.526,teal,2);
    if(l>=6)b(M,1.257,-.46,.37,.332,.372,iron,2);
    if(l>=7)b(M,1.537,-.46,.491,.376,.38,orange,2);
    if(l>=8)b(M,1.616,-.262,.327,.293,.077,coat,2);
    if(l>=9)b(M,1.373,-.46,.756,.455,.231,teal,2);
    if(l>=10)b(M,1.817,-.46,.699,.207,.48,coat,2);
    return;
  }
  // Motor, external grille, cooling fins and guard.
  k.cyl(.196,.51,[1.445,.30,-.43],teal,X,14,0);
  k.cyl(.203,.096,[1.73,.30,-.43],coat,X,12,0);
  k.cyl(.148,.013,[1.779,.30,-.43],vent,X,10,0,1);
  for(const x of [1.288,1.368,1.57])
    k.cyl(.211,.022,[x,.30,-.43],iron,X,9,0,0);
  b(1.21,.31,-.218,.642,.379,.112,orange,1,.027);
  b(1.21,.31,-.157,.51,.231,.017,vent);
  for(const x of [1.06,1.367]){
    k.cyl(.086,.026,[x,.31,-.148],iron,F,10,0,1);
    k.cyl(.028,.036,[x,.31,-.139],nickel,F,6,0,0);
  }
  if(l>=2){
    b(M,.363,-.695,.70,.61,.086,steel);
    b(M,.625,-.46,.771,.091,.536,teal,1,0);
    b(M,.622,-.189,.654,.044,.013,nickel,0);
  }
  if(l>=3){
    b(1.15,.838,-.455,.345,.382,.464,coat,1,.019);
    b(1.15,.833,-.219,.272,.274,.022,"panel:4e655e",1,0,true);
    b(1.15,.877,-.202,.155,.052,.018,iron,0);
  }
  if(l>=4){
    b(1.515,.838,-.455,.388,.382,.464,vent);
    for(const y of [.698,.994])b(1.515,y,-.455,.407,.06,.498,teal);
    for(let i=0;i<4;i++)b(1.51,.747+i*.062,-.226,.366,.019,.056,steel,0);
  }
  if(l>=5){
    b(M,1.053,-.46,.828,.103,.526,teal,1,.016);
    b(M,1.055,-.194,.566,.049,.014,"steel:d9d2c4@marks",0);
  }
  if(l>=6){
    b(M,1.257,-.46,.373,.332,.372,iron,1,.017);
    b(M,1.257,-.27,.272,.202,.02,orange,0);
  }
  if(l>=7){
    k.cyl(.246,.38,[M,1.537,-.46],orange,F,12,0);
    k.cyl(.209,.031,[M,1.537,-.255],iron,F,12,0,1);
  }
  if(l>=8){
    k.cyl(.174,.086,[M,1.537,-.237],coat,F,12);
    k.box([.023,.165,.013],[M-.04,1.579,-.192],"paint:263748",[0,0,42],0,1);
    k.cyl(.031,.025,[M,1.537,-.189],iron,F,8,0,1);
    for(const a of [-110,-66,-22,22,66,110]){
      const f=a*tau/360;
      k.box([.012,.033,.007],[M-.135*Math.sin(f),1.537+.135*Math.cos(f),-.193],a< -80?orange:iron,[0,0,a],0,0);
    }
  }
  if(l>=9)for(const x of [1.044,1.618]){
    b(x,1.358,-.46,.147,.525,.231,teal);
    b(x,1.556,-.46,.17,.078,.269,nickel,0);
  }
  if(l>=10){
    b(M,1.813,-.46,.699,.102,.48,coat,1,0);
    b(M,1.866,-.46,.452,.087,.362,vent);
    b(M,1.808,-.218,.451,.057,.012,teal,0);
  }
}

// Intersect retained triangles with exact half-spaces of the bevelled boxes
// and polygonal turned parts. AABB-only tests miss gaps around small collars.
function planes(part){
  const {p,index}=part,ps=[];
  for(let j=0;j<index.length;j+=3){
    const a=p[index[j]],n=unit(cross(sub(p[index[j+1]],a),sub(p[index[j+2]],a)));
    const h=dot(n,a);
    if(!ps.some(([v,u])=>dot(n,v)>.999999999&&Math.abs(h-u)<1e-7))ps.push([n,h]);
  }
  return ps;
}
function linked(item,target){
  const [lo,hi]=item.box,eps=.000012;
  function hit(points){
    for(let i=0;i<3;i++)if(points.every(a=>a[i]<lo[i]-eps)||points.every(a=>a[i]>hi[i]+eps))return false;
    for(const [n,h] of item.planes){
      const out=[];
      let a=points[points.length-1],da=dot(a,n)-h-eps;
      for(const b of points){
        const db=dot(b,n)-h-eps;
        if((da>0)!==(db>0))out.push(add(a,mul(sub(b,a),da/(da-db))));
        if(db<=0)out.push(b);
        a=b;da=db;
      }
      if(!out.length)return false;
      points=out;
    }
    return true;
  }
  const {index,p}=target;
  for(let j=0;j<index.length;j+=3){
    const a=p[index[j]],b=p[index[j+1]],c=p[index[j+2]];
    if(hit([a,b,c]))return true;
  }
  return false;
}
function checkFixings(stock,k){
  const all=k.items.map(part=>({...part,box:bounds(part.p),planes:planes(part)}));
  const done=new Set();
  for(const a of all)if(stock.some(s=>linked(a,s)))done.add(a);
  let n=-1;
  while(n!==done.size){
    n=done.size;
    for(const a of all)if(!done.has(a))for(const b of done)if(linked(a,b)||linked(b,a)){done.add(a);break}
  }
  return all.filter(a=>!done.has(a)).map(a=>a.pos.map(x=>Math.round(x*1000)));
}
function testMounts(lib,draw,spec){
  const seen=new Map();
  for(const [lod,tail] of ["","Low","Far"].entries()){
    const mount=staticPart(lib,spec,lod,tail);
    for(let i=spec.first;i<=spec.last;i++){
      const k=new Fittings(lod);draw(k,i);
      for(const pos of checkFixings(mount,k)){
        const name=(tail||"High")+" "+pos.join(" ");
        if(!seen.has(name))seen.set(name,[]);
        seen.get(name).push(i);
      }
    }
  }
  return Object.fromEntries(seen);
}

const specifications={"baler":{"name":"baler","part":"Body","first":1,"last":10,"bounds":[[[-0.53,2.86,-0.2],[0.53,4.02,0.2]],[[1.04,0.76,-0.406],[1.41,1.13,0.16]]],"remove":[1156,396,180]},"recycler":{"name":"recycler","part":"Body","first":1,"last":12,"bounds":[[[1.04,0.388,-0.08],[1.67,0.85,0.44]]],"remove":[696,144,0]},"bench":{"name":"workbench","part":"Upper","first":3,"last":4,"bounds":[[[-0.42,1.11,-0.42],[0.969,1.68,-0.26]],[[-1.11,0.94,-0.45],[-0.99,1.88,-0.33]],[[0.99,0.94,-0.45],[1.11,1.88,-0.33]],[[0.418,1.92,-0.361],[0.68,2.065,-0.331]]],"remove":[1732,0,0],"shelf":true,"restore":536},"conveyor":{"name":"conveyor","part":"Pad","first":1,"last":10,"bounds":[[[1.219,0.09,-0.64],[1.795,0.51,-0.22]],[[0.899,0.129,-0.263],[1.522,0.474,-0.15]]],"remove":[870,192,32]}};
const drawings={baler,recycler,bench,conveyor};
function assert(ok,where){if(!ok)throw Error(where);}
function survey(id,stock,out){
  const spec=specifications[id];
  const count=surfaces=>surfaces.reduce((t,s)=>t+s.index.length/3,0);
  const seen=new Set();
  const stats=[];
  const previous={};
  for(let level=spec.first;level<=spec.last;level++){
    const part=spec.shelf?(level===3?"Desk":"Requests"):spec.part+"L"+String(level).padStart(2,"0");
    const row=[];
    for(const [lod,tail] of ["","Low","Far"].entries()){
      const name=part+tail,sv=out[name],orig=stock[spec.part+tail];
      seen.add(name);
      const surfaces=sv.map(s=>s.material);
      assert(new Set(surfaces).size===surfaces.length && surfaces[0]==="Yard",name+" shell material");
      assert(orig.every(s=>surfaces.includes(s.material))&&sv.length===orig.length,name+" surfaces");
      for(const s of sv){
        assert(s.p.length===s.uv.length&&s.color.length===s.n.length&&s.color.length===s.p.length,name+" attributes");
        for(let i=0;i<s.p.length;i++){
          assert(Math.abs(Math.hypot(...s.n[i])-1)<.001&&s.p[i].every(Number.isFinite),name+" frame");
          assert(s.uv[i].every(x=>x>=0&&x<=1)&&s.color[i].every(x=>x>=0&&x<=1),name+" coordinates");
        }
        if(s.material!=="Yard"){
          const ref=orig.find(q=>q.material===s.material);
          assert(s.index.length===ref.index.length&&s.index.every((v,j)=>s.p[v].every((x,i)=>
            Math.abs(x-ref.p[ref.index[j]][i])<.000011)),name+" live light moved");
        }
      }
      const p=sv[0].p,last=previous[tail]||orig.find(s=>s.material==="Yard").p;
      assert(p.length!==last.length||p.some((a,j)=>a.some((x,k)=>Math.abs(last[j][k]-x)>.00001)),name+" identical");
      previous[tail]=p;
      const motion={bench:["Body","Drawer","Lantern"],baler:["Head","Bars"],conveyor:["Disc"],recycler:["Drum","Drum"]};
      const side=motion[id].reduce((n,m)=>n+count(stock[m+tail]),0);
      // Two runs in the default belt test, excluded from the cropped Pad + Disc studies.
      const total=side+count(sv)+(id==="conveyor"?[4016,1424,312][lod]:0);
      row.push(total);
    }
    assert(row[0]<=9000&&row[2]<700&&row[1]/row[0]<=.36&&row[1]/row[0]>=.10,part+" cost "+row.join("/"));
    stats.push(row);
  }
  assert(seen.size+1===Object.keys(out).length&&out.MatFlags.length===4,id+" names");
  return stats;
}
function check(id,read){
  const spec=specifications[id],draw=drawings[id];
  const stock=unpack(spec.name,read(spec.name));
  const loose=testMounts(stock,draw,spec);
  assert(Object.keys(loose).length===0,"Loose fittings: "+JSON.stringify(loose));
  const built=refit(stock,spec,draw),actual=read(id+"_levels");
  const stats=survey(id,stock,unpack(id,actual));
  return {id,nodes:stats.length*3,stats,exact:built.length===actual.length&&built.every((a,i)=>a===actual[i])};
}

for(const id of Object.keys(drawings)){
  const result=check(id,key=>readFileSync("assets/yard/"+key+".glb"));
  console.log(result.id,result.nodes,"tiers x grades",result.stats);
  if(!result.exact){
    console.warn(id+" differs from the inspection bake. If regenerated by Python, check equivalent surfaces and grade counts.");
    if(process.argv.includes("--exact"))process.exitCode=1;
  }
}
