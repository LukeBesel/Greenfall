// Reconstruct poses from the actual GLBs. Paint and glass response, expressions
// and lighting are studio approximations. The crew base colour is sampled
// directly from the shared game atlas.
import { readFileSync, writeFileSync } from "node:fs";
import { deflateSync, inflateSync, crc32 } from "node:zlib";
import { Piece, add, sub, mul, dot, cross, unit, up, each, spin, ring } from "./forge.mjs";

function decode(bytes,inflateSync){
  const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.length);
  const width=view.getUint32(16),height=view.getUint32(20);
  if(width!==2048||height!==2048||bytes[24]!==8||bytes[25]!==2||bytes[28]) throw Error("Expected crew RGB");
  const stream=new Uint8Array(bytes.length);
  let length=0;
  for(let i=8;i<bytes.length;){
    const n=view.getUint32(i);
    if(view.getUint32(i+4)===0x49444154){
      stream.set(bytes.subarray(i+8,i+8+n),length);
      length+=n;
    }
    i+=n+12;
  }
  const scan=inflateSync(stream.subarray(0,length));
  const rgb=new Uint8Array(width*height*3);
  let at=0;
  for(let y=0;y<height;y++){
    const mode=scan[at++];
    for(let x=0;x<width*3;x++){
      const i=y*width*3+x;
      const a=x>=3?rgb[i-3]:0,b=y?rgb[i-width*3]:0,c=x>=3&&y?rgb[i-width*3-3]:0;
      const da=Math.abs(b-c),db=Math.abs(a-c),dc=Math.abs(a+b-2*c);
      const paeth=da<=db&&da<=dc?a:db<=dc?b:c;
      const bias=mode===0?0:mode===1?a:mode===2?b:mode===3?(a+b)>>1:paeth;
      rgb[i]=scan[at++]+bias;
    }
  }
  return rgb;
}

