import { writeFileSync } from "node:fs";
import { each, fieldGLB, ink, models, ring, spin } from "./field_kit.mjs";

// Rime, Pipe Bend to Relay Ridge. Wreckage of the survey trains.
// Dimensions are local to each design. All models use the salvage palette
// and the colony's original paper transfers. No vendor geometry.
const red="pa34730", ember="pc96134", soot="r312f2b", tyre="r1e272c", brass="ca87745";
const salt="gabc2c1", ice="gcee1dd", blue="p386479", navy="p2c4555", white="pd5ccac";
const tin="m898d87", zinc="mb1aca0", steel="m5a6366", iron="m353c3c", rust="m87442d";
const ply="w8e603b", raw="wc89d64", pine="wb57f4a", ochre="pd79738", darkwood="w61422f";
const face=[90,0,0], top=[-90,0,0], axle=[0,0,-90], pair=[-1,1];

function fuelSledge(m) {
  // The cargo straps held. One runner folded at the nose and the pull
  // cable was left in its thimble when the towing eye tore loose.
  for (const side of pair) {
    const z=side*181, front=side<0?496:459;
    if(m.far) {
      m.plate([0,0,z],[[-486,0],[370,0],[front,102],[-453,91]],52,red);
      continue;
    }
    m.plate([0,0,z],[[-486,20],[-453,0],[361,0],[379,31],[-486,36]],52,steel);
    m.plate([0,0,z],[[349,20],[366,0],[front,side<0?128:79],[front-10,side<0?157:102]],56,red);
    m.plate([0,0,z],[[-366,23],[282,22],[349,104],[-393,104]],26,red);
    if (m.mid) {
      m.box([-12,17,z+side*26],[622,10,5],zinc);
      for (const x of [-247,139]) {
        m.box([x,67,z+side*16],[63,82,12],steel,0,[0,0,13]);
        if(m.near) m.stamp([x,58,z+side*23],22,22,ink.bolt,zinc,[0,side>0?0:180,0]);
      }
      m.box([385,59,z],[72,27,68],rust,0,[0,0,side<0?45:33]);
    }
  }
  m.box([-47,m.far?67:112,0],[821,m.far?110:36,396],m.far?red:pine,m.mid?22:0);
  // Two flat-lying fuel drums. Retain their faces and the slot between them.
  for(const [i,x] of [-224,129].entries()) {
    const key=i===0?ember:blue;
    if(m.far) {
      m.drum([x,276,0],171,375,5,key,face);
      continue;
    }
    const n=m.mid?8:6;
    m.turn([x,m.mid?282:262,0],m.mid?[[-191,139],[-173,158],[169,158],[189,145]]:[[-191,157],[189,157]],
      n,m.mid?[steel,key,steel]:key,face,key);
    for(const side of pair) {
      const z=side*116;
      if(m.low && side<0) continue;
      m.drum([x,m.mid?282:262,z],163,23,m.mid?8:6,iron,face);
      if(m.mid) {
        m.drum([x+74,327,side*193],24,18,5,brass,face,iron);
        if(m.near) {
          m.stamp([x,274,side*192],111,81,i?ink.tag:ink.caution,key,[0,side>0?0:180,i?8:-6]);
        }
      }
    }
  }
  if(m.near) {
    for(const x of [-224,129]) {
      m.box([x,442,0],[31,12,321],darkwood,0,[0,0,1]);
      m.box([x,451,38],[52,13,51],zinc,6);
      m.box([x,458,38],[23,5,29],rust);
    }
    m.tube([[352,119,-132],[425,138,-100],[495,155,-25],[474,140,19],[381,131,138],[352,114,135]],11,4,iron);
    m.box([411,146,-97],[54,36,38],ochre,0,[3,-26,10]);
    m.box([-175,118,188],[314,41,38],white,0,[0,-2,0]);
  }
}

