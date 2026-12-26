// Original geometry proofs, not gameplay captures. The left-hand shapes
// come from the project's existing CC0 Poly Haven mesh catalogue under
// art/vendor/polyhaven/models. They are not shipped in the new field pack.
import { readFileSync, writeFileSync } from "node:fs";
import { Piece, add, sub, mul, dot, cross, unit, up, each } from "./field_kit.mjs";
import { readField, render, png } from "./inspect.mjs";

// The old CC0 Poly Haven originals are already in the project. The full
// in-repo mesh is useful here, independently of the game's reduction pass.
// Only support the uncompressed, rigid nodes used by this catalogue.
function vendor(id,doc,bytes) {
  const mesh=new Piece(id,3);
  const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
  function values(ix) {
    const a=doc.accessors[ix],v=doc.bufferViews[a.bufferView];
    const width={SCALAR:1,VEC3:3}[a.type];
    const stride={5126:4,5125:4,5123:2,5121:1}[a.componentType];
    if(!width||!stride||a.sparse||v.buffer!==0) throw Error("Unsupported stream in "+id);
    const read=at=>a.componentType===5126?view.getFloat32(at,true):stride===4?
      view.getUint32(at,true):stride===2?view.getUint16(at,true):view.getUint8(at);
    const base=(v.byteOffset||0)+(a.byteOffset||0);
    return each(a.count,i=>{
      const start=base+i*(v.byteStride||width*stride);
      return width===1?read(start):each(width,k=>read(start+k*stride));
    });
  }
  function node(ix,parent) {
    const n=doc.nodes[ix],q=n.rotation||[0,0,0,1],r=q.slice(0,3);
    if(n.matrix||n.scale||n.skin!==undefined)throw Error("Non-rigid part in "+id);
    const xform=(v,d)=>{
      const t=mul(cross(r,v),2),p=add(v,add(mul(t,q[3]),cross(r,t)));
      return parent(!d&&n.translation?add(p,n.translation):p,d);
    };
    if(n.mesh!==undefined) for(const prim of doc.meshes[n.mesh].primitives){
      if((prim.mode??4)!==4)throw Error("Not triangles");
      const off=mesh.p.length;
      for(const p of values(prim.attributes.POSITION))mesh.p.push(xform(p,false));
      for(const n of values(prim.attributes.NORMAL))mesh.n.push(unit(xform(n,true)));
      for(const i of values(prim.indices))mesh.index.push(off+i);
    }
    for(const child of n.children||[])node(child,xform);
  }
  for(const root of doc.scenes[doc.scene||0].nodes)node(root,v=>v);
  if(mesh.p.length!==mesh.n.length||!mesh.p.length)throw Error("Empty mesh "+id);
  const [lo,hi]=mesh.bounds(),pivot=mul(add(lo,hi),.5);
  pivot[1]=lo[1];
  mesh.p=mesh.p.map(p=>sub(p,pivot));
  return mesh;
}

// Neutral clay on both sides. Keep full-scale silhouettes, strip the
// transfer overlays and light each pair at the same angle and scale.
function clay(m) {
  const tri=[];
  for(let j=0;j<m.index.length;j+=3) {
    if(m.uv.length && m.uv[m.index[j]][0]>0) continue;
    tri.push(m.index[j],m.index[j+1],m.index[j+2]);
  }
  m.index=tri;
  m.color=Array(m.p.length).fill([143,143,139,2]);
  m.wear=Array(m.p.length).fill([0,0]);
  m.uv=Array(m.p.length).fill([-1,-1]);
  return m;
}

function comparison(oldMeshes,newMeshes,angles,w=206,h=183) {
  const width=w*6,height=h*Math.ceil(oldMeshes.length/3),pixels=new Uint8Array(width*height*3);
  for(const [i,old] of oldMeshes.entries()) {
    const models=[clay(old),clay(newMeshes[i])];
    const dir=unit(angles[i]),u=unit(cross(up,dir)),v=cross(dir,u);
    let scale=Infinity;
    for(const m of models){
      const center=[0,m.bounds()[1][1]*.41,0];
      for(const vert of m.p) {
        const p=sub(vert,center);
        scale=Math.min(scale,w*.442/Math.abs(dot(p,u)),h*.396/Math.abs(dot(p,v)));
      }
    }
    for(let side=0;side<2;side++) {
      const pic=render(models[side],w,h,dir,{scale,samples:2});
      const x=(2*(i%3)+side)*w,y=Math.floor(i/3)*h;
      for(let j=0;j<h;j++) {
        const at=3*((y+j)*width+x);
        pixels.set(pic.subarray(j*w*3,(j+1)*w*3),at);
        if(side===1)pixels.fill(14,at+3*(w-4),at+w*3);
      }
    }
  }
  return [width,height,pixels];
}

export function compare(planet,ids,angles) {
  const old=ids.map(id=>{
    const base=new URL("../../../../art/vendor/polyhaven/models/"+id+"/",import.meta.url);
    const doc=JSON.parse(readFileSync(new URL(id+"_1k.gltf",base),"utf8"));
    if(doc.buffers.length!==1||doc.buffers[0].uri!==id+".bin")throw Error("Unexpected buffer for "+id);
    return vendor(id,doc,readFileSync(new URL(id+".bin",base)));
  });
  const glb=readFileSync(new URL("../"+planet+".glb",import.meta.url));
  const pack=readField(glb).filter(m=>m.near);
  if(pack.length!==old.length||pack.length!==angles.length)throw Error("Mismatched pairs");
  const raw=comparison(old,pack,angles);
  writeFileSync(new URL(planet+"_pairs.png",import.meta.url),png(...raw));
}
