// Rime • hydraulic thaw plow. Units and pivots match frost_plow.gd.
// A real hollow between the two rolled blade lips. The spring blade,
// hot contact, depth flags and both wing cheeks all ride the same hinge.
import { write, add, each, spin, ring } from "./forge.mjs";
const sides=[-1,1];
const pitch=(2*780+2*Math.PI*116)/18;
const axle=[0,0,-90];
function bow(deg,r=200) {
  const a=deg*Math.PI/180;
  return [0,Math.sin(a)*r,Math.cos(a)*r-400];
}
function curved(m,x,width,key,r0,r1,n){
  const path=each(n+1,i=>-48+96*i/n);
  // Bottom to top around the back, then return down the working face.
  const rim=[...path.map(t=>bow(t,r1)),...path.reverse().map(t=>bow(t,r0))];
  const left=rim.map(p=>add(p,[x-width/2,0,0]));
  const right=rim.map(p=>add(p,[x+width/2,0,0]));
  for(let i=0;i<rim.length;i++){
    const j=(i+1)%rim.length;
    m.face([left[i],right[i],right[j],left[j]],key,.35);
  }
  // The ends are concave. Bridge the two arcs strip by strip.
  for(let i=0;i<n;i++){
    const j=rim.length-1-i;
    m.face([left[i],left[i+1],left[j-1],left[j]],key);
    m.face([right[i],right[j],right[j-1],right[i+1]],key);
  }
}
function blade(m){
  function leaf(x,w){
    curved(m,x,w,"paint",189,211,m.choose(2,3,7));
    if(m.far)return;
    m.box([x,155,-285],[w,23,53],"pale",0,[-15]);
    m.box([x,-141,-280],[w,25,38],"heat",0,[22]);
    if(!m.near)return;
    m.box([x,-104,-246],[w,43,12],"brushed",0,[32]);
    m.box([x,126,-262],[w-12,19,11],"zinc",0,[-39]);
    // A replaceable edge, each leaf individually bolted through the shoe.
    const n=w>300?5:3;
    for(let i=0;i<n;i++)m.drum([x+w*((i+.5)/n-.5),-100,-258],9,14,6,"iron",[-58],"zinc");
    m.box([x,69,-226],[w*.55,35,8],"stripe",0,[-22]);
  }
  leaf(0,484);
  for(const s of sides){
    m.at([s*240,0,-200],[0,s*13,0],()=>m.at([-s*240,0,200],[],()=>{
      leaf(s*375,270);
      if(m.far)return;
      m.plate([s*518,0,-245],[[-54,-150],[31,-150],[60,-45],[55,73],[5,159],[-54,159]],
        22,"pale",[0,-90]);
      m.drum([s*518,214,-245],15,185,m.near?6:4,"tyre");
      m.drum([s*518,314,-245],21,48,m.near?8:4,"heat");
      if(m.near){
        for(const y of [196,253])m.drum([s*518,y,-245],18,22,6,"pale");
        m.hub([s*529,-56,-224],27,8,s);
        m.hub([s*529,64,-236],19,8,s);
      }
    }));
    if(m.far)continue;
    curved(m,s*240,27,"slate",180,218,m.near?6:3);
    m.beam([s*200,0,-15],[s*235,-20,-170],38,40,"iron");
    m.box([s*232,0,-172],[39,221,41],"brushed");
    m.box([s*160,90,-186],[41,44,75],"iron");
    if(m.near){
      m.beam([s*160,85,-176],[s*160,0,-174],23,35,"brushed");
      m.drum([s*160,90,-165],14,54,7,"zinc",axle);
      m.hub([s*253,-17,-169],17,7,s);
    }
  }
  if(m.mid){
    m.drum([0,0,-169],23,503,m.near?8:5,"iron",axle);
    m.drum([0,0,-20],20,500,m.near?8:5,"iron",axle);
  }
}

