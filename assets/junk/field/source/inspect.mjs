// Offline studio tool. Read the actual packed mesh rather than rebuilding it.
// The proof approximates lighting and markings for shape and shadow checks.
// Godot uses the project atlas and the deck salvage shader instead.
import { readFileSync, writeFileSync } from "node:fs";
import { deflateSync, crc32 } from "node:zlib";
import { Piece, add, sub, mul, dot, cross, unit, up, each } from "./field_kit.mjs";

export function readField(bytes) {
  const data=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
  const word=at=>data.getUint32(at,true);
  if (word(0)!==0x46546c67 || word(4)!==2 || word(8)!==bytes.length || word(16)!==0x4e4f534a)
    throw Error("Not a complete glTF 2 file");
  const count=word(12), offset=28+count;
  let body="";
  for(let i=20;i<20+count;i+=8192)body+=String.fromCharCode(...bytes.slice(i,Math.min(20+count,i+8192)));
  const gltf=JSON.parse(body);
  if (offset+word(offset-8)!==bytes.length || word(offset-4)!==0x004e4942 ||
      gltf.buffers.length!==1 || gltf.buffers[0].byteLength!==bytes.length-offset) throw Error("Invalid buffer size");
  function value(index) {
    const a=gltf.accessors[index], view=gltf.bufferViews[a.bufferView];
    const width={SCALAR:1,VEC2:2,VEC3:3,VEC4:4}[a.type];
    const n={5121:1,5123:2,5126:4}[a.componentType];
    if(view.byteOffset%4 || view.byteLength!==a.count*width*n ||
         view.byteOffset+view.byteLength>bytes.length-offset) throw Error("Out of range");
    let j=offset+view.byteOffset;
    const scalar=()=>{let v=n===4?data.getFloat32(j,true):n===2?data.getUint16(j,true):data.getUint8(j);
      j+=n; if(!Number.isFinite(v)) throw Error("Non-finite attribute");return v;};
    return each(a.count,()=>width===1?scalar():each(width,scalar));
  }
  return gltf.nodes.map(({name,mesh})=>{
    if(!name.match(/^[a-z0-9_]+_lod[0123]$/)||gltf.meshes[mesh].primitives.length!==1) throw Error("Bad node "+name);
    const m=new Piece(name.slice(0,-5),3-Number(name.at(-1)));
    const prim=gltf.meshes[mesh].primitives[0];
    if(prim.material!==0)throw Error("Expected one material");
    for(const [to,from] of Object.entries({p:"POSITION",n:"NORMAL",uv:"TEXCOORD_0",wear:"TEXCOORD_1",color:"COLOR_0"}))
      m[to]=value(prim.attributes[from]);
    m.index=value(prim.indices);
    return m;
  });
}

