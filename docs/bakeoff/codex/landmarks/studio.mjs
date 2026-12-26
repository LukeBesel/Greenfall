// Offline study renderer derived from our Greenfall field kit. Node 22.2 or later.
// Colour and shading are approximate. Only Godot can show the live kit materials.
import { deflateSync, crc32 } from "node:zlib";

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


function kitSample(item,q) {
 const m=new Piece('proof',3),pal={cream:'pe8eef2',white:'pe8edf0',orange:'pc4642b',red:'pa63f31',teal:'p304866',navy:'p304866',ledger:'pe1a539',steel:'m858b8e',dark:'m373839',snow:'re4efff',dark_rubber:'r2a2929',timber:'w935b34',timber2:'w684029',glass:'g365466',lamp_cool:'p6ff5ff',lamp_warm:'pffd47a',lamp_red:'pf95736',hazard:'pc68c29',rope:'r987453',solar:'p172946',sky:'p749cab',concrete:'r757776',ghost:'p696f77'};
 const mm=v=>v.map(x=>x*1000);
 for(const op of [...item.base,...(q<0?[]:item.list)]) {
    let {kind,p,v,layer,key,extra:e,n}=op;
    if(layer==='frozen'&&q!==0||layer==='awake'&&q<1||layer==='future'&&q<2)continue;
    let color=pal[key]||(key.startsWith("#")?"p"+key.slice(1):null);
    if(!color)throw Error(key);
    if(kind==="box"){
      let [a=0,b=0,c=0]=e;
      m.toWorld=x=>add(mm(p),spin(spin(spin(x,[0,0,c]),[a]),[0,b]));
      m.box([0,0,0],mm(v),color,Math.min(45,Math.min(...v)*110));
    }else{
      let y=unit(sub(v,p)),x=unit(cross(y,Math.abs(y[2])>.98?[1,0,0]:[0,0,1])),z=cross(x,y);
      m.toWorld=([i,j,k])=>add(mm(p),add(mul(x,i),add(mul(y,j),mul(z,k))));
      let h=Math.hypot(...sub(v,p))*1000,r=e*1000,b=e<.05?0:Math.min(h*.2,r*.15);
      if(kind==="sleeve"){
        m.turn([0,0,0],[[0,e[0]*1000],[h,e[1]*1000]],12,color,[],false);
        m.turn([0,0,0],[[h,e[1]*1000-22],[0,e[0]*1000-22]],12,color,[],false);
      }else m.turn([0,0,0],b?[[0,r-b],[b,r],[h-b,r],[h,r-b]]:[[0,r],[h,r]],n,color);
    }
 }
 m.toWorld=x=>x;
 m.seat();return m;
}

// Read the literal kit calls in the game script. An unsupported call is
// an error, never a reason to silently drop a fixture from the line-up.
function readFixtures(source,entries){
  let active=null,count=0;
  for(const line of source.split("\n")){
    let block=line.match(/^static func _(\w+)\(m: Mount\)/);
    if(block){
      active=entries.find(x=>x.id==="hub_"+block[1]);
      if(!active||active.list)throw Error(block[1]);
      active.list=[];
    }
    if(!/^\s+m\.\w+\(/.test(line))continue;
    let args=line.trim().replaceAll("Vector3(","[").replaceAll(")","]");
    let match=args.match(/^m\.(box|pipe|sleeve)\(m\.(fixed|frozen|awake|future), "(#?\w+)", (.+)$/);
    if(!match||!active)throw Error(line);
    let [,kind,layer,key,tail]=match, [p,v,d,n]=JSON.parse("["+tail);
    if(![p,v].every(a=>a.length===3&&a.every(Number.isFinite)))throw Error(line);
    let extra=kind==="sleeve"?[d,n]:(d??[]);
    active.list.push({kind,layer,key,p,v,extra,n:kind==="sleeve"?12:n??8});
    count++;
  }
  if(entries.some(x=>!x.list?.length)||count!==source.match(/m\.(?:pipe|box|sleeve)\(/g).length)throw Error("Incomplete set");
  return entries;
}
function studies(entries) {
  return entries.map(([id,index,name,cam,guide])=>({
    id,index,name,cam,
    base:guide.map(([kind,p,v,extra,n])=>({kind,layer:"fixed",key:"ghost",p,v,extra,n}))
  }));
}

// Original five-column lettering for model sheets. Each byte is a column.
const letters={
  A:"7e0909097e",B:"7f49494936",C:"3e41414122",D:"7f4141221c",E:"7f49494941",F:"7f09090901",G:"3e41495172",
  H:"7f0808087f",I:"00417f4100",J:"204040403f",K:"7f08142241",L:"7f40404040",M:"7f020c027f",N:"7f0408107f",
  O:"3e4141413e",P:"7f09090906",Q:"3e4151215e",R:"7f09192946",S:"2649494932",T:"01017f0101",U:"3f4040403f",
  V:"1f2040201f",W:"7f2018207f",X:"6314081463",Y:"0304780403",Z:"6151494543",
  0:"3e4551493e",1:"00427f4000",2:"624951514e",3:"2241494936",4:"1814127f10",5:"2745454539",6:"3e49494932",
  7:"0101710907",8:"3649494936",9:"264949493e","-":"0808080808","/":"6010080403",".":"0060600000"," ":"0000000000"
};
function plate(items,states,{title,key,width=290,height=312,samples=2,cols=4}) {
  const margin=6,band=40,top=61,cell=width*states.length;
  const W=cols*(cell+margin)+margin,H=top+(height+band+margin)*Math.ceil(items.length/cols);
  const pix=new Uint8Array(W*H*3),cold=[129,222,234],warm=[249,181,91],text=[211,222,228];
  function rect(x,y,w,h,rgb){
    for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++)pix.set(rgb,(j*W+i)*3);
  }
  function label(x,y,word,rgb,scale=2){
    for(const ch of word.toUpperCase()){
      if(!letters[ch])throw Error(ch);
      for(let i=0;i<5;i++){
        let bits=parseInt(letters[ch].slice(i*2,i*2+2),16);
        for(let j=0;j<7;j++)if(bits&(1<<j))rect(x+i*scale,y+j*scale,scale,scale,rgb);
      }
      x+=6*scale;
    }
  }
  rect(0,0,W,H,[10,17,22]);
  rect(17,20,5,20,warm);
  label(37,23,title,text);
  label(W-key.length*12-16,23,key,cold);
  for(const [index,item] of items.entries()){
    let x=margin+(cell+margin)*(index%cols),y=top+(height+band+margin)*Math.floor(index/cols);
    rect(x,y+height,cell,band,[22,32,40]);
    rect(x,y+height,42,2,warm);
    label(x+11,y+height+13,String(item.index).padStart(2,"0"),warm);
    label(x+52,y+height+13,item.name,text);
    for(const [j,q] of states.entries()){
      const mesh=kitSample(item,q);
      const img=render(mesh,width,height,item.cam,{samples});
      for(let v=0;v<height;v++)pix.set(img.subarray(3*v*width,3*(v+1)*width),3*((y+v)*W+x+width*j));
      if(j>0)rect(x+width*j,y,1,height,[43,63,70]);
    }
  }
  return png(W,H,pix);
}
export { plate, readFixtures, studies };
