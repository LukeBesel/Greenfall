// Greenfall field salvage. All workshop dimensions are in millimetres.
// Run a planet's .mjs with Node to rebuild its GLB. No packages or DCC required.
// LODs are hand-built. A foot, a cutout or a runner can matter more than a rivet.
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

export const finish = {p:0, m:1, r:2, c:3, a:5, g:6, w:7};
export const ink = {speaker:0, tape:1, dial:2, bolt:3, recycle:6, board:7, wood:8, tag:9, vents:10, caution:11};

function paint(key) {
  if (key.length!==7 || !(key[0] in finish) || !/^[a-f0-9]{6}$/i.test(key.slice(1)))
    throw Error("Unknown stock "+key);
  return [...each(3,i => parseInt(key.slice(1+2*i,3+2*i),16)),finish[key[0]]];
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
    this.mid=detail>=2;
    this.near=detail===3;
    this.p=[]; this.n=[]; this.color=[]; this.uv=[]; this.wear=[]; this.index=[];
    this.toWorld=p=>p;
    this.parts=[];
  }
  choose(...sizes) { return sizes[this.q]; }
  // Child fittings share the angle of the plate carrying them.
  at(center,angles,f) {
    const parent=this.toWorld;
    this.toWorld=p=>parent(add(center,spin(p,angles)));
    f();
    this.toWorld=parent;
  }
  section(name,f) {
    const start=this.index.length;
    f();
    this.parts.push([name,(this.index.length-start)/3]);
  }
  face(loop,key,edge=0,uv=null,normals=null) {
    const pts=loop.map(this.toWorld), base=this.p.length;
    const n=unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])));
    const tint=paint(key);
    for (const [i,p] of pts.entries()) {
      this.p.push(p); this.color.push(tint);
      this.n.push(normals?unit(sub(this.toWorld(normals[i]),this.toWorld([0,0,0]))):n);
      this.uv.push(uv?uv[i]:[-1,-1]);
      this.wear.push([Array.isArray(edge)?edge[i]:edge,0]);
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
  // Applied print on a real backing. Local +Z faces the player. -90 around X faces up.
  stamp(center,w,h,tile,key,rot=[]) {
    const uv=[[0,1],[1,1],[1,0],[0,0]].map(([u,v])=>
      [((tile%4)+0.016+0.968*u)/4,(Math.floor(tile/4)+0.016+0.968*v)/3]);
    this.at(center,rot,()=>this.face([[-w/2,-h/2,0],[w/2,-h/2,0],[w/2,h/2,0],[-w/2,h/2,0]],key,0,uv));
  }
  bounds() {
    const axis=k=>this.p.map(p=>p[k]);
    return [each(3,k=>Math.min(...axis(k))),each(3,k=>Math.max(...axis(k)))];
  }
  // Put the origin under the footprint. The ground solver uses both +/- Z
  // extents for pieces on their side. Reductions use the near mesh envelope.
  seat(size) {
    const [lo,hi]=this.bounds(), center=mul(add(lo,hi),0.5);
    center[1]=lo[1];
    const span=sub(hi,lo), scale=span.map((v,i)=>size?size[i]/v:1);
    if (scale.some(x=>!Number.isFinite(x)||x<0.62||x>1.65))
      throw Error(this.id+" missing support in grade "+this.q+" "+scale.join());
    this.p=this.p.map((v,i)=>{
      const p=sub(v,center).map((c,k)=>Math.fround(c*scale[k]*0.001));
      this.n[i]=unit(this.n[i].map((c,k)=>c/scale[k]));
      this.wear[i][1]=p[1];
      return p;
    });
    return span;
  }
}

export function models(builders) {
  const all=[];
  for (const [name,build] of Object.entries(builders)) {
    let envelope;
    for (const grade of [3,2,1,0]) {
      const m=new Piece(name,grade);
      build(m);
      const span=m.seat(envelope);
      if (!envelope) envelope=span;
      all.push(m);
    }
  }
  return all;
}

// A single GLB for a planet. Rows of objects help studio inspection in a DCC.
// Only mesh-local coordinates enter AssetLib. The nodes are never spawned.
// The same attribute layout as art/salvage_models.gd travels with each LOD:
// sRGB plus the finish byte, transfer atlas UVs, wear and height in UV2.
export function fieldGLB(items) {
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
  for (const [k,m] of items.entries()) {
    const name=m.id+"_lod"+(3-m.q);
    const triangles=m.index.length/3;
    if (triangles>[80,320,500,700][m.q] || !triangles)
      throw Error(name+" has "+triangles+" triangles");
    const [min,max]=m.bounds();
    const attributes={
      POSITION:chunk(m.p.flat(),Float32Array,3,5126,{min,max}),
      NORMAL:chunk(m.n.flat(),Float32Array,3,5126),
      COLOR_0:chunk(m.color.flat(),Uint8Array,4,5121,{normalized:true}),
      TEXCOORD_0:chunk(m.uv.flat(),Float32Array,2,5126),
      TEXCOORD_1:chunk(m.wear.flat(),Float32Array,2,5126)
    };
    const indices=chunk(m.index,Uint16Array,1,5123,{},34963);
    const mesh=meshes.push({name,primitives:[{attributes,indices,material:0}]})-1;
    nodes.push({name,mesh,translation:[Math.floor(k/4)*1.7,0,(3-m.q)*1.6]});
  }
  const doc={
    asset:{version:"2.0",generator:"Greenfall field salvage"},
    scene:0,scenes:[{nodes:nodes.map((_,i)=>i)}],nodes,meshes,
    materials:[{name:"Salvage",alphaMode:"OPAQUE",pbrMetallicRoughness:{
      baseColorFactor:[0.58,0.58,0.58,1],roughnessFactor:0.65,metallicFactor:0.23}}],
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