function checkMeshes(ms) {
  const result=[], problems=[];
  const refs={};
  for(let m of ms) {
    const id=m.id+"@"+m.q;
    const fail=(...why)=>problems.push([id,...why]);
    const [lo,hi]=m.bounds(), n=m.index.length/3,sz=sub(hi,lo);
    let mismatch=0, min=1, minarea=Infinity,signed=0;
    if(m.q===3) refs[m.id]=sz;
    if(n>[80,320,500,700][m.q] || !n || !Number.isInteger(n)) fail("budget",n);
    if(Math.max(...m.index)>=m.p.length || new Set(m.index).size!==m.p.length)fail("invalid index");
    if(![m.n,m.color,m.wear,m.uv].every(x=>x.length===m.p.length))fail("vertex streams");
    if(Math.abs(lo[1])+Math.abs(lo[0]+hi[0])+Math.abs(lo[2]+hi[2])>0.00005 ||
       Math.max(...sub(sz,refs[m.id]).map(Math.abs))>0.00005)fail("contact");
    for(let i=0;i<m.n.length;i++) {
      if(Math.abs(Math.hypot(...m.n[i])-1)>0.001 || Math.abs(m.p[i][1]-m.wear[i][1])>.00001 ||
          ![0,1,2,3,5,6,7].includes(m.color[i][3])) fail("invalid vertex",i);
    }
    const edge=new Map();
    for(let i=0;i<m.index.length;i+=3){
      const t=m.index.slice(i,i+3), pts=t.map(a=>m.p[a]),[a,b,c]=pts;
      const v=cross(sub(b,a),sub(c,a)), ar=Math.hypot(...v);
      minarea=Math.min(minarea,ar*.5); signed+=dot(a,cross(b,c))/6;
      if(ar<1e-10) {fail("degenerate",i/3);continue;}
      const align=dot(unit(v),unit(add(m.n[t[0]],add(m.n[t[1]],m.n[t[2]]))));
      if(align<0.05)mismatch++;
      min=Math.min(min,align);
      if(m.uv[t[0]][0]>0)continue;
      for(let j=0;j<3;j++){
        const e=pts[j].join(),f=pts[(j+1)%3].join(),k=e<f?e+"|"+f:f+"|"+e;
        edge.set(k,(edge.get(k)||0)+(e<f?1:-1));
      }
    }
    if(mismatch) fail("reversed",mismatch,min);
    const holes=[...edge.values()].filter(x=>x!==0);
    if(holes.length) fail("open edges",holes.length);
    if(!(signed>0))fail("volume");
    result.push([id,n,Math.round(signed*1000),+min.toFixed(3),+(minarea*1e6).toFixed(2)]);
  }
  return {result,problems};
}

function contacts(m,tolerance=0.00001) {
  const groups=new Map(), vertex=new Map(), ids=each(m.p.length,i=>i);
  const root=i=>ids[i]===i?i:(ids[i]=root(ids[i]));
  const join=(a,b)=>ids[root(a)]=root(b);
  for(let i=0;i<m.p.length;i++) {
    let key=m.p[i].join("|");
    if(vertex.has(key))join(i,vertex.get(key)); else vertex.set(key,i);
  }
  for(let i=0;i<m.index.length;i+=3){
    const [x,y,z]=m.index.slice(i,i+3);join(x,y);join(y,z);
  }
  for(let i=0;i<m.index.length;i+=3){
    const j=m.index[i],id=root(j);
    if(!groups.has(id))groups.set(id,{start:i/3,mark:m.uv[j][0]>=0,tri:[]});
    const pts=m.index.slice(i,i+3).map(x=>m.p[x]);
    groups.get(id).tri.push({pts,box:bounds(pts)});
  }
  function bounds(ps){
    return [each(3,j=>Math.min(...ps.map(p=>p[j]))),each(3,j=>Math.max(...ps.map(p=>p[j])))];
  }
  function overlap(a,b,d) {
    return a[0].every((x,k)=>x<=b[1][k]+d&&a[1][k]+d>=b[0][k]);
  }
  // Separating axes of two triangles. Contact includes a seam tolerance.
  function near(a,b,d) {
    if(!overlap(a.box,b.box,d))return false;
    const ea=a.pts.map((p,i)=>sub(p,a.pts[(i+1)%3])),eb=b.pts.map((p,i)=>sub(p,b.pts[(i+1)%3]));
    const na=cross(ea[0],ea[1]),nb=cross(eb[0],eb[1]);
    for(const v of [na,nb,...ea.map(x=>cross(na,x)),...eb.map(x=>cross(nb,x)),...ea.flatMap(x=>eb.map(y=>cross(x,y)))]){
      const x=a.pts.map(p=>dot(p,v)),y=b.pts.map(p=>dot(p,v)),dist=d*Math.hypot(...v);
      if(Math.min(...x)>Math.max(...y)+dist||Math.min(...y)>Math.max(...x)+dist)return false;
    }
    return true;
  }
  const ls=[...groups.values()];
  for(let a of ls)a.box=bounds(a.tri.flatMap(x=>x.pts));
  const start=ls.findIndex(a=>a.box[0][1]<1e-6);const connected=new Set([start]);
  for(const i of connected){
    const a=ls[i]; if(a.mark)continue;
    for(let j=0;j<ls.length;j++) {
      if(connected.has(j))continue;
      const b=ls[j],d=b.mark?.004:tolerance;
      if(overlap(a.box,b.box,d)&&a.tri.some(t=>b.tri.some(v=>near(t,v,d))))connected.add(j);
    }
  }
  return ls.filter((_,i)=>!connected.has(i)).map(a=>[a.start,a.tri.length,a.mark?'transfer':'part',mul(add(a.box[0],a.box[1]),500).map(Math.round)]);
}

