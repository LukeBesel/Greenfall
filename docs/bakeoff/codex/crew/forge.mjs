// Original Greenfall crew workshop. Millimetres, Y up, looking down -Z.
// The stock, normal and ORM atlas is the same one used by Scoopie and Haul Bug.
// These parts mount at the working robot's real joints. Never centre a part.
import { writeFileSync } from "node:fs";

export const add = (a,b) => a.map((x,k) => x+b[k]);
export const sub = (a,b) => a.map((x,k) => x-b[k]);
export const mul = (a,k) => a.map(x => x*k);
export const dot = (a,b) => a.reduce((s,n,k) => s+n*b[k],0);
export const cross = ([a,b,c],[x,y,z]) => [b*z-c*y,c*x-a*z,a*y-b*x];
export const unit = a => {
  const d = Math.hypot(...a);
  if (d < 1e-7) throw Error("Zero length edge");
  return mul(a,1/d);
};
export const up = [0,1,0];
const rad = Math.PI/180;
const angle = (i,n) => 2*Math.PI*i/n;
export const each = (n,f) => Array.from({length:n},(_,i) => f(i));
export const ring = (n,f) => each(n,i => f(Math.cos(angle(i,n)),Math.sin(angle(i,n)),i));
export function spin([x,y,z],[a=0,b=0,c=0]=[]) {
  for (const r of [a,b,c]) {
    const co=Math.cos(r*rad), si=Math.sin(r*rad);
    [x,y,z]=[y*co-z*si,y*si+z*co,x];
  }
  return [x,y,z];
}

// Four by four, counted from the upper left of assets/helpers/crew_color.png.
// Names double as finish keys in the drawings. A second field is a linear tint.
export const stock = {
  zinc:0, iron:1, brass:2, slate:3, tyre:4, copper:5, stripe:6, enamel:7,
  brushed:8, hub:9, white:10, rubber:11, weave:12, grip:13, vent:14, amber:15
};
// The distant worker uses vertex colour alone. Correct for the far material's
// 0.85 albedo multiplier, so a rubber track never becomes a pale rectangle.
const distant=[
  [174,178,180],[104,101,97],[195,134,69],[55,62,70],
  [43,43,45],[185,110,65],[135,102,53],[225,219,202],
  [74,84,96],[78,77,76],[245,241,234],[30,31,34],
  [40,43,47],[61,65,73],[31,34,37],[215,132,51]
];
const bindings = ["Forge","paint","pale","glass","glow","heat","trim","hull","bottom","catch"];
const parse = name => {
  const [key,tint="ffffff"]=name.split(":");
  if (!Object.hasOwn(stock,key) && !bindings.includes(key)) throw Error("Missing finish "+name);
  if(!/^[a-f0-9]{6}$/i.test(tint)) throw Error(name);
  const tile=stock[key]??10, slot=Math.max(0,bindings.indexOf(key));
  return {tile,slot,rgb:each(3,i=>parseInt(tint.slice(i*2,i*2+2),16))};
};

// Keep each face in one padded cell. Orthogonal projection preserves aspect
// on rolled steel. Wheel hubs and labels intentionally fill their tile.
function grain(pts,tile) {
  const n=unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])));
  const x=Math.abs(n[0])>.72 ? [0,0,n[0]<0?1:-1] : [1,0,0];
  const y=unit(cross(n,x)), r=cross(y,n);
  const xy=pts.map(p=>[dot(p,r),dot(p,y)]);
  const limits=each(2,k=>[Math.min(...xy.map(v=>v[k])),Math.max(...xy.map(v=>v[k]))]);
  const width=limits.map(([a,b])=>Math.max(.001,b-a));
  const meter=Math.max(330,...width);
  return xy.map(p=>p.map((t,k)=>{
    const span=[6,9,13,14].includes(tile)?width[k]:meter;
    return .5+(k?-1:1)*(t-(limits[k][0]+limits[k][1])*.5)/span;
  }));
}