function potStove(m) {
  // A short cast stove. The chimney sheared off above its socket.
  const n=m.choose(6,8,10,12);
  if(m.far) {
    m.turn([0,0,0],[[0,162],[345,162],[372,136]],n,[iron,steel]);
    m.drum([0,403,-52],63,86,5,rust);
    m.box([0,188,142],[191,178,81],tyre);
    return;
  }
  if(m.low) m.turn([0,0,0],[[0,172],[34,158],[320,158],[351,175],[373,175]],n,[iron,steel,iron,rust],[],iron);
  else m.turn([0,0,0],[[0,163],[24,172],[46,155],[315,155],[330,172],[351,170],[360,160]],
    n,[iron,rust,navy,steel,rust,iron],[],steel,[0.7,0.4,0.3,0.9,0.65,0.45]);
  const rot=[0,0,-5];
  m.turn([0,346,-57],m.low?[[0,70],[105,66]]:[[0,77],[31,76],[40,64],[102,64],[102,47],[77,47]],
    m.choose(5,6,8,10),m.low?rust:[iron,tin,rust,zinc,iron],rot,tyre);
  m.box([0,185,159],[212,186,71],iron,m.near?14:0);
  m.box([0,193,197],[166,122,12],tyre);
  m.stamp([0,193,204],155,110,ink.vents,tyre);
  if(m.low) return;
  // Crooked latch, witness marks on the door and old hinge pins.
  for(const side of pair) {
    m.drum([-104,184+side*61,185],14,54,m.near?7:5,rust);
    m.box([0,193+side*65,197],[152,12,25],steel);
  }
  m.box([111,205,211],[88,17,24],brass,0,[0,0,-14]);
  m.drum([84,212,208],19,40,6,steel,face);
  m.drum([0,64,146],35,40,8,rust,face,soot);
  if(!m.near) return;
  m.stamp([0,64,167],46,46,ink.dial,white);
  m.drum([0,358,65],68,15,10,iron);
  m.drum([0,368,65],53,9,10,tyre);
  for (const side of pair) {
    m.tube([[side*132,271,-37],[side*192,251,-54],[side*192,249,58],[side*132,271,47]],11,4,steel);
    m.box([side*145,116,0],[29,81,95],rust,0,[0,0,-side*5]);
    m.stamp([side*161,115,0],68,50,ink.tag,brass,[0,side*90,-side*5]);
    m.drum([92*side,129,197],7,12,5,brass,face);
  }
}

function skis(m) {
  // Split ash under chipped blue enamel. Only one ski still has its tip.
  for(const s of pair) {
    const long=s===-1, x=long?0:32;
    const color=long?blue:red;
    m.at([x,long?0:13,s*72],[0,long?-4:3,0],()=>{
      // Broken grain changes the end of the short ski in every reduction.
      m.plate([0,0,0],[[-477,2],[long?340:202,2],[long?363:188,31],[-423,34],[-477,22]],91,ply);
      if(long) m.plate([0,0,0],[[326,23],[340,2],[466,87],[483,121],[448,121]],95,color);
      if(m.far) {
        m.box([-84,64,0],[267,78,103],iron);
        return;
      }
      const len=long?785:636;
      m.box([-453+len/2,34,0],[len,8,94],color,m.near?6:0);
      m.box([-91,51,0],[248,32,78],tyre);
      m.box([4,83,0],[60,65,110],steel,m.mid?14:0,[0,0,-9]);
      if(!m.mid) return;
      m.box([-201,81,0],[55,79,94],navy,13,[0,0,16]);
      m.box([-192,111,0],[46,23,75],white);
      m.box([6,114,0],[58,16,98],iron);
      m.box([-334,41,0],[112,7,84],white);
      m.box([-315,45,0],[16,4,87],ochre);
      m.box([113,41,0],[96,9,44],white);
      m.stamp([113,46,0],78,39,ink.tag,white,top);
      if(!long) {
        m.plate([0,0,17],[[178,2],[282,5],[196,22],[178,23]],28,raw);
        m.plate([0,0,-24],[[163,11],[241,19],[188,33],[162,31]],18,pine);
      }
      if(!m.near) return;
      for(const edge of pair) {
        m.box([-451+len/2,9,edge*46],[len,10,4],tin);
        m.drum([7,85,edge*55],11,9,6,brass,face);
      }
      m.tube([[-206,93,-41],[-102,113,-50],[-41,111,-48],[-27,86,-42],[0,88,-39]],6,4,iron);
      m.box([-33,82,0],[12,55,62],red,0,[0,0,16]);
    });
  }
  if(m.far) {
    m.plate([-260,25,0],[[-32,-7],[32,-7],[0,48]],255,iron);
    return;
  }
  m.box([-260,32,0],[39,63,267],soot);
  if(m.mid) m.box([-260,67,11],[43,14,62],brass);
}