// Flat panels drawn at identical depth are especially visible when panning
// past a tipped-over piece. Test intersection on their shared plane, allowing
// touching edges and float32 quantization. Opposing internal faces are fine.
function overlaps(m) {
  const faces=[], hits=[];
  for(let i=0;i<m.index.length;i+=3) {
    const tri=m.index.slice(i,i+3).map(j=>m.p[j]), [a,b,c]=tri;
    const n=unit(cross(sub(b,a),sub(c,a))), distance=dot(a,n);
    const axes=tri.map((p,j)=>unit(cross(n,sub(p,tri[(j+1)%3]))));
    for(let j=0;j<faces.length;j++) {
      const other=faces[j];
      if(dot(other.n,n)<.9999999 || other.tri.some(p=>Math.abs(dot(n,p)-distance)>2e-7)) continue;
      const separates=axis=>{
        const u=tri.map(p=>dot(axis,p)),v=other.tri.map(p=>dot(axis,p));
        return Math.min(Math.max(...u),Math.max(...v))-Math.max(Math.min(...u),Math.min(...v))<1e-6;
      };
      if(!axes.some(separates)&&!other.axes.some(separates)) hits.push([j,i/3]);
    }
    faces.push({n,tri,axes});
  }
  return hits;
}

// Each printed quadrilateral needs backing across its face. Trace a small
// grid along the negative normal, rather than testing only a single corner.
function backing(m) {
  const solids=[],labels=[],bad=[];
  for(let i=0;i<m.index.length;i+=3){
    const idx=m.index.slice(i,i+3),[a,b,c]=idx.map(j=>m.p[j]);
    if(m.uv[idx[0]][0]>0){
      const d=m.p[m.index[i+5]];
      labels.push([i/3,a,b,c,d,m.n[idx[0]]]);
      i+=3;
    } else solids.push([a,sub(b,a),sub(c,a)]);
  }
  for(const [k,a,b,c,d,n] of labels){
    const distances=[];
    const ray=mul(n,-1);
    for(let i=0;i<6;i++)for(let j=0;j<6;j++){
      const pt=add(a,add(mul(sub(b,a),(i+.5)/6),mul(sub(d,a),(j+.5)/6)));
      let best=Infinity;
      for(const [p,u,v] of solids){
        const h=cross(ray,v),det=dot(u,h);
        if(det<1e-11)continue;
        const s=sub(pt,p),l=dot(s,h)/det;
        if(l<0||l>1)continue;
        const q=cross(s,u),r=dot(ray,q)/det;
        if(r<0||r+l>1)continue;
        const dist=dot(v,q)/det;
        if(Math.abs(dist)<Math.abs(best)) best=dist;
      }
      distances.push(best);
    }
    const afloat=distances.filter(d=>d>.00401).length;
    const clipped=distances.filter(d=>d<.00009).length;
    if(afloat||clipped) bad.push([k,afloat,clipped,Math.max(...distances)*1000]);
  }
  return bad;
}