// A rectangle clipped at the corners, in bottom-face order in the XZ plane.
function rim(w,d,c=0) {
  const x=w/2, z=d/2;
  c=Math.min(c,x*0.94,z*0.94);
  if (!c) return [[-x,-z],[x,-z],[x,z],[-x,z]];
  return [[-x+c,-z],[x-c,-z],[x,-z+c],[x,z-c],[x-c,z],[-x+c,z],[-x,z-c],[-x,-z+c]];
}

export class Piece {
  constructor(id, detail) {
    this.id=id;
    this.q=detail;
    this.far=detail===0;
    this.low=detail===1;
    this.mid=detail>=1;
    this.near=detail===2;
    this.p=[]; this.n=[]; this.color=[]; this.uv=[]; this.slot=[]; this.index=[];
    this.toWorld=p=>p;
  }
  choose(...sizes) { return sizes[this.q]; }
  // Child fittings share the angle of the plate carrying them.
  at(center,angles,f) {
    const parent=this.toWorld;
    this.toWorld=p=>parent(add(center,spin(p,angles)));
    f();
    this.toWorld=parent;
  }
  face(loop,key,edge=0,uv=null,normals=null) {
    const pts=loop.map(this.toWorld), base=this.p.length;
    const n=unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])));
    const {tile,slot,rgb}=parse(key);
    const coords=uv||grain(loop,tile);
    for (const [i,p] of pts.entries()) {
      this.p.push(p); this.slot.push(slot);
      if (slot===0) {
        const ink=this.far?rgb.map((c,k)=>Math.round(c*Math.min(1,distant[tile][k]/217)**2.2)):rgb;
        this.color.push([...ink,255]);
      }
      else {
        const ao=Math.round(255*(.81+.19*Math.min(1,1+n[1])));
        const chip=Array.isArray(edge)?edge[i]:edge;
        this.color.push([ao,Math.round(255*Math.min(1,chip)),12,255]);
      }
      this.n.push(normals?unit(sub(this.toWorld(normals[i]),this.toWorld([0,0,0]))):n);
      const [s,t]=coords[i];
      this.uv.push([((tile%4)+.02+.96*s)/4,(Math.floor(tile/4)+.02+.96*t)/4]);
    }
    for (let i=2;i<pts.length;i++) {
      const tri=cross(sub(pts[i-1],pts[0]),sub(pts[i],pts[0]));
      if (dot(n,tri)<0.001) throw Error(this.id+" fold or zero triangle "+JSON.stringify(loop));
      this.index.push(base,base+i-1,base+i);
    }
  }
  // One band per pair of outlines. Bands can be stepped, dented or tapered.
  loft(rows,keys,cap,wear=0.16,rounded=false) {
    const n=rows[0].length;
    if (!rows.every(row=>row.length===n)) throw Error("Mismatched rims");
    const color=i=>Array.isArray(keys)?keys[i]:keys;
    for (let j=1;j<rows.length;j++) {
      const a=rows[j-1], b=rows[j];
      for (let i=0;i<n;i++) {
        const k=(i+1)%n;
        const pts=[a[i],b[i],b[k],a[k]];
        let normals=null;
        if (rounded) {
          // One normal per radial direction. Preserve hard lips and axial steps.
          const dy=b[i][1]-a[i][1];
          const dr=Math.hypot(b[i][0],b[i][2])-Math.hypot(a[i][0],a[i][2]);
          normals=pts.map(([x,,z])=>[dy*x/Math.hypot(x,z),-dr,dy*z/Math.hypot(x,z)]);
        }
        this.face(pts,color(j-1),Array.isArray(wear)?wear[j-1]:wear,null,normals);
      }
    }
    if (cap!==false) {
      this.face(rows[0],color(0),0.17);
      this.face([...rows.at(-1)].reverse(),cap||color(rows.length-2),0.12);
    }
  }
  // Stations are [height,width,depth,corner,x offset,z offset].
  shell(center,stations,keys,rot=[],cap=null,wear) {
    this.at(center,rot,()=>this.loft(stations.map(([h,w,d,c,x=0,z=0])=>
      rim(w,d,c).map(([a,b])=>[x+a,h,z+b])),keys,cap,wear));
  }
  box(center,[w,h,d],key,corner=0,rot=[]) {
    this.shell(center,[[-h/2,w,d,corner],[h/2,w,d,corner]],key,rot);
  }
  // Convex side profile in the XY plane. Gives sheet edges real thickness.
  plate(center,outline,depth,key,rot=[],wear=0.3) {
    let xy=outline;
    const area=xy.reduce((s,[x,y],i)=>s+x*xy[(i+1)%xy.length][1]-y*xy[(i+1)%xy.length][0],0);
    if (area>0) xy=[...xy].reverse();
    this.at(center,rot,()=>this.loft([-depth/2,depth/2].map(z=>xy.map(([x,y])=>[x,y,z])),key,null,wear));
  }
  // Turn a sealed profile. For a barrel rim, include its recessed lid as the last ring.
  turn(center,profile,sides,keys,rot=[],cap=null,wear=0.22) {
    this.at(center,rot,()=>this.loft(profile.map(([h,r])=>ring(sides,(x,z)=>[x*r,h,z*r])),keys,cap,wear,sides>6));
  }
  drum(center,r,h,sides,key,rot=[],cap=null) {
    this.turn(center,[[-h/2,r],[h/2,r]],sides,key,rot,cap);
  }
  // Transport the section along a wire. Close both ends, including buried ones.
  tube(path,r,sides,key,closed=false) {
    let side;
    const rows=path.map((p,i)=>{
      const prev=path[i-1]||(closed?path.at(-1):p);
      const next=path[i+1]||(closed?path[0]:p);
      const axis=unit(sub(next,prev));
      if (!side) side=Math.abs(axis[1])<0.9?up:[1,0,0];
      const other=unit(cross(side,axis));
      side=unit(cross(axis,other));
      return ring(sides,(u,v)=>add(p,add(mul(side,r*u),mul(other,r*v))));
    });
    if (closed) rows.push(rows[0]);
    this.loft(rows,key,closed?false:null,0.48);
  }
  beam(a,b,width,depth,key) {
    const d=sub(b,a), axis=unit(d);
    const w=mul(unit(cross(axis,Math.abs(axis[1])<0.98?up:[1,0,0])),width/2);
    const v=mul(unit(cross(w,axis)),depth/2);
    this.loft([a,b].map(p=>[sub(sub(p,w),v),sub(add(p,w),v),add(add(p,w),v),add(sub(p,w),v)]),key);
  }
  // An axle disc facing local +Z. Project the entire hub in one operation
  // so that the fasteners follow the turning wheel and keep a circular pitch.
  disc(p,r,n,key,rot=[]) {
    this.at(p,rot,()=>this.face(ring(n,(x,y)=>[r*x,r*y,0]),key));
  }
  // A convex face pressed out of a housing. Bottom and top rings in Y.
  pad(p,size,cut,lip,key,rot=[]) {
    const [x,y,z]=size;
    const c=this.near?cut:this.low?cut*.8:0;
    const a=Math.min(lip,y*.36,x*.21,z*.21);
    if(!this.near||!a)return this.box(p,size,key,c,rot);
    this.shell(p,[[-y*.5,x-2*a,z-2*a,c*.65],[-y*.5+a,x,z,c],
      [y*.5-a,x,z,c],[y*.5,x-2*a,z-2*a,c*.65]],key,rot,null,[.35,.09,.45]);
  }
  // Visible hardware and its mounting flange. The same small plate
  // uses the six-bolt tile in the middle mesh.
  hub(p,r,n,side=1) {
    const rot=[0,90*side,0];
    this.at(p,rot,()=>{
      const d=r*.2;
      if(this.near)this.turn([0,0,0],[[-d,r],[0,r],[d*.35,r*.91]],n,
        ["slate","zinc"],[90],"hub");
      else this.disc([0,0,0],r,n,"hub");
    });
  }
  bounds() {
    const axis=k=>this.p.map(p=>p[k]);
    return [each(3,k=>Math.min(...axis(k))),each(3,k=>Math.max(...axis(k)))];
  }
}