function snowChains(m) {
  // A punctured wheel. The broken chain has pulled up off its shoulder.
  // An ice plug fills the hub. Leave a dark, distinctly recessed rim.
  if(m.far) {
    m.turn([0,0,0],[[0,253],[164,253],[164,146],[136,128]],8,[tyre,soot,steel],[],salt);
    m.box([0,163,0],[528,18,43],tin,0,[0,35,0]);
    m.plate([0,166,0],[[-25,-6],[25,-6],[0,18]],529,rust,[0,35,0]);
    return;
  }
  const n=m.choose(8,8,10,12);
  m.turn([0,0,0],m.mid?[[0,225],[20,252],[138,252],[164,222],[164,143],[151,122],[103,111]]:
    [[0,252],[150,252],[162,143],[118,117]],n,
    m.mid?[soot,tyre,soot,tyre,steel,iron]:[tyre,soot,iron],[],salt);
  const links=m.choose(4,5,7,8);
  for(let i=0;i<links;i++) {
    const a=i*360/links;
    m.at([0,0,0],[0,a,0],()=>{
      const crooked=i===1&&m.mid;
      const path=m.mid?[[218,13,-12],[260,39,6],[261,134,-5],[224,169,7],
        crooked?[149,217,28]:[141,170,0]]:[[239,24,0],[261,151,0],[164,173,0]];
      m.tube(path,m.mid?11:15,3,i%4?tin:rust);
      if(m.near) {
        // Opposing cleats doubled on the side facing the snow.
        if(i%4===0) m.box([257,83,2],[24,25,56],i%3?steel:rust,0,[13,0,0]);
        if(i%4===0) {
          m.box([194,174,4],[33,18,38],steel);
          m.stamp([194,184,4],29,34,ink.bolt,steel,top);
        }
      }
    });
  }
  m.tube(ring(m.mid?12:7,(x,z)=>[145*x,m.low?164:170,145*z]),m.mid?10:14,3,steel,true);
  if(m.mid) {
    m.turn([7,97,-14],[[0,95],[39,87],[48,55]],7,[salt,ice]);
    m.box([-42,171,0],[226,17,29],red,0,[4,-63,0]);
    m.box([33,171,0],[205,19,27],red,0,[0,61,0]);
    m.drum([0,172,20],31,29,6,brass);
  }
  if(m.near) {
    m.tube([[56,169,-119],[114,179,-48],[170,195,18],[195,214,47]],11,3,brass);
    m.box([111,173,94],[47,37,55],red,8,[0,39,0]);
    m.stamp([114,193,94],27,29,ink.bolt,white,top);
    // Openwork end of the cross chain with alternating planes.
    for(const k of [0,1]) {
      m.at([-48+k*57,188,-140],[k?58:5,5,0],()=>{
        m.tube(ring(6,(x,z)=>[x*40,0,z*26]),9,3,k?rust:zinc,true);
      });
    }
  }
}

function auger(m) {
  // An auger torn from a drill train, snapped through the last flight.
  // Square coupling, short length of hose and a punched brass service tab.
  m.at([0,143,0],[0,0,-90],()=>{
    m.turn([0,0,0],m.mid?[[-449,37],[-420,58],[244,58],[255,78],[365,78],[394,60],[452,60]]:
      [[-443,49],[452,57]],m.choose(4,6,8,8),
      m.mid?[tin,iron,rust,red,steel,iron]:iron);
    if(m.far) {
      for(const y of [-300,-40,217]) m.drum([0,y,0],148,41,5,red,[0,0,23]);
      m.box([0,348,0],[164,194,148],steel);
      return;
    }
    const n=m.choose(7,13,26,31);
    // Each cross section moves upwards and around the central mandrel.
    const flight=each(n+1,i=>{
      const t=i/n, a=360*(0.17+t*2.38), h=-417+625*t;
      const radius=(i===n?96:(i===n-1?116:144))+(m.near?Math.sin(t*29)*4:0);
      return [[44,h-14,0],[radius-5,h-7,0],[radius,h+9,0],[44,h+14,0]].map(p=>spin(p,[0,a,0]));
    });
    m.loft(flight,each(n,i=>i>=n-2?rust:(i%7===2?red:ember)),tin,0.55);
    m.drum([0,355,0],94,37,m.choose(5,6,8,9),steel);
    if(!m.mid) return;
    m.drum([0,446,0],63,16,7,zinc,[],soot);
    m.drum([0,457,0],38,18,6,iron,[],tyre);
    for(let a=0;a<360;a+=120) {
      m.at([0,0,0],[0,a,0],()=>{
        m.box([80,308,0],[26,101,42],zinc,0);
        m.plate([0,-434,0],[[21,9],[60,-64],[111,-59],[54,25]],39,steel,[0,11,-8]);
        if(m.near) {
          m.drum([95,307,0],12,18,6,brass,axle);
          m.stamp([94,281,0],32,17,ink.caution,white,[0,90,0]);
        }
      });
    }
    if(m.near) {
      m.tube([[-34,418,30],[-101,443,32],[-152,429,43],[-171,353,37],[-109,291,21],[-71,276,13]],12,5,tyre);
      m.box([-117,434,38],[48,29,29],ochre,5,[0,3,13]);
      m.drum([0,247,0],85,21,10,brass);
    }
  });
}