// Orthographic depth and shadow passes followed by a studio lighting pass.
export function render(m,width,height,direction=[0.5,0.45,1],options={}) {
  const smooth=options.samples||2,W=width*smooth,H=height*smooth;
  const view=unit(direction), light=unit(options.light||[-0.58,1,0.57]), side=unit(cross(up,view)), roof=cross(view,side);
  const mid=m.bounds()[1][1]*0.41, ctr=[0,mid,0];
  const loc=m.p.map(v=>sub(v,ctr));
  let halfX=0,halfY=0;
  for (const v of loc){halfX=Math.max(halfX,Math.abs(dot(v,side)));halfY=Math.max(halfY,Math.abs(dot(v,roof)))}
  let k=options.scale?smooth*options.scale:Math.min(W*.439/halfX,H*.401/halfY);
  const shiftX=W/2,shiftY=H*.49;
  const base=0.66*Math.hypot(...sub(m.bounds()[1],m.bounds()[0]));
  const sm=options.shadows||Math.max(380,Math.min(1024,W));
  function draw(f,r,t,size,w,h,x0,y0,cull) {
    const matrix=v=>[dot(v,r)*size+x0,y0-dot(v,t)*size,dot(v,f)];
    const screen=loc.map(matrix),z=new Float32Array(w*h).fill(-1e4);
    const face=new Int32Array(w*h).fill(-1),bary=new Float32Array(w*h*2);
    for(let j=0;j<m.index.length;j+=3){
      const a=screen[m.index[j]],b=screen[m.index[j+1]],c=screen[m.index[j+2]];
      const u=sub(b,a),v=sub(c,a),d=u[0]*v[1]-v[0]*u[1];
      if((d>0&&cull)||Math.abs(d)<1e-7)continue;
      const xl=Math.max(0,Math.floor(Math.min(a[0],b[0],c[0]))),xh=Math.min(w-1,Math.ceil(Math.max(a[0],b[0],c[0])));
      const yl=Math.max(0,Math.floor(Math.min(a[1],b[1],c[1]))),yh=Math.min(h-1,Math.ceil(Math.max(a[1],b[1],c[1])));
      for(let y=yl;y<=yh;y++)for(let x=xl;x<=xh;x++){
        const x1=x+.5-a[0],y1=y+.5-a[1],f1=(x1*v[1]-y1*v[0])/d,f2=(y1*u[0]-x1*u[1])/d;
        if(f1<0||f2<0||f1+f2>1)continue;
        const p=y*w+x,depth=a[2]+f1*u[2]+f2*v[2];
        if(depth>z[p]){z[p]=depth;face[p]=j;bary[p*2]=f1;bary[p*2+1]=f2}
      }
    }
    return {z,face,bary,matrix};
  }
  const lr=unit(cross(up,light)),lu=cross(light,lr);
  const key=draw(light,lr,lu,sm/(base*2),sm,sm,sm/2,sm/2,false);
  const shot=draw(view,side,roof,k,W,H,shiftX,shiftY,true);
  const rgb=new Float32Array(width*height*3);
  function clamp(a){return Math.min(1,Math.max(a,0))}
  function rand(i,j) {
    let q=Math.imul(i,1500450271)^Math.imul(j,589943);
    q=Math.imul(q^(q>>>15),0x2c1b3c6d);
    q=Math.imul(q^(q>>>12),0x297a2d39);
    return ((q^(q>>>15))>>>0)/4294967295;
  }
  function noise(x,y) {
    const i=Math.floor(x),j=Math.floor(y),a=x-i,b=y-j;
    return (1-b)*((1-a)*rand(i,j)+a*rand(i+1,j))+b*((1-a)*rand(i,j+1)+a*rand(i+1,j+1));
  }
  const taps=each(12,i=>[Math.cos(i*2.4),Math.sin(i*2.4),(i%3+1)/3]);
  const sky=unit([-.4,.65,-1]),half=unit(add(light,view));
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
    const p=y*W+x,f=shot.face[p],px=(x+.5-shiftX)/k,py=(shiftY-y-.5)/k;
    const depth=f<0?(-mid-roof[1]*py)/view[1]:shot.z[p];
    const pos=[0,1,2].map(i=>px*side[i]+py*roof[i]+depth*view[i]);
    const [sx,sy,sz]=key.matrix(pos);
    let hit=0;
    for(const [ex,ey,r] of taps){
      const rad=f<0?sm*.017:sm*.0032;
      const xx=Math.floor(sx+ex*rad*r),yy=Math.floor(sy+ey*rad*r);
      if(xx>=0&&xx<sm&&yy>=0&&yy<sm&&key.z[yy*sm+xx]>sz+base*(f<0?.007:.012))hit++;
    }
    const shadow=hit/taps.length;
    let occ=0;
    for(const [ex,ey,r] of taps){
      const rr=(f<0?.09:.047)*k*base*r;
      const xx=x+Math.round(ex*rr),yy=y+Math.round(ey*rr);
      if(xx<0||xx>=W||yy<0||yy>=H)continue;
      const dz=(shot.z[yy*W+xx]-depth)/base;
      if(dz>.008&&dz<.52)occ+=Math.min(1,(dz-.008)*38)/(1+dz*7);
    }
    occ/=taps.length;
    const out=3*(Math.floor(y/smooth)*width+Math.floor(x/smooth));
    if(f<0){
      let fx=x/W-.5,fy=y/H-.5;
      const bg=(60-29*fy-Math.hypot(fx,fy)*29+2*rand(x,y))*(1-.43*shadow-.57*occ);
      const spread=Math.exp(-6*(pos[0]**2+pos[2]**2)/(base*base));
      const shade=bg*(1-.34*spread);
      rgb[out]+=shade*.78;rgb[out+1]+=shade*.91;rgb[out+2]+=shade;
      continue;
    }
    const a=m.index[f],b=m.index[f+1],c=m.index[f+2],t=shot.bary[p*2],v=shot.bary[p*2+1];
    const interp=(buf,j)=>buf[a][j]*(1-v-t)+buf[b][j]*t+buf[c][j]*v;
    const normal=unit([interp(m.n,0),interp(m.n,1),interp(m.n,2)]),albedo=m.color[a].slice(),kind=albedo[3];
    const l=clamp(dot(light,normal)),rim=clamp(dot(sky,normal)),eye=clamp(dot(view,normal));
    const metal=kind===1||kind===3, gloss=kind===6;
    const u1=interp(m.uv,0),v1=interp(m.uv,1);
    let rough=kind===2||kind===7?.80:metal?.37:gloss?.25:.5;
    const xq=pos[0]+pos[2]*.29+.13,yq=pos[1]-pos[2]*.83-.23;
    const grain=(noise(xq*380,yq*380)-.5);
    const stain=noise(xq*18,yq*18)*.35+noise(xq*72,yq*72)*.31+noise(xq*5,yq*5)*.34+grain*.25;
    const edge=interp(m.wear,0);
    const fade=clamp((stain+edge*.14-.685)*6.5);
    if(u1>0) {
      const tile=Math.floor(u1*4)+4*Math.floor(v1*3),u=(u1*4)%1,vv=(v1*3)%1;
      const a=Math.abs(u-.5),b=Math.abs(vv-.5),r=Math.hypot(a,b);
      let tint=null;
      if(tile===10)tint=a<.46&&b<.46&&vv*6%1<.58?[14,17,18]:[65,66,60];
      if(tile===11)tint=a<.46&&b<.43&&((u+vv*.4)*4%1)<.5?[193,132,42]:[43,43,35];
      if(tile===2||tile===3||tile===0)tint=r>.47?null:r>.42?[158,151,127]:r>.37?[40,42,44]:
        tile===2?(Math.abs(u-vv)<.022?[151,46,27]:[230,203,150]):tile===3?(Math.abs(u-.5)<.085?[77,60,45]:[168,164,149]):[33,31,30];
      if(tile===9)tint=vv<.25?[164,69,31]:(a<.4&&b<.34&&vv*9%1<.37?[69,57,42]:[207,192,151]);
      if(tint)for(let c=0;c<3;c++)albedo[c]=tint[c];
    }
    const rise=clamp((pos[1]+mid)/.14);
    const spec=clamp((dot(normal,half)+.008*grain));
    const glint=(metal?93:gloss?145:39)*Math.pow(spec,2.1/(rough*rough))*(1-.86*shadow)
      +(metal?56:gloss?72:29)*Math.pow(1-eye,3)+rim*rim*(gloss?40:14);
    const wear=(kind===0||kind===1)?fade*.68:0;
    const shade=(.83+.22*stain+.095*grain+((kind===7?Math.sin(560*yq+noise(xq*5,yq*4)*12)*.06:0)))*(.79+.21*rise)*(1-.70*occ);
    for(let ch=0;ch<3;ch++){
      const basecol=albedo[ch]*(1-wear)+[116,68,43][ch]*wear;
      const diffuse=(.52+.06*ch)+l*(1-shadow*.82)*(1.13-.115*ch)+rim*(.23+.17*ch);
      const linear=(basecol*diffuse+glint)*shade;
      rgb[out+ch]+=linear<=216?linear:216+39*(1-Math.exp((216-linear)/39));
    }
  }
  return Uint8Array.from(rgb,x=>Math.round(x/(smooth*smooth)));
}