// One assembly may be split by finish. Each joint/finish pair always has
// exactly one surface and one middle counterpart. Far drops minor fittings.
export function build(id,builders) {
  const all=[];
  for(const [part,fn] of Object.entries(builders)){
    const slots=new Set();
    for(const q of [2,1,0]){
      const m=new Piece(id+"_"+part,q);
      fn(m);
      const used=[...new Set(m.slot)];
      for(const slot of used){
        const mat=bindings[slot];
        const name=m.id+"_"+mat.toLowerCase();
        const out=new Piece(name,q), remap=new Map();
        out.material=slot;
        for(const i of m.index) {
          if(m.slot[i]!==slot)continue;
          if(!remap.has(i)){
            remap.set(i,out.p.length);
            out.p.push(m.p[i].map(v=>Math.fround(v*.001)));
            out.n.push(m.n[i].map(Math.fround));
            out.uv.push(m.uv[i].map(Math.fround));
            out.color.push(m.color[i]);
          }
          out.index.push(remap.get(i));
        }
        if(q===2)slots.add(slot);
        else if(!slots.has(slot))throw Error(name+" exists only on Low or Far");
        if(!out.p.length||out.p.length>65534||out.index.length%3)throw Error(name);
        all.push(out);
      }
      if(q===1) for(const s of slots)
        if(!used.includes(s)) throw Error(id+"_"+part+" missing Low for "+bindings[s]);
    }
  }
  return all;
}

