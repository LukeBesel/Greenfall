// Reproduce the mesh studies from this checkout. Node 22.2 or newer, no packages.
// Run from the root: node docs/bakeoff/codex/yard/lineup.mjs [workbench | baler | recycler | conveyor | fabricator | details]
import {readFileSync,writeFileSync} from "node:fs";
import {deflateSync,inflateSync,crc32} from "node:zlib";
import {pathToFileURL} from "node:url";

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


// Draw only installed parts, never all of a packed library together.
export function assemble(lib,model,level,lod="",extra=null,phase=1.3) {
  const m={p:[],n:[],uv:[],color:[],index:[],wear:[],bounds(){return bounds(this.p)}};
  function put(name,pos=zero,angles=zero,from=lib) {
    const parts=from[name+lod];
    if(!parts)throw Error("Missing part "+name+lod);
    for(const s of parts) {
      const offset=m.p.length;
      for(let i=0;i<s.p.length;i++){
        const v=s.p[i],n=s.n[i];
        const c=(s.color?.[i]||[1,1,1]).slice(0,3).map(l=>255*(l<=.0031308?12.92*l:1.055*Math.pow(l,1/2.4)-.055));
        m.p.push(add(pos,rot(v,angles)));
        m.n.push(unit(rot(n,angles)));
        m.color.push([...c,s.material==="Yard"?1:8]);
        m.wear.push([0,0]);
        m.uv.push(s.uv?.[i]||[-1,-1]);
      }
      for(const i of s.index)m.index.push(offset+i);
    }
  }
  if(model==="workbench"){
    put("Body");if(level<=2)put("Upper");put("Drawer",[-.65,.54,0]);put("Lantern");
    if(level>2)put(level===3?"Desk":"Requests",zero,zero,extra);
  }else if(model==="fabricator"){
    put("Shell");put("Bay");
    const a=phase/2.4;
    put("Head",[.64,2.13,-.29],[.08-.17*Math.cos(a*tau),-.24-.16*Math.sin(a*tau),.05].map(t=>t*360/tau));
    const pad=[-.3,.32,-.4],mounts=[[.87,.26,.33],[-.92,.26,.4],[.85,.26,-1.1]];
    const seams=[[.17,.66,.13],[-.19,.66,.02],[.12,.66,-.17]];
    for(const name of ["Chassis","Housing","Visor"])put(name,pad);
    for(let i=0;i<level;i++){
      const phi=(a+i/3)*tau,u=Math.max(0,Math.min(1,(Math.cos(phi)+.7)/1.62));
      const tip=add(add(pad,seams[i]),[0,.24*u*u*(3-2*u),.09*Math.sin(phi)]);
      const base=mounts[i],joint=add(base,[0,.42,0]),d=sub(tip,joint);
      const yaw=Math.atan2(d[2],-d[0])*360/tau;
      const bend=Math.acos(Math.max(-1,Math.min(1,(dot(d,d)-.9*.9-.94*.94)/(2*.9*.94))));
      const elev=Math.atan2(Math.hypot(d[0],d[2]),d[1])-Math.atan2(.94*Math.sin(bend),.9+.94*Math.cos(bend));
      const angles=[0,yaw,elev*360/tau];
      put("ArmBase",base,[0,yaw,0]);
      put("Upper",joint,angles);
      put("Fore",add(joint,rot([0,.9,0],angles)),[0,yaw,(elev+bend)*360/tau]);
    }
  }else{
    const base=model==="conveyor"?"Pad":"Body";
    if(!level)put(base);
    else put(base+"L"+String(level).padStart(2,"0"),zero,zero,extra);
    if(model==="conveyor")put("Disc",[0,.1,0]);
    if(model==="baler"){
      put("Head",[0,2.05,0]);put("Bars",[0,1.95,.55]);
    }
    if(model==="recycler"){
      put("Drum",[0,1.03,0]);put("Drum",[0,1.03,.4],[0,180,0]);
    }
  }
  return m;
}

