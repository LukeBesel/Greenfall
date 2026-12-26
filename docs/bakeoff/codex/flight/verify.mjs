// Node 22.2+ from repo root. By default this reads both Blender outputs and
// compares them. No writes to the checkout. Optional --out <file> writes a GLB.
import {readFileSync,writeFileSync} from "node:fs";
import {execFileSync} from "node:child_process";
import {packed,fit} from "./fittings.mjs";
import {shipFrame,forward,unpack,add,sub,mul,dot,cross,unit,up,zero,tau,each,rot,bounds} from "./deck.mjs";
import {pathToFileURL} from "node:url";
const before="9f2018279b820a44adbdbfe22d712485d0aeb12e";
const path="art/models/shuttle/";
function stock(){
  return execFileSync("git",["show",before+":"+path+"shuttle.glb"],{maxBuffer:8*1024*1024});
}
export {stock};
// Blender-independent replay. Use the clean GLB exported by build_shuttle.py
// before this change. Recreate only the surface tails in flight_fittings.json.
// Original accessor bytes, names, slots, node order and rig stay together.
function jsonDoc(raw){
  const dv=new DataView(raw.buffer,raw.byteOffset,raw.length);
  const count=dv.getUint32(12,true);
  let str="";
  for(let i=20;i<count+20;i+=4096)str+=String.fromCharCode(...raw.subarray(i,Math.min(i+4096,count+20)));
  return JSON.parse(str);
}
function applyFit(raw,fit){
  const d=jsonDoc(raw),bin=raw.subarray(new DataView(raw.buffer,raw.byteOffset).getUint32(12,true)+28);
  const parts=new Map(d.nodes.map(node=>[node.name,node])),changed=new Map();
  let total=0;
  for(const m of d.meshes)for(const p of m.primitives)total+=d.accessors[p.indices].count;
  if(total!==38538*3)throw Error("Pass the 38538 triangle factory source exactly once");
  for(const [name,rows] of Object.entries(fit)){
    const node=parts.get(name),mesh=d.meshes[node.mesh];
    for(const [mat,id,wear,mm,faces] of rows){
      const pr=mesh.primitives.find(p=>d.materials[p.material].name===mat);
      if(!pr||mat==="decal")throw Error("Slot "+name+" "+mat);
      const {POSITION:P,NORMAL:N,COLOR_0:C}=pr.attributes,I=pr.indices;
      if(!changed.has(P))for(const j of [P,N,C,I])changed.set(j,[]);
      const pp=changed.get(P),nn=changed.get(N),cc=changed.get(C),ii=changed.get(I);
      const points=mm.map(p=>p.map(x=>x/1000));
      for(const face of faces){
        const [a,b,c]=face.map(i=>points[i]),normal=cross(sub(b,a),sub(c,a));
        const len=Math.sqrt(dot(normal,normal));
        if(!(len>1e-9))throw Error("Thin facet "+name+" "+id);
        const n=normal.map(x=>x/len);
        const rgba=[n[1]<-.35?154:n[1]<.35?211:238,Math.abs(n[1])<.95?62:12,n[1]<0?26:5,wear];
        for(const v of face){
          ii.push(d.accessors[P].count+pp.length/3);
          const q=sub(points[v],node.translation).map(Math.fround);
          pp.push(...q);nn.push(...n);cc.push(...rgba);
          const acc=d.accessors[P];
          for(let j=0;j<3;j++){acc.min[j]=Math.min(acc.min[j],q[j]);acc.max[j]=Math.max(acc.max[j],q[j])}
        }
      }
    }
  }
  const spans=[];let size=0;
  if(d.bufferViews.length!==d.accessors.length)throw Error("Unexpected interleaving");
  for(const [i,a] of d.accessors.entries()){
    if(a.bufferView!==i||a.byteOffset)throw Error("Unexpected storage");
    const v=d.bufferViews[i],off=v.byteOffset;
    spans.push(bin.subarray(off,off+v.byteLength));v.byteOffset=size;
    if(changed.has(i)){
      const ar=changed.get(i),width={SCALAR:1,VEC3:3,VEC4:4}[a.type];
      const data=new ({5126:Float32Array,5121:Uint8Array,5125:Uint32Array})[a.componentType](ar);
      a.count+=ar.length/width;v.byteLength+=data.byteLength;
      spans.push(new Uint8Array(data.buffer));
    }
    size+=v.byteLength;
    if(size%4)throw Error("alignment");
  }
  d.buffers[0].byteLength=size;
  d.asset.generator="build_shuttle.py + flight_fittings.json";
  let s=JSON.stringify(d);
  while(s.length%4)s+=" ";
  const out=new Uint8Array(28+s.length+size);
  new Uint32Array(out.buffer,0,5).set([0x46546c67,2,out.length,s.length,0x4e4f534a]);
  for(let j=0;j<s.length;j++)out[j+20]=s.charCodeAt(j);
  new Uint32Array(out.buffer,s.length+20,2).set([size,0x004e4942]);
  let offset=s.length+28;for(const b of spans){out.set(b,offset);offset+=b.length}
  if(offset!==out.length)throw Error("Size");
  return out;
}
// Face-by-face attachment graph. AABB is just the broad phase. Use finite
// segment/triangle crossings so neither mirrored hulls nor air gaps count.
function triMesh(p,index){
  const faces=[];
  for(let j=0;j<index.length;j+=3){
    const tr=[p[index[j]],p[index[j+1]],p[index[j+2]]];
    faces.push({tr,box:bounds(tr)});
  }
  return {p,faces,box:bounds(p)};
}
function crosses([l,u],[a,b]){
  return l[0]<=b[0]&&l[1]<=b[1]&&l[2]<=b[2]&&u[0]>=a[0]&&u[1]>=a[1]&&u[2]>=a[2];
}
function hitTri(a,b,[p,q,r]){
  const d=sub(b,a),e=sub(q,p),f=sub(r,p),h=cross(d,f),det=dot(e,h);
  if(Math.abs(det)<1e-15)return false;
  const s=sub(a,p),u=dot(s,h)/det;
  if(u< -1e-8||u>1.00000001)return false;
  const j=cross(s,e),v=dot(d,j)/det;
  if(v< -1e-8||u+v>1.00000001)return false;
  const t=dot(f,j)/det;return t>=-1e-8&&t<=1.00000001;
}
function contact(a,b){
  if(!crosses(a.box,b.box))return false;
  for(const f of a.faces){
    if(!crosses(f.box,b.box))continue;
    for(const g of b.faces){
      if(!crosses(f.box,g.box))continue;
      for(let i=0;i<3;i++)if(hitTri(f.tr[i],f.tr[(i+1)%3],g.tr)||hitTri(g.tr[i],g.tr[(i+1)%3],f.tr))return true;
    }
  }
  return false;
}
function foldTip(p,t){
  const origin=t===1?2.15:t<6?2.7:4.3,a=[.16774353354224,-.06895180394754,-.983416369442335];
  const w=Math.max(0,Math.min(1,(p[0]-origin)/.25)),r=.79183062614694*w;
  const u=[origin,1,0],v=sub(p,u);
  const q=add(u,add(add(mul(v,Math.cos(r)),mul(cross(a,v),Math.sin(r))),mul(a,dot(a,v)*(1-Math.cos(r)))));
  q[1]+=.012*Math.sin(23*p[2])*(1-Math.abs(2*w-1));return q;
}
function hardware(lib,points,fit,crushed=false){
  const errors=[],results={};
  for(const [name,rows] of Object.entries(fit)){
    const parent=name==="eng_a"||name==="eng_b"?"hull_rear":name;
    if(crushed&&!name.startsWith("wing"))continue;
    const pose=p=>crushed?foldTip(p,name==="wing_big"?6:2):p;
    const stock=lib[parent].map(s=>({...triMesh(s.p.map(p=>pose(add(p,points.pivots[parent]||zero))),s.index),mat:s.material}));
    const list=rows.map(([mat,label,wear,mm,faces],i)=>{
      const p=mm.map(v=>pose(v.map(x=>x/1000))),edges=new Set();
      let vol=0;
      for(const ids of faces){
        const [a,b,c]=ids.map(j=>p[j]);
        vol+=dot(a,cross(b,c));
        for(let k=0;k<3;k++){
          const u=ids[k],v=ids[(k+1)%3];
          if(edges.has(u+" "+v))errors.push("duplicate half-edge "+label);
          edges.add(u+" "+v);
        }
      }
      if(!(vol>0)||[...edges].some(e=>!edges.has(e.split(" ").reverse().join(" "))))errors.push("orientation "+label);
      return {...triMesh(p,faces.flat()),name,mat,label,i};
    });
    if(!crushed)for(const a of list)for(const b of [...stock,...list.slice(0,a.i)]){
      if(overlay(a,b))errors.push(["coplanar",name,a.label,b.label||b.mat]);
    }
    const connected=new Set();
    for(const a of list)for(const target of stock)if(contact(a,target)){
      if(["decal","glass","vault_glass","lamp"].includes(target.mat))errors.push([name,a.label,target.mat]);
      else connected.add(a);
    }
    let last=-1;
    while(last!==connected.size){
      last=connected.size;
      for(const a of list)if(!connected.has(a)&&[...connected].some(b=>contact(a,b)))connected.add(a);
    }
    for(const a of list)if(!connected.has(a))errors.push([name,a.i,a.label,...a.box.map(v=>v.map(n=>Math.round(n*1000)))]);
    results[name]=[connected.size,list.length];
  }
  return {results,errors};
}
// Coplanar positive-area overlap between different pieces. Ignore shared
// edges and use all six in-plane separating axes, including slanted panels.
function overlay(a,b){
  if(!crosses(a.box,b.box))return false;
  for(const f of a.faces){
    if(!crosses(f.box,b.box))continue;
    const [o,u,v]=f.tr,n=unit(cross(sub(u,o),sub(v,o)));
    for(const g of b.faces){
      if(!crosses(f.box,g.box)||g.tr.some(p=>Math.abs(dot(n,sub(p,o)))>1e-7))continue;
      let overlaps=true;
      for(const t of [f.tr,g.tr])for(let i=0;i<3;i++){
        const axis=unit(cross(n,sub(t[(i+1)%3],t[i])));
        const X=f.tr.map(p=>dot(p,axis)),Y=g.tr.map(p=>dot(p,axis));
        if(Math.min(Math.max(...X),Math.max(...Y))-Math.max(Math.min(...X),Math.min(...Y))<1e-6){overlaps=false;break}
      }
      if(overlaps)return true;
    }
  }
  return false;
}
function audit(raw,now,pts,fit){
  const fail=message=>{throw Error(message)};
  const expect=(ok,message)=>{if(!ok)fail(message)};
  const a=jsonDoc(raw),b=jsonDoc(now),base=unpack("before",raw),built=unpack("after",now);
  const read=(buf,d,i)=>{
    const v=d.bufferViews[d.accessors[i].bufferView],start=buf.byteLength-d.buffers[0].byteLength+v.byteOffset;
    return buf.subarray(start,start+v.byteLength);
  };
  for(const key of ["nodes","meshes","materials","scenes"])
    expect(JSON.stringify(a[key])===JSON.stringify(b[key]),"Rig changed: "+key);
  expect(a.accessors.length===b.accessors.length,"Additional streams");
  for(const i of a.accessors.keys()){
    const was=read(raw,a,i),is=read(now,b,i);
    for(let j=0;j<was.length;j++)if(was[j]!==is[j])fail("Original data changed "+i);
  }
  for(const [name,piv] of Object.entries(pts.pivots)){
    const node=b.nodes.find(n=>n.name===name);
    expect(node&&Math.hypot(...sub(piv,node.translation))<1e-7,"Moved pivot "+name);
  }
  const count=parts=>parts.reduce((n,p)=>n+p.index.length/3,0);
  const info={nodes:b.nodes.length,slots:b.materials.length,surfaces:b.meshes.reduce((n,m)=>n+m.primitives.length,0),
    streams:b.accessors.length,triangles:count(Object.values(built).flat()),before:[],after:[],pivots:Object.keys(pts.pivots).length};
  expect(info.triangles<57807,"Whole-library budget");
  for(let t=1;t<=7;t++){
    const parts=shipFrame(t,pts),mounted=lib=>parts.flatMap(([name])=>lib[name]);
    const n=count(mounted(built));
    info.before.push(count(mounted(base)));info.after.push(n);
    const minY=Math.min(...parts.map(([name,pos])=>Math.min(...built[name].map(s=>Math.min(...s.p.map(p=>p[1]+pos[1]))))));
    expect(Math.abs(minY)<1e-5,"Stance "+t);
    expect(n<=1.45*info.before.at(-1),"Installed budget "+t);
  }
  for(const {part,pos,r,bell} of pts.nozzles){
    const pk=pts.pivots[bell],tip=sub(pos,pk);
    const rim=built[bell].flatMap(s=>s.p).map(v=>sub(v,tip));
    expect(rim.some(v=>Math.abs(v[2])<.000001&&Math.abs(Math.hypot(v[0],v[1])-r)<.000001),"Nozzle "+part);
  }
  for(const name of ["canopy_a","canopy_b"]){
    const pt=pts.pivots[name];
    expect(Math.hypot(...sub(pt,pts["canopy_hinge_"+name.at(-1)]))<1e-6,"Canopy "+name);
  }
  for(const [name,feet] of Object.entries(pts.feet)){
    const p=pts.pivots[name],pads=built[name+"_foot"].flatMap(s=>s.p).map(v=>add(v,p));
    for(const foot of feet)expect(pads.some(v=>Math.abs(v[1])<1e-5&&Math.hypot(...sub(v,foot))<.24),"Foot "+name);
  }
  for(const [name,rows] of Object.entries(fit))for(const [mat,id,wear] of rows){
    if(mat==="steel"&&!name.startsWith("eng_"))expect(wear<=68,"Hot steel "+id);
  }
  info.nozzles=pts.nozzles.length;
  for(const crushed of [false,true]){
    const r=hardware(base,pts,fit,crushed);
    expect(!r.errors.length,JSON.stringify(r.errors));
    info[crushed?"bentWingParts":"parts"]=Object.values(r.results).reduce((acc,v)=>acc+v[0],0);
  }
  info.poses=clearMotion(built,pts,fit);
  return info;
}
// Sample the actual GLB geometry of every hinged door, folding skid,
// landing leg, piston and swivelling nozzle against this new hardware.
function clearMotion(built,pts,fit){
  let poses=0;
  for(const t of [1,2,3,4,5,6,7]){
    const frame=shipFrame(t,pts);
    const added=[];
    for(const [name] of frame)for(const [mat,label,w,q,idx] of (fit[name]||[])){
      const shift=forward.has(name)&&t>=5?pts.mid:0;
      added.push({...triMesh(q.map(([x,y,z])=>[x/1000,y/1000,z/1000+shift]),idx.flat()),name,label});
    }
    for(const [name,at] of frame){
      const leg=name.replace(/_foot$/,""),fold=pts.fold[leg],bell=name.includes("_bell_"),door=name.startsWith("canopy_");
      if(!fold&&!bell&&!door)continue;
      const items=added.filter(a=>a.name!==name);
      const pivot=add(at,[0,name!==leg?0:.035,0]),deg=180/Math.PI;
      const points=[],indices=[];
      for(const s of built[name]){
        const offset=points.length;
        for(const i of s.index)indices.push(i+offset);
        points.push(...s.p);
      }
      for(let j=0;j<=20;j++)for(const side of (door||fold&&leg===name?[1]:[-1,1])){
        const k=j/20,ax=door?-.95*k:bell?-.312+.324*k:fold[0]==="x"?fold[1]*k:0;
        const angles=mul([ax,bell ? .01*side:0,fold&&fold[0]==="z"?fold[1]*k:0],deg);
        const offset=name!==leg?[0,side<0?-.03:.085,0]:zero;
        const p=points.map(v=>add(pivot,rot(add(v,offset),angles))),box=bounds(p);
        const candidates=items.filter(a=>crosses(a.box,box));
        if(candidates.length){
          const target=triMesh(p,indices);
          for(const a of candidates)if(contact(a,target))throw Error([t,k,a.name,a.label,name].join(" "));
        }
        poses++;
      }
    }
  }
  return poses;
}

if(process.argv[1] && pathToFileURL(process.argv[1]).href===import.meta.url){
  const input=stock(),target=readFileSync(path+"shuttle.glb");
  const points=JSON.parse(readFileSync(path+"shuttle_points.json","utf8"));
  if(readFileSync(path+"flight_fittings.json","utf8")!==packed)throw Error("Regenerate flight_fittings.json first");
  const fresh=applyFit(input,fit);
  const results=audit(input,fresh,points,fit);
  if(process.argv[2]==="--out"&&process.argv[3]){
    writeFileSync(process.argv[3],fresh);
  }else if(!target.equals(fresh))throw Error("GLB differs from direct replay");
  console.log(JSON.stringify(results,null,2));
}
