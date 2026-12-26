// Contact sheets from the actual game meshes. Deliberately orthographic so
// stance, projected tool length and ride height are easy to compare.
import { Piece, spin, add } from "./forge.mjs";
import { render } from "./light_table.mjs";
import { draw, scoo } from "./poses.mjs";

const roster=["scoopie","frost_plow","sand_sifter","dredger","scrap_cutter","keeper"];
const legends=["SCOOPIE","FROST PLOW","SAND SIFTER","DREDGER","SCRAP CUTTER","KEEPER"];
const stages=["I   SALVAGE","II   RESTORED","III   MODERN","IV   HOVER"];
const lettering={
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
export function panels(files,texture,role="family",samples=2){
  if(role==="family"){
    const width=1824,H=334,p=sheet(width,H*2+42);
    for(const [row,grade] of ["high","low"].entries()){
      const line=new Piece("family",2);
      line.wear=[];
      for(const [i,id] of roster.entries()){
        const m=i===0?scoo(files[grade],grade):draw(files[grade],id,2,grade);
        const start=line.p.length;
        const a=[0,i>=3?24:-24],offset=[(2.5-i)*2.1,0,0];
        for(const v of m.p)line.p.push(add(spin(v,a),offset));
        for(const v of m.n)line.n.push(spin(v,a));
        for(const k of ["uv","color","wear"])for(const v of m[k])line[k].push(v);
        for(const ix of m.index)line.index.push(ix+start);
        const label=legends[i];
        const x=152+i*304-7*label.length;
        p.note(x,14,label,i===0?honey:fog);
      }
      const y0=42+row*H;
      p.copy(render(line,width,H,[0,.105,-1],{scale:304/2.1,aim:.74,localSize:1.75,shadows:2450,
        texture,samples,wear:.42}),0,y0,width);
      p.rect(0,y0,width,1,edge);
      p.rect(0,y0+12,6,19,teal);
      p.note(19,y0+15,grade.toUpperCase(),teal);
    }
    return p;
  }
  const W=420,H=370,G=38,space=22,sz=H*2+2*G+space;
  const p=sheet(W*4,sz);
  const detail={
    dredger:[28,9,.37,.86],scrap_cutter:[3,-71,1],keeper:[70,-62]
  }[role];
  const name=legends[roster.indexOf(role)];
  p.note(16,12,name,teal);
  p.note(W*4-16-14*19,12,"HIGH   /   LOW REAR",fog);
  for(let i=0;i<4;i++){
    let tier=i+1;
    const center=W*i+W/2,t=stages[i];
    p.note(center-7*t.length,G+H+13,t,i===0?honey:fog);
    for(const [r,grade] of ["high","low"].entries()){
      const working=r===0&&i%2===1?detail:null;
      const dir=r===0?[.68,.36,-1]:[-.69,.38,1];
      if(role==="dredger"&&r===0)dir[0]=-.79;
      if(role==="scrap_cutter"&&r===0)dir[0]=-.84;
      const m=draw(files[grade],role,tier,grade,working);
      const pixels=render(m,W,H,dir,{texture,samples,wear:[0,.78,.42,.1,.04][tier]});
      p.copy(pixels,i*W,G+r*(H+G),W);
    }
  }
  p.rect(0,sz-12,W*4,1,edge);
  return p;
}