// GLB workshop library. The nodes stay at their joint origins. Only the
// mesh data enters the game. Godot supplies MikkTSpace tangents on import.
export function pack(items) {
  const views=[], accessors=[], chunks=[], meshes=[], nodes=[];
  let length=0;
  function chunk(values,type,width,format,range={},target=34962) {
    const data=new type(values);
    const bytes=new Uint8Array(data.buffer);
    const index=views.push({buffer:0,byteOffset:length,byteLength:bytes.length,target})-1;
    chunks.push([length,bytes]);
    length=(length+bytes.length+3)&~3;
    return accessors.push({bufferView:index,componentType:format,
      count:data.length/width,type:width===1?"SCALAR":"VEC"+width,...range})-1;
  }
  for (const m of items) {
    const name=m.id+["_far","_low","_high"][m.q];
    const [min,max]=m.bounds();
    const attributes={
      POSITION:chunk(m.p.flat(),Float32Array,3,5126,{min,max}),
      NORMAL:chunk(m.n.flat(),Float32Array,3,5126),
      COLOR_0:chunk(m.color.flat(),Uint8Array,4,5121,{normalized:true}),
      TEXCOORD_0:chunk(m.uv.flat(),Float32Array,2,5126)
    };
    const indices=chunk(m.index,Uint16Array,1,5123,{},34963);
    const mesh=meshes.push({name,primitives:[{attributes,indices,material:m.material}]})-1;
    nodes.push({name,mesh});
  }
  const doc={
    asset:{version:"2.0",generator:"Greenfall crew workshop"},
    scene:0,scenes:[{nodes:nodes.map((_,i)=>i)}],nodes,meshes,
    materials:bindings.map((name,i)=>i===0?{
      name,pbrMetallicRoughness:{baseColorTexture:{index:0},metallicRoughnessTexture:{index:2}},
      normalTexture:{index:1},occlusionTexture:{index:2}
    }:{name,pbrMetallicRoughness:{roughnessFactor:.5,metallicFactor:.25}}),
    images:["color","normal","orm"].map(x=>({uri:"crew_"+x+".png"})),
    textures:[0,1,2].map(source=>({source})),
    buffers:[{byteLength:length}],bufferViews:views,accessors
  };
  const json=JSON.stringify(doc);
  const jsize=(json.length+3)&~3;
  const out=new Uint8Array(28+jsize+length);
  const header=new DataView(out.buffer);
  function word(i,x) {header.setUint32(i,x,true);}
  word(0,0x46546c67); word(4,2); word(8,out.length);
  word(12,jsize); word(16,0x4e4f534a);
  out.fill(32,20,20+jsize);
  for(let i=0;i<json.length;i++) out[i+20]=json.charCodeAt(i);
  word(20+jsize,length); word(24+jsize,0x004e4942);
  for (const [at,data] of chunks) out.set(data,28+jsize+at);
  return out;
}

export function write(id,builders) {
  const rows=build(id,builders);
  const out=new URL("../../../../assets/helpers/"+id+".glb",import.meta.url);
  writeFileSync(out,pack(rows));
}