function frozenCrate(m) {
  // Waxed meal cartons froze together in a timber shipping cradle. The
  // planks split where ice pushed under the end of the copper strap.
  m.box([0,189,0],[559,341,404],darkwood,m.mid?17:0);
  if(m.far) {
    m.box([0,18,0],[594,36,439],ply);
    m.box([0,363,0],[579,42,426],raw);
    m.box([-90,395,27],[388,55,309],salt);
    for(const s of pair) m.box([s*185,193,0],[38,378,452],iron);
    return;
  }
  for(const s of pair) {
    m.box([s*191,27,0],[73,54,456],ply);
    if(m.mid) {
      for(const edge of pair) {
        m.box([s*257,213,edge*198],[77,337,47],s<0?pine:raw,0,[0,0,s*2]);
        if(m.near) for(const y of [80,336]) {
          m.stamp([s*(257-(y-211)*0.035),y,edge*222],18,18,ink.bolt,tin,[0,edge>0?0:180,0]);
        }
      }
      for(let i=0;i<3;i++) {
        const timber=[pine,ply,raw][i];
        m.box([2,105+i*101,s*205],[507,92,19],timber,0,[0,0,i===1?1.2:-.4]);
        if(m.near) m.stamp([0,104+i*101,s*216],409,79,ink.wood,timber,[0,s>0?0:180,0]);
      }
      m.box([s*280,195,0],[31,295,359],ply,0,[0,0,s]);
      m.box([s*294,170,0],[24,56,363],pine,0,[-32,0,0]);
      m.box([s*301,282,0],[28,52,199],iron);
      m.box([s*312,284,0],[14,29,156],tyre);
      if(m.near) m.tube([[s*308,293,62],[s*343,256,54],[s*343,247,-49],[s*308,292,-65]],9,4,tin);
    } else {
      m.box([0,188,s*201],[563,308,28],pine);
    }
    m.box([s*158,198,0],[32,333,441],steel);
    m.box([s*158,376,0],[34,34,448],steel);
    if(m.near) {
      for(const e of pair) m.box([s*158,249,e*222],[44,37,15],brass,4);
    }
  }
  m.box([0,361,-25],[581,26,346],pine);
  if(m.mid) m.box([115,368,160],[339,22,104],raw,0,[4,5,-4]);
  m.shell([-67,363,22],[[0,413,307,63],[47,395,297,52,-13,4],[74,314,210,67,-39,32]], [salt,ice],[1,6,3]);
  m.box([0,247,218],[172,105,12],white,0,[0,0,6]);
  m.stamp([0,247,225],152,94,ink.tag,white,[0,0,6]);
  if(!m.near) return;
  for(const [x,h] of [[-234,82],[-184,46],[-116,116]]) {
    m.turn([x,396,190],[[-h,3],[-21,14],[17,23]],5,[salt,ice],[15,-4,0]);
  }
  m.plate([-174,360,143],[[-91,0],[62,9],[135,73],[-90,18]],59,raw,[5,18,1]);
}