function body(m){
  m.pad([0,310,30],[580,340,920],53,28,"paint");
  m.pad([0,580,310],[560,218,340],34,14,"paint");
  m.drum([0,523,-100],108,106,m.choose(5,8,12),"slate",[],"white");
  m.box([0,202,30],[598,66,936],"pale",m.near?27:0);
  if(m.far)return;
  // Shoulder platform and front crossmember. The cylinder barrels meet
  // two steel brackets, clear of the working beam between them.
  m.box([0,123,30],[500,84,806],"slate",m.near?27:0);
  m.box([0,239,-439],[462,108,35],"grip");
  m.box([0,372,-434],[399,109,25],"vent",m.near?11:0);
  m.box([0,314,494],[450,113,25],"vent",m.near?11:0);
  m.box([0,687,310],[468,10,248],"tyre");
  for(const s of sides){
    m.box([218*s,173,-400],[54,95,105],"iron");
    m.box([160*s,400,-453],[64,68,57],"zinc");
    m.box([s*239,695,310],[29,34,309],"pale");
    m.box([0,695,310+s*137],[465,34,29],"pale");
    m.box([s*184,314,510],[89,40,27],"slate",m.near?7:0);
    m.box([s*158,481,-141],[102,17,275],"vent",m.near?8:0);
    m.box([s*245,207,0],[147,84,425],"slate");
    if(m.near){
      m.box([s*265,601,310],[35,62,276],"brushed",8);
      for(const z of [195,426]){
        m.box([s*273,588,z],[22,166,24],"slate",4);
        m.hub([s*284,631,z],14,6,s);
      }
      m.box([s*192,461,-391],[59,31,89],"iron",7);
      m.box([s*192,468,-428],[37,17,22],"enamel",3);
      m.box([s*293,389,-41],[20,94,333],"brushed",8);
      m.box([s*303,395,-72],[9,61,210],"vent");
      m.box([s*305,395,71],[9,59,40],"stripe");
      m.hub([s*301,387,-195],22,8,s);
      m.box([s*217,250,493],[61,64,44],"tyre",7);
      m.drum([s*217,250,518],20,18,8,"iron",[90],"zinc");
      m.box([s*164,324,-453],[86,33,22],"stripe");
      m.drum([s*187,665,482],20,83,8,"zinc",axle);
    }
  }
  if(m.near){
    m.turn([0,475,-100],[[0,144],[23,144],[35,120],[60,120]],12,
      ["iron","zinc","tyre"]);
  }
  // Keep the catch plate and its hazard band readable on the Low hopper.
  m.box([0,581,482],[378,111,13],"grip");
  m.box([0,572,492],[197,56,13],"stripe");
  m.drum([0,665,482],13,437,m.near?8:5,"slate",axle);
}

function belt(m){
  // A reinforced loop around the rotating hubs. Its pitch is shared with
  // the two runs of sliding shoes in frost_plow.gd.
  const n=m.choose(2,4,7);
  const rail=(x,r)=>sides.flatMap(s=>each(n+1,i=>{
    const a=i*Math.PI/n;
    return [x,s*r*Math.cos(a),s*(390+r*Math.sin(a))];
  }));
  if(m.far){
    m.plate([0,0,0],[[-520,0],[-390,-130],[390,-130],[520,0],[390,130],[-390,130]],
      190,"tyre",[0,-90]);
    return;
  }
  const rows=[rail(-95,130),rail(95,130),rail(95,97),rail(-95,97),rail(-95,130)];
  m.loft(rows.map(row=>row.reverse()),["tyre","slate","tyre","slate"],false);
  m.box([0,0,0],[153,181,782],"tyre");
  for(let z of [-233,0,233]){
    if(m.near)m.drum([0,-18,z],78,175,10,"iron",axle,"hub");
    for(let s of sides)m.disc([s*(m.near?89:78),-18,z],67,m.near?10:6,"hub",[0,s*90]);
  }
  if(m.near)for(const s of sides)for(let i=0;i<3;i++){
    const a=(i+.5)*Math.PI/3;
    m.box([0,134*s*Math.cos(a),s*(390+134*Math.sin(a))],[169,14,41],"tyre",0,[a*180/Math.PI]);
  }
}
function drive(m){
  if(m.far)return;
  m.drum([0,0,0],99,182,m.near?12:8,"rubber",axle,"hub");
  for(const s of sides){
    m.disc([s*92,0,0],92,m.near?12:8,"hub",[0,s*90]);
    if(m.near)m.drum([s*95,0,0],20,12,6,"brass",axle,"zinc");
  }
}
function shoes(m){
  if(m.far)return;
  for(let i=1;i<=Math.floor(780/pitch);i++){
    const z=-400+i*pitch;
    if(m.near)m.box([0,6,z],[178,16,33],"tyre");
    else m.face([[-87,-2,z-12],[-87,14,z+5],[87,14,z+5],[87,-2,z-12]],"slate");
  }
}

