// Mesh inspections only. No gameplay, lights, plume, character or rig overlays.
import {readFileSync,writeFileSync} from "node:fs";
import {deflateSync,inflateSync,crc32} from "node:zlib";
import {stock} from "./verify.mjs";
import {scales,unpack,craft,add,sub,mul,unit,up,zero,each,cross,dot,bounds,tau} from "./deck.mjs";
function decode(bytes,inflateSync){
  const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.length);
  const width=view.getUint32(16),height=view.getUint32(20);
  if(width!==1024||height!==512||bytes[24]!==8||bytes[25]!==6||bytes[28]) throw Error("Expected shuttle RGBA");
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
  const rgb=new Uint8Array(width*height*4);
  let at=0;
  for(let y=0;y<height;y++){
    const mode=scan[at++];
    for(let x=0;x<width*4;x++){
      const i=y*width*4+x;
      const a=x>=4?rgb[i-4]:0,b=y?rgb[i-width*4]:0,c=x>=4&&y?rgb[i-width*4-4]:0;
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
  const atlas=options.decal;
  const lerp=(a,b,x)=>a+(b-a)*clamp(x);
  const readUV=(u,v)=>4*(Math.floor(clamp(u)*1023.999)+1024*Math.floor(clamp(v)*511.999));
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
        if(depth>z[p]){
          const i=m.index[j],kind=m.color[i][3];
          if(kind===9){
            if(!perspective&&!cull||!atlas)continue;
            const l=m.index[j+1],r=m.index[j+2],u=perspective?f1*b[2]/q:f1,v=perspective?f2*c[2]/q:f2;
            const coord=k=>m.uv[i][k]*(1-u-v)+u*m.uv[l][k]+v*m.uv[r][k];
            if(atlas[readUV(coord(0),coord(1))+3]<64)continue;
          }
          if(kind===6&&!cull)continue;
          z[p]=depth;face[p]=j;bary[p*2]=perspective?f1*b[2]/q:f1;bary[p*2+1]=perspective?f2*c[2]/q:f2}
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
  function cloud(x,y){
    const u=Math.floor(x),v=Math.floor(y),a=x-u,b=y-v;
    return lerp(lerp(rand(u,v),rand(u+1,v),a),lerp(rand(u,v+1),rand(u+1,v+1),a),b);
  }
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
    const step=(m.t-1)/6;
    const grain=rand(x,y)-.5;
    let rough=kind===0?lerp(.49,.28,step):kind===1?lerp(.39,.24,step):kind===6?.145:.64;
    let metal=kind===1?.96:kind===6?.72:kind===2?.46:.19,ao=1;
    if(kind===9&&atlas){
      const i=readUV(u1,v1);
      for(let c=0;c<3;c++)albedo[c]=atlas[i+c]*.94;
    }else if(kind===0){
      const edge=interp(m.wear,0),cavity=interp(m.wear,1),dirt=interp(m.wear,2);
      const sx=pos[0]+.34*pos[2],sy=pos[1]-.2*pos[2];
      const noise=options.macro ? .58*cloud(79*sx,62*sy)+.42*(grain+.5):rand(Math.floor(sx*30),Math.floor(sy*29));
      const streak=(options.macro?cloud(14*sx,11*sy):rand(Math.floor(sx*11),Math.floor(sy*3)))*.27+.73;
      const grime=clamp((dirt*streak+.23*cavity)*lerp(1.15,.45,step));
      const d=(edge+.48*(noise-.5)+grain*.09)*(.90-.5*step);
      const chip=clamp((d-.57)*4.8);
      for(let ch=0;ch<3;ch++){
        let x=albedo[ch]*(.936+.06*noise+.095*grain);
        x=lerp(x,[81,72,61][ch],grime*.76);
        albedo[ch]=lerp(x,d>.79?141:[110,74,49][ch],(options.macro ? .49:.75)*chip);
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
    if(kind===6){
      const env=clamp((reflect[1]-.045)*3.4);
      const horizon=Math.exp(-(((reflect[1]-.08)*10)**2));
      for(let ch=0;ch<3;ch++)albedo[ch]=albedo[ch]*.63+env*[23,40,50][ch]+horizon*77;
      glint+=Math.pow(1-eye,3)*93+box*59+bar*31;
    }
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

const features=["","PATCHED ROOF","TIP FENCES","CLEAR BROW","SEALED CARRIERS","LONG SPINE","FOLD LOCKS","SEED VAULT"];
const roman=["","I","II","III","IV","V","VI","VII"];
const label=(t)=>"MK "+roman[t]+"  /  "+features[t];
const detailViews=[
  [1,[.24,.73,1],[.03,1.74,1.36],1.56],
  [2,[-.67,.53,-1],[-3.54,.84,-1.67],1.72],
  [3,[-.52,.7,-1],[0,1.68,-2.67],1.66],
  [4,[.66,.06,1],[2.62,.8,-.65],1.68],
  [5,[.62,.77,1],[.56,1.63,1.17],2.36],
  [6,[.35,.8,-1],[4.7,.89,-2.04],2.7],
  [6,[.22,1,.53],[.4,2.12,-1.95],1.86],
  [7,[1,.47,.26],[.05,2.05,1.12],2.87]
];
function study(id,i,lib,points,decal){
  const detail=id==="details",t=detail?detailViews[i][0]:i+1;
  const m=craft(lib,points,t),dim=detail?[590,338]:[636,355];
  let dir=[.62,.58,1],options={decal,samples:2,shadows:820};
  if(detail){
    let [mark,d,c,span]=detailViews[i];dir=d;
    Object.assign(options,{macro:true,center:c,scale:dim[0]/span,shadows:1024,light:[.34,.98,d[2]*.52]});
  }
  if(id==="aft"){dir=[-.44,.49,-1];options.light=[-.56,1,-.47]}
  if(id==="wide"||id==="near"){
    // tools/shuttle_shots.gd on a flat deck. Recenter along the same optical ray.
    const [x,z,arm,down]=id==="wide"?[5,8.5,7.5,.22]:[-3.6,4.6,3.2,.12];
    const d=Math.hypot(x,z),c=Math.cos(down),s=Math.sin(down),k=scales[t];
    dir=mul([x/d*c,s,z/d*c],(arm+d/c)/k);
    dim[0]=704;dim[1]=396;
    Object.assign(options,{fov:70,center:[0,(1.1-d*Math.tan(down))/k,0],samples:1,shadows:600});
  }
  return {rgb:render(m,...dim,dir,options),w:dim[0],h:dim[1],t};
}
function viewSheet(id,pieces){
  const detail=id==="details",compare=id==="lineup"||id==="field",cols=2,n=detail?4:compare?7:4;
  const width=pieces[0].w,height=pieces[0].h,dx=width+14,dy=height+(compare?39:47);
  const page=sheet(dx*cols+14,n*dy+90),{w,h,rect,note,copy}=page;
  note(18,17,"GREENFALL  /  "+(detail?"AIRFRAME DETAILS":id==="field"?"FLAT PAD / 70 DEG":compare?"FLIGHT LINE":"AFT SYSTEMS"),fog,3);
  note(18,53,"A41   /   MESH STUDIES   /   STUDIO LIGHT   /   NO FLIGHT FX",teal,2);
  for(let i=0;i<pieces.length;i++){
    const {rgb,t}=pieces[i],row=i>>1,col=i%2,x=14+dx*col,y=81+dy*row;
    const color=compare&&col===0?fog:honey;
    rect(x,y,4,16,color);
    const title=id==="field"?((col?"NEAR  /  ":"WIDE  /  ")+label(t)):compare?(col?"AFTER   /   "+label(t):"BEFORE   /   MK "+roman[t]):
      detail?("MK "+roman[t]+"  /  "+["FIELD REPAIR","FOLDING TIP","THERMAL DUCTS","BAYONET LOCKS","COOLING BANK","AILERON LINK","FOLD COLLAR","VAULT GUARD"][i]):label(t);
    note(x+14,y+2,title,color,2);
    copy(rgb,x,y+24,width);
  }
  return page;
}

const base="art/models/shuttle/";
const pts=JSON.parse(readFileSync(base+"shuttle_points.json","utf8"));
const atlas=decode(readFileSync(base+"shuttle_decals.png"),inflateSync);
const now=unpack("after",readFileSync(base+"shuttle.glb"));
const old=unpack("before",stock());
for(const id of ["lineup","details","field"]){
  if(process.argv[2]&&id!==process.argv[2])continue;
  const types=id==="field"?["wide","near"]:id==="lineup"?["before","after"]:[id];
  const frames=each(id==="details"?8:7,i=>types.map(t=>study(t,i,t==="before"?old:now,pts,atlas))).flat();
  const {w,h,rgb}=viewSheet(id,frames);
  writeFileSync(new URL(id+".png",import.meta.url),png(w,h,rgb));
}