function coreRack(m) {
  // A carrier of core samples that never made it back to camp. The lid
  // was lost and the back hinge is twisted around a strip of the liner.
  if(m.far) {
    m.shell([0,0,0],[[0,513,279],[274,548,298],[308,558,313]],[blue,navy]);
    for (const x of [-159,0,159]) m.drum([x,330,0],69,x===0?173:96,5,salt);
    return;
  }
  m.shell([0,0,0],m.mid?[[0,473,237,38],[35,499,264,40],[248,532,291,39],[262,558,309,41],[299,553,306,40]]:
    [[0,496,255,28],[270,543,293,31],[296,554,309,30]],m.mid?[navy,blue,white,navy]:[blue,navy],[],tyre);
  for(const [i,x] of [-159,1,162].entries()) {
    const h=[400,359,337][i],r=i===2?60:71,tilt=[4,-5,3][i];
    const material=i===1?white:salt;
    m.at([x,284,i===0?-16:8],[5,i*32,tilt],()=>{
      const y=h-284;
      if(!m.mid) {
        m.drum([0,y/2,0],r,y,6,material);
        return;
      }
      m.turn([0,0,0],[[0,r],[y-22,r],[y-21,r+6],[y-5,r+6],[y,r-4]],m.near?9:7,
        [material,iron,i===0?red:steel,tin],[],i===2?iron:ice);
      if(m.near&&i!==2) m.stamp([0,y+1,0],75,64,i?ink.tag:ink.bolt,white,top);
    });
  }
  for(const s of pair) {
    m.box([s*255,150,0],[36,247,116],navy);
    m.box([s*277,194,0],[36,88,165],zinc);
    m.box([s*294,194,0],[19,44,129],iron);
    if(m.low) continue;
    for(const x of (s>0?[-172,-92,92,172]:[-155,155])) m.box([x,139,s*138],[19,213,24],blue,0,[s*3,0,0]);
    m.box([0,148,s*146],[131,121,18],white);
    m.stamp([0,148,s*156],106,99,ink.caution,white,[0,s>0?0:180,0]);
    if(!m.near) continue;
    m.box([s*147,283,-159],[111,42,28],iron);
    m.drum([s*152,303,-173],16,116,7,zinc,axle);
    m.box([s*140,327,-182],[83,59,13],s>0?blue:navy,0,[-20,0,s*8]);
    m.drum([s*94,283,148],14,28,6,brass,face);
  }
  if(m.near) {
    m.tube([[-253,283,-150],[-161,356,-191],[-27,339,-203],[139,322,-183]],13,4,tyre);
    m.box([-42,276,152],[81,52,24],ochre);
  }
}

function driftShovel(m) {
  // Sit on the heel of the blade and the end of the grip.
  m.at([0,0,0],[20.3,0,0],()=>shovelAssembly(m));
}

function shovelAssembly(m) {
  // Heavy avalanche shovel. Deep moulded scoop, rolled side lips, and
  // spring-button telescoping handle. The right lip has snapped halfway.
  const head=m.mid?ochre:ember;
  m.plate([0,0,0],[[-189,1],[178,2],[178,32],[-172,30]],321,head,[0,90,0]);
  // The long axis runs along Z. Steel scraping strip and an upturned heel.
  m.box([0,31,-160],[329,33,43],m.far?tin:steel,0,[-8,0,0]);
  for(const side of pair) {
    const slope=side===-1?106:76;
    m.plate([side*152,0,0],[[-173,23],[169,13],[172,41],[-137,slope]],22,ember,[0,90,0]);
    if(m.mid) {
      const z=side<0?21:-42;
      m.box([side*153,side<0?73:49,z],[29,13,side<0?282:134],tin,0,[side<0?-12:-6,0,0]);
    }
  }
  m.at([0,47,91],[0,0,0],()=>{
    const rot=[75,0,0];
    if(m.far) {
      m.beam([0,0,-88],[0,174,616],58,45,tin);
      m.box([0,183,606],[181,51,80],red);
      return;
    }
    m.at([0,0,-44],rot,()=>{
      m.turn([0,0,0],m.mid?[[0,45],[93,45],[147,28],[387,27],[391,24],[620,24]]:
        [[0,38],[152,30],[615,23]],m.near?9:6,m.mid?[navy,steel,tin,red,iron]:[navy,tin]);
      m.drum([0,379,0],34,61,6,red);
      for(const s of pair) m.beam([s*12,602,0],[s*82,689,0],25,24,ember);
      m.drum([0,687,0],24,184,m.near?9:5,tyre,axle);
      if(!m.mid) return;
      for(const s of pair) {
        m.drum([s*76,687,0],30,29,6,red,axle);
        m.box([s*43,39,6],[39,121,29],ember,0,[0,0,-s*9]);
        if(m.near) {
          m.drum([s*24,391,0],10,37,5,brass,axle);
          m.drum([s*40,42,2],11,51,6,zinc,face);
        }
      }
      if(m.near) {
        m.drum([0,128,0],44,16,7,iron);
        for(let i=0;i<4;i++) m.box([0,179+i*33,-25],[12,15,8],tyre);
      }
    });
  });
  if(m.far) return;
  // Pressed reinforcing ribs. A chip of old snow stays wedged in the elbow.
  for (const side of pair) {
    m.box([side*88,33,-9],[17,23,248],ember,0,[0,side*4,0]);
    if(m.mid) {
      m.box([side*124,33,-7],[15,17,215],head,0,[0,side*4,0]);
      m.stamp([side*53,33,-93],43,57,side>0?ink.caution:ink.tag,head,top);
    }
  }
  if(m.near) {
    // The manufacturer's plate and two longitudinal stiffeners on the underside.
    m.stamp([0,0,5],108,119,ink.tag,head,[90,0,0]);
    for(const s of pair) {
      m.box([s*99,2,9],[13,19,272],ember,5);
      m.box([s*40,0,-125],[15,11,75],steel);
      m.drum([s*116,19,-159],14,33,7,iron);
    }
  }
  if(m.near) m.shell([-96,34,97],[[0,109,120,22],[42,66,72,16,-10,4]],salt,[3,0,0],ice);
}