function decode(bytes,inflateSync){
  const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.length);
  const width=view.getUint32(16),height=view.getUint32(20);
  if(width!==2048||height!==2048||bytes[24]!==8||bytes[25]!==2||bytes[28]) throw Error("Expected yard RGB");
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
// Perspective or orthographic depth, directional shadows and studio lighting.
export function render(m,width,height,direction=[0.5,0.45,1],options={}) {
  const smooth=options.samples||2,W=width*smooth,H=height*smooth;
  const distance=options.fov?Math.hypot(...direction):0;
  const view=unit(direction), light=unit(options.light||[0.65,1,.68]), side=unit(cross(up,view)), roof=cross(view,side);
  const ctr=options.center||mul(add(...m.bounds()),.5),mid=ctr[1];
  const loc=m.p.map(v=>sub(v,ctr));
  let halfX=0,halfY=0;
  for (const v of loc){halfX=Math.max(halfX,Math.abs(dot(v,side)));halfY=Math.max(halfY,Math.abs(dot(v,roof)))}
  let k=options.scale?smooth*options.scale:Math.min(W*.439/halfX,H*.401/halfY);
  if(distance)k=(options.gate||height)*smooth/(2*distance*Math.tan(options.fov*tau/720));
  const shiftX=W/2,shiftY=H*(distance?.5:.49);
  const span=0.66*Math.hypot(...sub(m.bounds()[1],m.bounds()[0]));
  const base=options.localSize||span;
  const sm=options.shadows||Math.max(380,Math.min(1024,W));
  function draw(f,r,t,size,w,h,x0,y0,cull) {
    const perspective=distance&&cull;
    const matrix=v=>{
      const z=dot(v,f),q=perspective?distance/(distance-z):1;
      return [dot(v,r)*size*q+x0,y0-dot(v,t)*size*q,perspective?q:z];
    };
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
        const p=y*w+x,q=a[2]+f1*u[2]+f2*v[2],depth=perspective?distance*(1-1/q):q;
        if(depth>z[p]){z[p]=depth;face[p]=j;bary[p*2]=perspective?f1*b[2]/q:f1;bary[p*2+1]=perspective?f2*c[2]/q:f2}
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
  const tangents=[];
  const taps=each(12,i=>[Math.cos(i*2.4),Math.sin(i*2.4),(i%3+1)/3]);
  const sky=unit([-.35,.48,-1]),half=unit(add(light,view));
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
    const p=y*W+x,f=shot.face[p],px=(x+.5-shiftX)/k,py=(shiftY-y-.5)/k;
    const depth=f<0?(-mid-roof[1]*py)/(view[1]-(distance?roof[1]*py/distance:0)):shot.z[p];
    const fr=distance?(1-depth/distance):1;
    const pos=[0,1,2].map(i=>(px*side[i]+py*roof[i])*fr+depth*view[i]);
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
    let normal=unit([interp(m.n,0),interp(m.n,1),interp(m.n,2)]);
    const albedo=[interp(m.color,0),interp(m.color,1),interp(m.color,2)],kind=m.color[a][3];
    const u1=interp(m.uv,0),v1=interp(m.uv,1);
    let rough=.52,metal=.25,ao=1;
    if(u1>=0&&options.texture){
      const X=u1*2048-.5,Y=v1*2048-.5;
      const x=Math.max(0,Math.min(2046,Math.floor(X))),y=Math.max(0,Math.min(2046,Math.floor(Y)));
      const tx=clamp(X-x),ty=clamp(Y-y),base=(x+y*2048)*3;
      const sample=(tex,ch)=>{
        const i=base+ch;
        return ((1-ty)*((1-tx)*tex[i]+tx*tex[i+3])+ty*((1-tx)*tex[i+6144]+tx*tex[i+6147]))/255;
      };
      for(let ch=0;ch<3;ch++)albedo[ch]*=sample(options.texture,ch);
      if(options.orm){
        ao=sample(options.orm,0);
        rough=Math.max(.18,sample(options.orm,1));
        metal=sample(options.orm,2);
      }
      if(options.normal){
        if(!tangents[f]){
          const u=m.uv[b][0]-m.uv[a][0],v=m.uv[b][1]-m.uv[a][1];
          const U=m.uv[c][0]-m.uv[a][0],V=m.uv[c][1]-m.uv[a][1],det=u*V-v*U;
          const e=sub(m.p[b],m.p[a]),g=sub(m.p[c],m.p[a]);
          tangents[f]=Math.abs(det)<1e-11?[]:
            [unit(mul(sub(mul(e,V),mul(g,v)),1/det)),unit(mul(sub(mul(e,U),mul(g,u)),1/det))];
        }
        const [tg,bt]=tangents[f];
        if(tg){
          const tn=unit(sub(tg,mul(normal,dot(tg,normal))));
          const bn=cross(normal,tn);
          const dx=2*sample(options.normal,0)-1,dy=2*sample(options.normal,1)-1;
          normal=unit(add(mul(normal,Math.sqrt(Math.max(.1,1-dx*dx-dy*dy))),
            add(mul(tn,dx),mul(bn,dy*Math.sign(dot(bn,bt))))));
        }
      }
    }
    if(kind===8){
      for(let ch=0;ch<3;ch++)rgb[out+ch]+=Math.min(255,albedo[ch]*1.18+8);
      continue;
    }
    const l=clamp(dot(light,normal)),rim=clamp(dot(sky,normal)),eye=clamp(dot(view,normal));
    const rise=clamp((pos[1]+mid)/.14),spec=clamp(dot(normal,half));
    let glint=(39+65*metal)*Math.pow(spec,2.4/(rough*rough))*(1-.86*shadow)
      +(26+34*metal)*Math.pow(1-eye,3)+rim*rim*14;
    const reflect=sub(mul(normal,2*dot(view,normal)),view);
    const box=clamp(15*(dot(reflect,unit(add(mul(side,-.51),add(mul(roof,.78),mul(view,.34)))))-.938));
    const bar=clamp((reflect[1]-.11)*28)*clamp((.58-reflect[1])*18)*clamp((dot(reflect,side)-.84)*24);
    glint+=(box*44+bar*54)*(.35+metal*.58)*(1-.85*shadow)*(1.12-.58*rough);
    const shade=(.96+.05*rand(x,y))*(.76+.24*rise)*(1-.70*occ)*(.22+.78*ao);
    for(let ch=0;ch<3;ch++){
      const basecol=albedo[ch];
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


const lettering={
  0:"0e11131519110e",1:"040c040404040e",2:"0e11010204081f",3:"1e01010e01011e",
  4:"02060a121f0202",5:"1f101e0101110e",6:"0608101e11110e",7:"1f010204080808",
  8:"0e11110e11110e",9:"0e11110f01020c",
  A:"0e11111f111111",B:"1e11111e11111e",C:"0f10101010100f",D:"1e11111111111e",
  E:"1f10101e10101f",F:"1f10101e101010",G:"0f10101711110f",H:"1111111f111111",
  I:"0e04040404040e",J:"0702020202120c",K:"11121418141211",L:"1010101010101f",
  M:"111b1515111111",N:"11191513111111",O:"0e11111111110e",P:"1e11111e101010",
  Q:"0e11111115120d",R:"1e11111e141211",S:"0f10100e01011e",T:"1f040404040404",
  U:"1111111111110e",V:"11111111110a04",W:"1111111515150a",X:"11110a040a1111",
  Y:"11110a04040404",Z:"1f01020408101f","/":"01010204081010"
};
function sheet(w,h){
  const rgb=new Uint8Array(w*h*3);
  function rect(x,y,dx,dy,col){
    for(let i=0;i<dy;i++)for(let j=0;j<dx;j++)rgb.set(col,3*((i+y)*w+x+j));
  }
  function copy(pixels,x,y,width){
    for(let i=0;i<pixels.length;i+=3*width)
      rgb.set(pixels.subarray(i,i+3*width),3*((y+i/(3*width))*w+x));
  }
  function note(x,y,str,color,sz=2){
    for(const letter of str){
      const glyph=lettering[letter];
      if(glyph)for(let r=0;r<7;r++){
        const val=parseInt(glyph.slice(r*2,r*2+2),16);
        for(let i=0;i<5;i++)if(val&(16>>i))rect(x+sz*i,y+sz*r,sz,sz,color);
      }
      x+=sz*7;
    }
  }
  rect(0,0,w,h,[16,24,30]);
  return {w,h,rgb,rect,note,copy};
}

const fog=[207,220,226],teal=[98,209,201],honey=[246,181,89],edge=[49,66,77];

const layout={
  conveyor:["BELT DRIVE",0,10,4,2.6,932,["STOCK","MOTOR","SADDLE","INVERTER","COOLER","CAP","REGULATOR","GOVERNOR","DIAL","BRACES","HOOD"]],
  baler:["AUTO BALER",0,10,4,2.78,505,["STOCK","TANK","COOLER","FILTER","BOTTLE","BOOSTER","CARRIER","LEFT BANK","TWIN BANK","HEADER","CROWN"]],
  recycler:["RECYCLER",0,12,5,3.6,609,["STOCK","COUPLING","BRACKET","TRAP","RISER","RETURN","SECOND ARM","TRAP","RISER","RETURN","READOUTS","BANDS","HEADER"]],
  workbench:["WORKBENCH",2,4,3,2.3,1330,["","","ORIGINAL","RESEARCH","REQUESTS"]],
  fabricator:["FABRICATOR",1,3,3,2.0,578,["","ONE ARM","TWO ARMS","THREE ARMS"]]
};
export function panel(base,upgrade,name,maps,grade="",samples=2){
  const [title,start,end,n,size,gate,labels]=layout[name],num=end-start+1;
  const width=n===5?356:396,height=336,pad=8,band=41,header=73;
  const cols=n,rows=Math.ceil(num/n),sw=width+pad,sh=height+band+pad;
  const p=sheet(sw*cols+pad,header+sh*rows+pad);
  const hi=grade.toUpperCase()||"HIGH";
  p.note(23,23,title,honey,4);
  const suffix="PLAY CAMERA   /   "+hi+"   /   MESH STUDY";
  p.note(p.w-21-suffix.length*14,31,suffix,fog,2);
  for(let i=0;i<cols*rows;i++){
    let level=i+start,lod=grade;
    const x=pad+(i%cols)*sw,y=header+Math.floor(i/cols)*sh;
    if(i>=num){level=end;lod=i===num?"Low":"Far"}
    const model=assemble(base,name,level,lod,upgrade);
    const rgb=render(model,width,height,[0,4.6,7.9],{...maps,gate,fov:62,center:[0,size*.45,0],samples});
    p.copy(rgb,x,y,width);
    p.rect(x,y+height,width,band,edge);
    const label=i>=num?lod.toUpperCase()+"  /  "+labels[level]:labels[level];
    p.note(x+15,y+height+13,name==="workbench"&&level===2?"1/2":String(level).padStart(2,"0"),honey);
    p.note(x+62,y+height+13,label,fog);
    const t=String(model.index.length/3);
    p.note(x+width-13-t.length*14,y+height+13,t,teal);
  }
  return p;
}

// The oblique view keeps the outboard banks and the tachometer in sight.
export function details(sets,maps,samples=2){
  const width=462,height=380,pad=8,band=42,header=77;
  const p=sheet(4*(width+pad)+pad,header+pad+2*(height+band+pad));
  p.note(23,25,"YARD   /   FULL REFITS",honey,4);
  p.note(p.w-412,31,"HIGH   /   LOW     OBLIQUE",fog);
  for(const [col,[name,base,upgrade]] of sets.entries()){
    const [title,,level]=layout[name];
    const dir=name==="recycler"?[-.52,.36,1]:name==="workbench"?[.26,.35,1]:[.67,.42,1];
    const x=pad+col*(width+pad);
    for(const [row,lod] of ["","Low"].entries()){
      const m=assemble(base,name,level,lod,upgrade);
      const rgb=render(m,width,height,dir,{...maps,samples});
      const y=header+pad+row*(height+band+pad);
      p.copy(rgb,x,y,width);
      p.rect(x,y+height,width,band,edge);
      p.note(x+14,y+height+14,title,fog);
      p.note(x+width-158,y+height+14,lod?"LOW":"HIGH",honey);
      p.note(x+width-79,y+height+14,String(m.index.length/3),teal);
    }
  }
  return p;
}

if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href){
  const input="assets/yard/",output="docs/bakeoff/codex/yard/";
  const maps={};
  for(const id of ["color","orm","normal"])
    maps[id==="color"?"texture":id]=decode(readFileSync(input+"yard_"+id+".png"),inflateSync);
  const read=name=>unpack(name,readFileSync(input+name+".glb"));
  const get=id=>[id,read(id),id==="fabricator"?null:read((id==="workbench"?"bench":id)+"_levels")];
  const names=process.argv.slice(2);
  for(const name of names.length?names:[...Object.keys(layout),"details"]){
    if(name!=="details"&&!Object.hasOwn(layout,name))throw Error("Unknown sheet "+name);
    const [id,stock,kits]=name==="details"?[]:get(name);
    const p=name==="details"?details(["workbench","conveyor","baler","recycler"].map(get),maps):
      panel(stock,kits,id,maps);
    writeFileSync(output+name+".png",png(p.w,p.h,p.rgb));
  }
}