export function atlas() {
  const img=new URL("../../../../assets/helpers/crew_color.png",import.meta.url);
  return decode(readFileSync(img),inflateSync);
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
    if(node.mesh===undefined)continue;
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

export function pose(files,palette,grade="high"){
  const m=new Piece("robot",2);
  m.wear=[];
  const paint={paint:[166,53,39],pale:[222,209,181],hull:[66,116,107],trim:[46,48,55],
    glass:[8,12,17],glow:[255,164,69],lamp:[255,225,172],heat:[206,99,36],
    bottom:[33,36,39],dark:[56,61,67],steel:[184,186,182],accent:[239,165,60],...palette};
  const frames=[];
  function frame(pos,angles=[],scl=[1,1,1],draw){
    frames.push([pos,angles,scl]);
    draw();
    frames.pop();
  }
  function transform(v,n=false){
    for(let i=frames.length-1;i>=0;i--){
      const [p,a,s]=frames[i];
      // Godot's default joint order is YXZ. Apply Z to the point first.
      const [pitch=0,yaw=0,roll=0]=a;
      v=spin(spin(spin(v.map((x,k)=>n?x/s[k]:x*s[k]),[0,0,roll]),[pitch]),[0,yaw]);
      if(!n)v=add(v,p);
    }
    return n?unit(v):v;
  }
  function emit(part,replace=""){
    const base=m.p.length,mat=replace||part.material;
    for(let i=0;i<part.p.length;i++){
      const point=transform(part.p[i]),norm=transform(part.n[i],true);
      m.p.push(point);m.n.push(norm);
      const atlas=mat==="Forge"&&part.uv;
      const color=mat==="solid"?part.color[i].slice(0,3).map(v=>255*Math.sqrt(v)):atlas?(part.color?.[i]||[1,1,1]).slice(0,3).map(x=>Math.sqrt(x)*255)
        :paint[mat]||[137,132,125];
      const kind=atlas?1:mat==="glass"?6:["lamp","glow","heat","tail"].includes(mat)?8:0;
      m.color.push([...color,kind]);m.uv.push(atlas?part.uv[i]:[-1,-1]);
      m.wear.push([part.color?.[i]?.[1]??.12,0]);
    }
    for(let i of part.index)m.index.push(i+base);
  }
  function addPart(key,replace=""){
    if(!files[key])throw Error("Unknown "+key);
    for(let part of files[key])emit(part,replace);
  }
  function group(key,at=[0,0,0],rot=[],scl=[1,1,1],replace={}){
    const sections=Object.keys(files).filter(k=>k.slice(0,k.lastIndexOf("_")).split("_").slice(0,-1).join("_")===key&&k.endsWith("_"+grade));
    if(!sections.length&&grade!=="far")throw Error("No parts for "+key);
    frame(at,rot,scl,()=>{
      for(let k of sections)addPart(k,replace[k.split("_").at(-2)]);
    });
  }
  function tool(mat,fn) {
    const shape=new Piece("ancillary",2);
    fn(shape);
    shape.p=shape.p.map(p=>mul(p,.001));
    emit(shape,mat);
  }
  // Underside bracket and eye shapes are still made by the game.
  function head(at,w,squash=.8,aerial=true){
    frame(at,[],[w,w,w],()=>{
      group("planet_helm_shell",[0,0,0],[],[1,squash,.86]);
      group("planet_helm_lens",[0,-.015,-.2],[],[.92,squash*.76,.62]);
      group("planet_helm_ears");
      group("planet_helm_seal",[0,0,0],[],[1,squash/.8,1]);
      group("planet_helm_light");
      if(aerial){
        tool("dark",p=>p.tube([[160,squash*460,80],[260,squash*460+340,200]],18,8,"iron"));
        tool("pale",p=>p.drum([300,squash*460+340,230],35,160,10,"brass",[0,0,-70]));
      }
      for(const s of [-1,1]){
        frame([s*.205,.02,-.478],[0,-s*22,0],[1,1,1],()=>{
          tool("glow",p=>p.tube(each(17,i=>{
            const t=(67.5+285*i/16)*Math.PI/180;
            return [s*110*Math.cos(t),110*Math.sin(t),0];
          }),30,6,"white"));
        });
      }
    });
  }
  return {m,frame,emit,group,head,tool,addPart};
}

// Orthographic depth and shadow passes followed by a studio lighting pass.
export function render(m,width,height,direction=[0.5,0.45,1],options={}) {
  const smooth=options.samples||2,W=width*smooth,H=height*smooth;
  const view=unit(direction), light=unit(options.light||[-0.75,1,-0.75]), side=unit(cross(up,view)), roof=cross(view,side);
  const mid=options.aim??(m.bounds()[1][1]*0.41), ctr=[0,mid,0];
  const loc=m.p.map(v=>sub(v,ctr));
  let halfX=0,halfY=0;
  for (const v of loc){halfX=Math.max(halfX,Math.abs(dot(v,side)));halfY=Math.max(halfY,Math.abs(dot(v,roof)))}
  let k=options.scale?smooth*options.scale:Math.min(W*.439/halfX,H*.401/halfY);
  const shiftX=W/2,shiftY=H*.49;
  const span=0.66*Math.hypot(...sub(m.bounds()[1],m.bounds()[0]));
  const base=options.localSize||span;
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
  const key=draw(light,lr,lu,sm/(span*2),sm,sm,sm/2,sm/2,false);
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
  const sky=unit([.35,.48,1]),half=unit(add(light,view));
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
    if(u1>=0&&options.texture){
      const X=u1*2048-.5,Y=v1*2048-.5;
      const x=Math.max(0,Math.min(2046,Math.floor(X))),y=Math.max(0,Math.min(2046,Math.floor(Y)));
      const tx=clamp(X-x),ty=clamp(Y-y),tex=options.texture;
      for(let ch=0;ch<3;ch++){
        const i=(x+y*2048)*3+ch;
        const sample=(1-ty)*((1-tx)*tex[i]+tx*tex[i+3])+ty*((1-tx)*tex[i+6144]+tx*tex[i+6147]);
        albedo[ch]*=sample/255;
      }
    }
    if(kind===8){
      for(let ch=0;ch<3;ch++)rgb[out+ch]+=Math.min(255,albedo[ch]*1.18+8);
      continue;
    }
    const rise=clamp((pos[1]+mid)/.14);
    const spec=clamp((dot(normal,half)+.008*grain));
    let glint=(metal?93:gloss?145:39)*Math.pow(spec,2.1/(rough*rough))*(1-.86*shadow)
      +(metal?56:gloss?72:29)*Math.pow(1-eye,3)+rim*rim*(gloss?40:14);
    const reflect=sub(mul(normal,2*dot(view,normal)),view);
    const box=clamp(15*(dot(reflect,unit(add(mul(side,-.51),add(mul(roof,.78),mul(view,.34)))))-.938));
    const bar=clamp((reflect[1]-.11)*28)*clamp((.58-reflect[1])*18)*clamp((dot(reflect,side)-.84)*24);
    glint+=(box*48+bar*67)*(gloss?1.4:metal?.77:.42)*(1-.85*shadow);
    if(gloss)glint+=32*Math.pow(Math.max(0,reflect[1]),3);
    const wear=kind===0?fade*(options.wear??.42):0;
    const shade=(.83+.22*stain+.095*grain+((kind===7?Math.sin(560*yq+noise(xq*5,yq*4)*12)*.06:0)))*(.76+.24*rise)*(1-.82*occ);
    for(let ch=0;ch<3;ch++){
      const basecol=albedo[ch]*(1-wear)+[116,68,43][ch]*wear;
      const diffuse=(.49+.052*ch)+l*(1-shadow*.82)*(.89-.082*ch)+rim*(.24+.14*ch);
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