function heater(m) {
  // A portable air heater. Bent carrying hoops, seized fan and a plug
  // torn off the lead. The rotor sits down inside the front of the shroud.
  const n=m.choose(7,8,10,12);
  m.box([0,53,0],[470,106,354],iron,m.mid?27:0);
  if(m.far) {
    m.drum([0,279,0],193,464,n,red,face,tyre);
    m.drum([0,279,225],76,32,6,steel,face);
    m.box([0,485,0],[103,49,359],iron);
    m.box([-215,187,15],[98,139,194],navy);
    return;
  }
  m.turn([0,279,0],m.mid?[[-232,163],[-207,189],[-125,179],[143,179],[173,200],[225,200],[225,165],[162,163]]:
    [[-221,174],[137,186],[151,201],[225,201],[225,165],[165,165]],n,
    m.mid?[steel,ember,red,rust,iron,tin,iron]:[red,rust,iron,steel,iron],face,tyre);
  m.drum([0,279,180],51,71,7,tin,face,iron);
  if(m.low) {
    m.box([0,279,191],[274,36,33],steel,0,[0,0,35]);
    m.box([0,279,191],[38,289,39],steel,0,[0,0,35]);
    m.box([0,466,0],[91,42,285],iron);
    m.box([-217,173,-46],[101,141,192],navy);
    return;
  }
  for(let i=0;i<5;i++) {
    m.at([0,279,185],[0,0,i*72-10],()=>{
      m.plate([0,0,0],[[26,-9],[136,-46],[147,3],[44,28]],18,i===2?rust:steel,[12,7,0]);
    });
  }
  for(const z of [-123,125]) {
    m.tube([[-209,77,z],[-210,349,z],[-108,476,z],[100,484,z],[208,351,z],[207,81,z]],18,m.near?5:4,iron);
  }
  m.box([0,485,0],[71,36,287],tyre);
  m.box([-213,187,-42],[103,186,198],navy,11);
  m.stamp([-266,177,-49],135,123,ink.vents,navy,[0,-90,0]);
  m.stamp([0,281,216],75,70,ink.bolt,steel);
  if(!m.near) return;
  // Back intake, inset insect screen, cable retainer and second data plate.
  m.turn([0,279,-231],[[0,148],[14,146],[15,123],[9,119]],9,[iron,tin,iron],top,tyre);
  m.stamp([0,279,-241],173,164,ink.vents,iron,[0,180,0]);
  m.box([0,69,-178],[177,50,9],steel);
  m.stamp([0,69,-184],129,41,ink.tag,white,[0,180,0]);
  m.tube([[-230,146,40],[-239,90,167],[-222,47,226],[-142,26,244],[-72,27,232],[6,34,209],[39,66,206]],10,4,tyre);
  m.box([47,70,208],[59,29,44],ochre,0,[0,0,21]);
  m.stamp([-215,198,59],69,73,ink.dial,white);
  m.box([178,269,-16],[14,97,165],white,0,[0,0,-3]);
  m.stamp([187,269,-16],131,66,ink.tag,white,[0,90,-3]);
  for (const i of [-2,-1,0,1,2]) {
    const y=279+i*57;
    const half=Math.sqrt(191*191-(y-279)**2);
    m.tube([[-half,y,221],[-20,y-(i<0?19:0),236],[half,y,222]],5,3,steel);
  }
}

const parts={
  rime_fuel_sledge: fuelSledge,
  rime_camp_stove: potStove,
  rime_broken_skis: skis,
  rime_snow_chains: snowChains,
  rime_ice_auger: auger,
  rime_frozen_crate: frozenCrate,
  rime_core_rack: coreRack,
  rime_drift_shovel: driftShovel,
  rime_fan_heater: heater
};

const pack = models(parts);
writeFileSync(new URL("../rime.glb",import.meta.url),fieldGLB(pack));