export const parts={
  body,blade,belt,drive,shoes,
  guard(m){
    m.box([0,316,0],[228,39,924],"pale",m.near?16:0);
    if(!m.far)m.box([0,298,-480],[228,37,95],"pale",0,[-27]);
    if(m.near){
      for(let z of [-300,335])m.box([0,329,z],[208,23,48],"brushed");
    }
    if(m.mid)m.box([0,336,-38],[148,9,380],"grip");
  },
  salvage(m){
    if(m.far)return;
    m.box([286,575,310],[21,170,261],"enamel:6a7353",m.near?8:0);
    if(m.near)for(let y of [516,634])for(let z of [210,410])
      m.drum([299,y,z],11,14,6,"iron",axle,"copper");
  },
  lamps(m){
    if(m.far)return;
    for(let s of sides)m.box([184*s,314,524],[73,23,12],"glow");
  },
  strips(m){
    if(m.far)return;
    // Insulated thaw reservoirs on the hopper rim. Leave the mouth open
    // for the incoming bale and the service number below their saddles.
    for(const s of sides){
      m.box([s*292,454,-10],[9,13,651],"glow");
      m.box([s*278,685,310],[103,38,252],"brushed",m.near?11:0);
      const tank=m.near?[[-162,57],[-149,68],[-119,68],[-119,64],[116,64],[116,68],[143,68],[162,54]]:
        [[-158,58],[-125,67],[126,67],[162,52]];
      const coat=m.near?["brushed","iron","zinc","enamel","zinc","iron","brushed"]:
        ["iron","enamel","brushed"];
      m.turn([307*s,749,310],tank,m.near?10:7,coat,[90],"hub");
      m.box([307*s,745,149],[69,27,9],"glow");
      if(!m.near)continue;
      for(const z of [229,396])m.drum([307*s,749,z],67,20,10,"brushed",[90]);
      m.tube([[s*299,749,463],[s*299,749,505],[s*299,680,514],[s*171,631,514],[s*171,631,473]],9,6,"copper");
      m.box([s*373,744,310],[12,40,99],"slate",5);
      m.box([s*380,744,310],[9,22,76],"stripe");
    }
  },
  skid(m){
    for(let s of sides){
      m.pad([s*455,170,0],[210,120,1060],64,25,"paint");
      m.box([s*455,116,0],[215,30,1000],"slate",m.near?62:0);
      for(let z of [-300,300])m.box([s*330,190,z],[166,68,84],"iron");
      if(m.far)continue;
      m.box([s*455,99,0],[123,10,875],"glow",m.near?25:0);
      m.box([s*559,161,0],[10,12,734],"glow");
      m.box([s*455,202,-459],[124,46,120],"pale",m.near?16:0);
      if(m.near){
        for(let z of [-388,388])m.hub([s*556,175,z],36,10,s);
        m.box([s*455,227,0],[100,15,499],"vent",11);
      }
    }
  }
};
write("planet_plow",parts);
