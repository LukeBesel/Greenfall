// Family helmet. Work in one-metre head widths. The visor, eyes, helmet
// pivot, width and squash keep the exact scaling chosen by PlanetRobots.
import { write, ring, unit } from "./forge.mjs";

// Share one clock around the painted shell, gasket, and glass. Use the
// actual intersection even on the 12-sided model to avoid leaking paint
// through the lens on a steep view.
function count(m){return m.choose(8,12,20);}
function seam(m) {
  return ring(count(m),(x,y)=>{
    let lo=0,hi=Math.PI;
    for(let j=0;j<22;j++){
      const t=(lo+hi)*.5;
      const r=Math.hypot(.92*x*Math.sin(t),(.304*y*Math.sin(t)-.015)/.4,
        (-.2-.31*Math.cos(t))/.43);
      if(r>1)lo=t;else hi=t;
    }
    const rim=[460*x*Math.sin(lo),304*y*Math.sin(lo)-15,-200-310*Math.cos(lo)];
    return {x,y,t:lo,rim};
  });
}
function dome(m,key,angles){
  const edge=seam(m),n=edge.length;
  const glass=key==="glass";
  const rows=angles.map(t=>edge.map(({x,y,rim,t:edgeT})=>{
    if(t===0)return glass
      ? [rim[0]/.92,(rim[1]+15)/.76,(rim[2]+200)/.62]
      : [rim[0],rim[1]/.8,rim[2]/.86];
    // Elliptical optical bed. Both sets of eyelids pivot on the same two
    // tangent planes at 22 degrees. Roll the edges back into the gasket,
    // keeping a continuous glass surface even under the high and low lids.
    if(glass&&m.mid){
      const p=Math.sin(t*Math.PI/180)*1.48;
      const field=a=>Math.sign(a)*Math.abs(a)**.79;
      const x1=field(x)*354*p;
      const y1=field(y)*169*p+6;
      const z1=t===8?-529:-557+Math.hypot(.404*x1,20)+3*(y1/150)**2;
      const lip=t===.75||t===.76;
      const x2=lip?rim[0]*.81+x*.19*356:x1;
      const y2=lip?rim[1]*.81+y*.19*171:y1;
      const z2=lip?rim[2]*.52+(-550+Math.hypot(.404*x2,20))*.48:z1;
      return [x2/.92,(y2+15)/.608,(z2+200)/.62];
    }
    const a=t>1?t*Math.PI/180:glass?edgeT*t:Math.acos(-rim[2]/430)*t+1.73*(1-t);
    const r=500*Math.sin(a);
    const z=-500*Math.cos(a);
    return [r*x,r*y,z];
  }));
  for(let j=1;j<rows.length;j++)for(let i=0;i<n;i++){
    const [a,b]=[rows[j-1],rows[j]],k=(i+1)%n;
    const face=[a[i],b[i],b[k],a[k]];
    m.face(face,key,.09,null,face.map(unit));
  }
  const cap=glass?rows.at(-1).slice().reverse():rows[0];
  m.face(cap,key,.1,null,cap.map(unit));
}

function bezel(m) {
  const path=(g,b)=>seam(m).map(({x,y,rim})=>[rim[0]+g*x,rim[1]+g*y,rim[2]-b]);
  const rows=m.near?[path(-9,-20),path(13,-9),path(12,11),path(2,17),path(-20,0)]
    :[path(-9,-12),path(14,10),path(-18,6)];
  m.loft(rows,m.near?["tyre","slate","brushed","tyre"]:["slate","iron"],false);
}

export const parts={
  shell(m){
    dome(m,"paint",m.near?[170,145,122,99,.52,0]:m.low?[166,132,100,.53,0]:[150,95,0]);
  },
  lens(m){
    dome(m,"glass",m.near?[0,.76,42,23,8]:m.low?[0,.75,42,8]:[0,35]);
  },
  ears(m){
    for(const s of [-1,1]){
      const at=[s*465,-20,20],ax=[0,0,-90*s];
      m.turn(at,m.near?[[-67,193],[14,215],[48,197],[64,173]]:
        [[-58,209],[59,189]],m.choose(6,9,12),
        m.near?["tyre","brushed","slate"]:"slate",ax,"hub");
    }
  },
  seal(m){
    if(m.far)return;
    bezel(m);
    // Threaded aerial socket. It remains capped on Keeper and on the
    // salvaged plow. Its sleeve also spans the flatter Low crown.
    m.turn([160,365,80],m.near?[[-55,44],[5,43],[16,35],[28,32]]:[[-51,42],[27,33]],
      m.near?8:5,m.near?["slate","zinc","brushed"]:"slate",[19,0,-16],"rubber");
    // Rear air intake follows the service seam, below the antenna foot.
    m.box([0,-34,413],[300,115,35],"slate",m.near?16:0);
    m.box([0,-34,432],[251,76,9],"vent");
    if(!m.near)return;
    for(const s of [-1,1]){
      m.drum([s*124,1,434],11,9,6,"zinc",[90]);
      m.box([s*145,-27,412],[13,92,23],"brushed");
      // The upper seam is rolled into the shell, sitting either side of the
      // centreline to leave the Locker mounts and the old head patch clear.
      const pt=(a,dx,b)=>[s*(194+dx),(375+b)*Math.cos(a),(402+b)*Math.sin(a)];
      for(let i=0;i<6;i++){
        const t=-.66+i*.235;
        const row=a=>[pt(a,-7,-24),pt(a,-5,0),pt(a,5,0),pt(a,7,-24)];
        const u=row(t),v=row(t+.235);
        for(let j=0;j<3;j++){
          const strip=[u[j],v[j],v[j+1],u[j+1]];
          m.face(s<0?strip.reverse():strip,j===1?"slate":"iron");
        }
        if(i===0)m.face(s<0?u.reverse():u,"iron");
        if(i===5)m.face(s<0?v:v.reverse(),"iron");
      }
      m.drum([s*531,-20,20],36,14,6,"brass",[0,0,90],"iron");
    }
  },
  light(m){
    if(m.far)return;
    for(const s of [-1,1]){
      const count=m.near?20:12;
      m.at([s*531,-20,20],[0,0,-s*90],()=>{
        const loop=r=>ring(count,(x,z)=>[r*x,0,r*z]);
        m.loft([loop(153),loop(135)],"glow",false);
      });
    }
    // A thin telltale below the rear vent, visible from Lumi's follow view.
    m.box([0,-78,430],[121,10,7],"glow");
  }
};

write("planet_helm",parts);
