import { writeFileSync } from "node:fs";
import { fieldGLB, ink, models } from "./field_kit.mjs";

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
    m.plate([0,0,z],[[349,20],[366,0],[front,side<0?128:79],[front-10,side<0?157:102]],52,red);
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
    m.stamp([side*162,116,0],68,50,ink.tag,brass,[0,side*90,0]);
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
      if(long) m.plate([0,0,0],[[326,23],[340,2],[466,87],[483,121],[448,121]],91,color);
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
  const links=m.choose(4,5,7,9);
  for(let i=0;i<links;i++) {
    const a=i*360/links;
    m.at([0,0,0],[0,a,0],()=>{
      const crooked=i===1&&m.mid;
      const path=m.mid?[[247,16,-12],[260,39,6],[261,134,-5],[224,169,7],
        crooked?[149,217,28]:[141,170,0]]:[[239,24,0],[261,151,0],[164,173,0]];
      m.tube(path,m.mid?11:15,3,i%4?tin:rust);
      if(m.near) {
        // Opposing cleats doubled on the side facing the snow.
        if(i%2===0) m.box([257,83,2],[24,25,56],i%3?steel:rust,0,[13,0,0]);
        if(!crooked) m.stamp([194,179,4],29,34,ink.bolt,steel,top);
      }
    });
  }
  m.tube(ring(m.mid?12:7,(x,z)=>[145*x,170,145*z]),m.mid?10:14,3,steel,true);
  if(m.mid) {
    m.turn([7,97,-14],[[0,95],[39,87],[48,55]],7,[salt,ice]);
    m.box([-42,171,0],[226,17,29],red,0,[4,-63,0]);
    m.box([33,171,0],[205,19,27],red,0,[0,61,0]);
    m.drum([0,172,20],31,29,6,brass);
  }
  if(m.near) {
    m.tube([[56,169,-119],[114,179,-48],[170,195,18],[195,214,47]],11,4,brass);
    m.box([111,173,94],[47,37,55],red,8,[0,39,0]);
    m.stamp([114,193,94],27,29,ink.bolt,white,top);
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

const parts={
  rime_fuel_sledge: fuelSledge,
  rime_camp_stove: potStove,
  rime_broken_skis: skis,
  rime_snow_chains: snowChains,
  rime_ice_auger: auger
};

const pack = models(parts);
writeFileSync(new URL("../rime.glb",import.meta.url),fieldGLB(pack));