// Node 22.2+ provides PNG's CRC and zlib stream. No external dependencies.
export function png(width,height,rgb) {
  const u32=val=>{const b=Buffer.alloc(4); b.writeUInt32BE(val); return b;};
  const chunk=(tag,payload)=>{
    const body=Buffer.concat([Buffer.from(tag),payload]);
    return Buffer.concat([u32(payload.length),body,u32(crc32(body))]);
  };
  const stride=width*3,raw=Buffer.alloc((stride+1)*height);
  for(let j=0;j<height;j++)
    raw.set(rgb.subarray(j*stride,(j+1)*stride),j*(stride+1)+1);
  const info=Buffer.concat([u32(width),u32(height),Buffer.from([8,2,0,0,0])]);
  return Buffer.concat([
    Buffer.from([137,80,78,71,13,10,26,10]),chunk("IHDR",info),
    chunk("IDAT",deflateSync(raw,{level:9})),chunk("IEND",Buffer.alloc(0))
  ]);
}

function sheet(meshes,angles,width,height) {
  const cols=3,W=width*cols,H=height*Math.ceil(meshes.length/cols);
  const pixels=new Uint8Array(W*H*3);
  meshes.forEach((m,i)=>{
    const cell=render(m,width,height,angles[i]);
    const x=i%cols*width,y=Math.floor(i/cols)*height;
    for(let j=0;j<height;j++)
      pixels.set(cell.subarray(j*width*3,(j+1)*width*3),3*((y+j)*W+x));
  });
  return png(W,H,pixels);
}

export function inspect(planet,angles) {
  const meshes=readField(readFileSync(new URL("../"+planet+".glb",import.meta.url)));
  if(meshes.length!==4*angles.length || !meshes.length) throw Error("Missing piece or LOD");
  const {result,problems}=checkMeshes(meshes);
  for(const [i,m] of meshes.entries()) {
    if(m.q!==3-i%4 || m.id!==meshes[i-i%4].id || !m.id.startsWith(planet+"_"))
      throw Error("Unexpected grade order for "+m.id);
    for(const check of [contacts,overlaps,backing]){
      const failures=check(m);
      if(failures.length)problems.push([m.id,m.q,check.name,failures]);
    }
  }
  console.log("mesh@grade / tris / signed litres / min normal agreement / smallest face (mm²)");
  console.table(result);
  if(problems.length)throw Error(JSON.stringify(problems));
  for(const [q,w,h,suffix] of [[3,440,330,""],[1,336,252,"_low"]]){
    const set=meshes.filter(m=>m.q===q);
    writeFileSync(new URL(planet+suffix+".png",import.meta.url),sheet(set,angles,w,h));
  }
}
